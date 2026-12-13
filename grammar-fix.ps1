#requires -Version 5.1
<#
.SYNOPSIS
    Global Windows hotkey that sends selected/clipboard text to ChatGPT
    to fix grammatical errors and copies the corrected text to the clipboard.
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Net.Http

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ConfigPath = Join-Path $ScriptDir 'config.json'

function Load-Config {
    if (-not (Test-Path $ConfigPath)) {
        $defaultConfig = [ordered]@{
            apiKey            = ''
            model             = 'gpt-4o-mini'
            hotkey            = 'Ctrl+Alt+G'
            autoCopySelection = $true
            autoPaste         = $false
        }
        $defaultConfig | ConvertTo-Json -Depth 3 | Set-Content -Path $ConfigPath -Encoding UTF8
        return [pscustomobject]$defaultConfig
    }
    return (Get-Content -Path $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json)
}

function Parse-Hotkey {
    param([string]$HotkeyString)

    $modifiers = 0
    $vk = 0
    $parts = $HotkeyString -split '\+' | ForEach-Object { $_.Trim() } | Where-Object { $_ }

    foreach ($part in $parts) {
        switch -Regex ($part.ToUpperInvariant()) {
            '^ALT$'          { $modifiers = $modifiers -bor 0x0001 }
            '^(CTRL|CONTROL)$' { $modifiers = $modifiers -bor 0x0002 }
            '^SHIFT$'        { $modifiers = $modifiers -bor 0x0004 }
            '^(WIN|WINDOWS)$'{ $modifiers = $modifiers -bor 0x0008 }
            default {
                try {
                    $keyEnum = [System.Enum]::Parse([System.Windows.Forms.Keys], $part, $true)
                    $vk = [int]$keyEnum
                } catch {
                    throw "Unsupported key '$part' in hotkey '$HotkeyString'."
                }
            }
        }
    }

    if ($vk -eq 0) {
        throw "No main key found in hotkey '$HotkeyString'."
    }

    return @{
        Modifiers = ($modifiers -bor 0x4000) # MOD_NOREPEAT
        KeyCode   = $vk
    }
}

Add-Type -ReferencedAssemblies 'System.Windows.Forms', 'System.Drawing' -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Windows.Forms;

public class HotkeyWindow : NativeWindow, IDisposable {
    public const int WM_HOTKEY = 0x0312;

    [DllImport("user32.dll", SetLastError = true)]
    public static extern bool RegisterHotKey(IntPtr hWnd, int id, uint fsModifiers, uint vk);

    [DllImport("user32.dll", SetLastError = true)]
    public static extern bool UnregisterHotKey(IntPtr hWnd, int id);

    [DllImport("user32.dll")]
    public static extern short GetAsyncKeyState(int vKey);

    public event Action HotkeyPressed;
    private int _hotkeyId = 1;
    private bool _registered = false;

    public HotkeyWindow() {
        CreateHandle(new CreateParams());
    }

    public bool Register(uint modifiers, uint vk) {
        _registered = RegisterHotKey(this.Handle, _hotkeyId, modifiers, vk);
        return _registered;
    }

    protected override void WndProc(ref Message m) {
        if (m.Msg == WM_HOTKEY && m.WParam.ToInt32() == _hotkeyId) {
            if (HotkeyPressed != null) {
                HotkeyPressed();
            }
        }
        base.WndProc(ref m);
    }

    public void Dispose() {
        if (_registered) {
            UnregisterHotKey(this.Handle, _hotkeyId);
            _registered = false;
        }
        DestroyHandle();
    }
}
'@

function Wait-ModifiersReleased {
    param([int]$TimeoutMs = 600)
    $keysToCheck = @(0x10, 0x11, 0x12, 0x5B, 0x5C) # Shift, Ctrl, Alt, LWin, RWin
    $elapsed = 0
    while ($elapsed -lt $TimeoutMs) {
        $anyDown = $false
        foreach ($k in $keysToCheck) {
            if (([HotkeyWindow]::GetAsyncKeyState($k) -band 0x8000) -ne 0) {
                $anyDown = $true
                break
            }
        }
        if (-not $anyDown) { break }
        Start-Sleep -Milliseconds 25
        $elapsed += 25
    }
}

function Invoke-ChatGptGrammarFix {
    param(
        [string]$Text,
        [string]$ApiKey,
        [string]$Model
    )

    [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.SecurityProtocolType]::Tls12

    $uri = 'https://api.openai.com/v1/chat/completions'
    $headers = @{
        'Authorization' = "Bearer $ApiKey"
        'Content-Type'  = 'application/json; charset=utf-8'
    }

    $body = @{
        model       = $Model
        temperature = 0.1
        messages    = @(
            @{
                role    = 'system'
                content = 'You are a strict grammar and spelling corrector. Fix any grammatical, spelling, and punctuation errors in the user text while preserving the original meaning, tone, and formatting. Return ONLY the corrected text with no explanations, quotes, or extra commentary.'
            },
            @{
                role    = 'user'
                content = $Text
            }
        )
    } | ConvertTo-Json -Depth 5

    $bodyBytes = [System.Text.Encoding]::UTF8.GetBytes($body)
    $response = Invoke-RestMethod -Uri $uri -Method Post -Headers $headers -Body $bodyBytes -TimeoutSec 30

    $corrected = $response.choices[0].message.content
    if ($null -eq $corrected) {
        throw 'Empty response received from OpenAI.'
    }
    return $corrected.Trim()
}

# Ensure single instance
$mutexCreated = $false
$mutex = New-Object System.Threading.Mutex($true, 'Global\ChatGptGrammarShortcutMutex', [ref]$mutexCreated)
if (-not $mutexCreated) {
    [System.Windows.Forms.MessageBox]::Show(
        'ChatGPT Grammar Shortcut is already running in the system tray.',
        'ChatGPT Grammar Shortcut',
        [System.Windows.Forms.MessageBoxButtons]::OK,
        [System.Windows.Forms.MessageBoxIcon]::Information
    ) | Out-Null
    exit 0
}

$config = Load-Config
$hotkeySpec = Parse-Hotkey -HotkeyString $config.hotkey

$hotkeyWindow = New-Object HotkeyWindow
if (-not $hotkeyWindow.Register([uint32]$hotkeySpec.Modifiers, [uint32]$hotkeySpec.KeyCode)) {
    [System.Windows.Forms.MessageBox]::Show(
        "Could not register hotkey '$($config.hotkey)'. Another app may be using it. Edit config.json to choose another hotkey.",
        'ChatGPT Grammar Shortcut',
        [System.Windows.Forms.MessageBoxButtons]::OK,
        [System.Windows.Forms.MessageBoxIcon]::Error
    ) | Out-Null
    $hotkeyWindow.Dispose()
    $mutex.ReleaseMutex()
    $mutex.Dispose()
    exit 1
}

# System Tray Icon
$notifyIcon = New-Object System.Windows.Forms.NotifyIcon
$notifyIcon.Icon = [System.Drawing.SystemIcons]::Information
$notifyIcon.Text = "ChatGPT Grammar ($($config.hotkey))"
$notifyIcon.Visible = $true

$contextMenu = New-Object System.Windows.Forms.ContextMenuStrip
$openConfigItem = $contextMenu.Items.Add('Open config.json')
$openConfigItem.Add_Click({
    Start-Process notepad.exe -ArgumentList $ConfigPath
})
$exitItem = $contextMenu.Items.Add('Exit')
$exitItem.Add_Click({
    [System.Windows.Forms.Application]::Exit()
})
$notifyIcon.ContextMenuStrip = $contextMenu

$script:IsBusy = $false

$hotkeyWindow.add_HotkeyPressed({
    if ($script:IsBusy) { return }
    $script:IsBusy = $true
    try {
        $cfg = Load-Config
        $apiKey = if (-not [string]::IsNullOrWhiteSpace($cfg.apiKey)) { $cfg.apiKey } else { $env:OPENAI_API_KEY }

        if ([string]::IsNullOrWhiteSpace($apiKey)) {
            $notifyIcon.ShowBalloonTip(
                4000,
                'OpenAI API Key Missing',
                'Right-click the tray icon -> Open config.json and set your apiKey (or set OPENAI_API_KEY).',
                [System.Windows.Forms.ToolTipIcon]::Warning
            )
            return
        }

        if ($cfg.autoCopySelection) {
            Wait-ModifiersReleased
            [System.Windows.Forms.SendKeys]::SendWait('^c')
            Start-Sleep -Milliseconds 120
        }

        if (-not [System.Windows.Forms.Clipboard]::ContainsText()) {
            $notifyIcon.ShowBalloonTip(
                2500,
                'No Text Found',
                'Select some text or copy text to the clipboard first.',
                [System.Windows.Forms.ToolTipIcon]::Info
            )
            return
        }

        $inputText = [System.Windows.Forms.Clipboard]::GetText()
        if ([string]::IsNullOrWhiteSpace($inputText)) {
            return
        }

        $model = if (-not [string]::IsNullOrWhiteSpace($cfg.model)) { $cfg.model } else { 'gpt-4o-mini' }
        $corrected = Invoke-ChatGptGrammarFix -Text $inputText -ApiKey $apiKey -Model $model

        [System.Windows.Forms.Clipboard]::SetText($corrected)

        if ($cfg.autoPaste) {
            Start-Sleep -Milliseconds 60
            [System.Windows.Forms.SendKeys]::SendWait('^v')
        }

        $preview = if ($corrected.Length -gt 120) { $corrected.Substring(0, 120) + '...' } else { $corrected }
        $notifyIcon.ShowBalloonTip(
            3000,
            'Grammar Fixed & Copied',
            $preview,
            [System.Windows.Forms.ToolTipIcon]::Info
        )
    } catch {
        $errMsg = $_.Exception.Message
        if ($errMsg.Length -gt 150) { $errMsg = $errMsg.Substring(0, 150) + '...' }
        $notifyIcon.ShowBalloonTip(
            4000,
            'ChatGPT Grammar Error',
            $errMsg,
            [System.Windows.Forms.ToolTipIcon]::Error
        )
    } finally {
        $script:IsBusy = $false
    }
})

$notifyIcon.ShowBalloonTip(
    2500,
    'ChatGPT Grammar Shortcut Active',
    "Press $($config.hotkey) to fix grammar and copy to clipboard.",
    [System.Windows.Forms.ToolTipIcon]::Info
)

try {
    [System.Windows.Forms.Application]::Run()
} finally {
    $notifyIcon.Visible = $false
    $notifyIcon.Dispose()
    $hotkeyWindow.Dispose()
    $mutex.ReleaseMutex()
    $mutex.Dispose()
}
