# ChatGPT Grammar Shortcut

A lightweight Windows background utility (no Python or Node.js required) that registers a global keyboard shortcut (`Ctrl+Alt+G` by default), sends your selected or clipboard text to ChatGPT (`gpt-4o-mini`), and automatically copies the grammatically corrected result to your clipboard.

## Setup

1. Open `config.json` and paste your OpenAI API key into `"apiKey"` (or set the `OPENAI_API_KEY` Windows environment variable).
2. Double-click `Start-GrammarShortcut.vbs` to run it in the background.
   - An icon will appear in your Windows System Tray (bottom-right).
   - Right-click the tray icon to open `config.json` or exit.

## Usage

1. Highlight any text in any app (browser, Word, Notepad, Slack, etc.) — or copy text to your clipboard.
2. Press **`Ctrl+Alt+G`**.
3. Wait ~1 second for the notification: **"Grammar Fixed & Copied"**.
4. Press `Ctrl+V` wherever you want to paste the corrected text.

## Configuration (`config.json`)

- `apiKey`: Your OpenAI API key (`sk-...`).
- `model`: OpenAI model to use (default: `gpt-4o-mini`).
- `hotkey`: Global shortcut key combination (default: `Ctrl+Alt+G`). Supports `Ctrl`, `Alt`, `Shift`, `Win` + a key.
- `autoCopySelection`: `true` to automatically copy highlighted text when the shortcut is pressed; `false` to only read what is already on the clipboard.
- `autoPaste`: `false` by default (only copies to clipboard). Set to `true` to also automatically paste over the selected text.

## Optional: Run Automatically on Windows Startup

1. Press `Win + R`, type `shell:startup`, and press Enter.
2. Right-click `Start-GrammarShortcut.vbs` -> **Create shortcut** (or copy a shortcut of it) into the Startup folder.
