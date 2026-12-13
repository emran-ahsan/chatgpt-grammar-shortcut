# Using ChatGPT Grammar Fix on iPhone

You have two ways to use this on your iPhone:

---

## Option 1: As a Website Link + Home Screen App (PWA)

The `web/` folder contains a mobile-friendly web app (`index.html` + `manifest.json`).

### Get a Live Website Link (`https://...`) in 30 Seconds
1. Go to [Netlify Drop](https://app.netlify.com/drop) (or GitHub Pages / Cloudflare Pages / Vercel) in your browser.
2. Drag and drop the **`web`** folder (`C:\Users\emran\.gemini\antigravity\scratch\chatgpt-grammar-shortcut\web`).
3. You will immediately get a live `https://...` website link!

### Add It as a Shortcut on Your iPhone
1. Open that website link in **Safari** on your iPhone.
2. Tap **Settings** in the app and paste your OpenAI API key (`sk-...`). It is saved locally on your iPhone.
3. Tap the **Share** button (square with up-arrow) in Safari -> **Add to Home Screen**.
4. Now you have a one-tap **Grammar Fix** app icon on your iPhone Home Screen!

---

## Option 2: Native iPhone Shortcut (Works in Any App via Back Tap or Share Sheet)

If you want a **true system-wide shortcut** on iPhone (so you can highlight text in WhatsApp/Notes/Mail, trigger it, and have the fixed text auto-copied to your clipboard without opening Safari):

1. Open the **Shortcuts** app on your iPhone and tap **+** (New Shortcut).
2. Add these actions in order:
   1. **Receive** `Text` from **Share Sheet** *(optional: if no input, use **Get Clipboard**)* — or simply start with **Get Clipboard**.
   2. **Dictionary**:
      - `model`: `gpt-4o-mini`
      - `temperature`: `0.1`
      - `messages`: **List** of two **Dictionaries**:
        - Item 1: `role` = `system`, `content` = `Fix grammatical, spelling, and punctuation errors. Return ONLY the corrected text.`
        - Item 2: `role` = `user`, `content` = `[Clipboard]` (or Shortcut Input)
   3. **Get Contents of URL**:
      - URL: `https://api.openai.com/v1/chat/completions`
      - Method: `POST`
      - Headers:
        - `Authorization`: `Bearer YOUR_OPENAI_API_KEY`
        - `Content-Type`: `application/json`
      - Request Body: `JSON` -> set to your **Dictionary** (or build the JSON directly).
   4. **Get Dictionary Value**:
      - Key: `choices` from `Contents of URL`
   5. **Get Item from List**:
      - `First Item` from `Dictionary Value`
   6. **Get Dictionary Value**:
      - Key: `message.content` from `Item from List`
   7. **Copy to Clipboard**:
      - Copy `Dictionary Value` to Clipboard.
   8. **Show Notification**:
      - `"Grammar Fixed & Copied!"`
3. Name it **Fix Grammar**.
4. *(Optional)* Trigger it by **Double/Triple-Tapping the back of your iPhone**:
   - Go to **Settings -> Accessibility -> Touch -> Back Tap -> Double Tap** -> select **Fix Grammar**.
