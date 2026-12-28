# Telegram APK Worker

Automatically sends every new `arm64-v8a` release APK (must be <= 50 MB for Telegram Bot API `sendDocument`) straight to your phone via Telegram — works for both **GitHub Actions cloud builds** and **local PC builds**.

## 1. Create a Telegram Bot & Find Your Chat ID
1. Open Telegram, message `@BotFather`, run `/newbot`, and copy the bot token.
2. Open your new bot's chat and send `hi`.
3. Create `.env.telegram.local` in the repo root (already gitignored by `.env*`):
   ```env
   TELEGRAM_BOT_TOKEN=your_bot_token_here
   ```
4. Discover your numeric chat ID:
   ```powershell
   node scripts/telegram-apk-worker/send-apk.mjs --get-chat-id
   ```
5. Add it to `.env.telegram.local`:
   ```env
   TELEGRAM_CHAT_ID=your_numeric_chat_id_here
   ```

## 2. Cloud Builds (GitHub Actions)
Add two repository secrets under **Settings → Secrets and variables → Actions**:
- `TELEGRAM_BOT_TOKEN`
- `TELEGRAM_CHAT_ID`

`.github/workflows/android-build.yml` uploads the built APK to Telegram automatically after every successful build (or skips cleanly when secrets are unset).

## 3. Local PC Builds (Watcher)
Keep the watcher running in a terminal while developing — it waits until Gradle finishes writing the APK, checks SHA-256 so duplicates are skipped, and uploads to Telegram:
```powershell
node scripts/telegram-apk-worker/send-apk.mjs --watch
```

Useful flags:
- `--once` — send the current APK once and exit
- `--force` — resend even if the SHA-256 matches the last sent build
- `--dry-run` — verify file stability, SHA-256, and caption without sending
- `--file <path>` — watch/send a custom APK path
- `--label <text>` — include a custom version label in the caption
