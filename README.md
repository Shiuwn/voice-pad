# Vibe Key Mobile

**English** · [简体中文](README.zh-CN.md) · [Website](https://vibe-key-mobile.vercel.app/en/) · [User guide](https://vibe-key-mobile.vercel.app/en/guide/) · [Quick start](#quick-start) · [Build and test](#build-and-test)

Turn your Android phone or iPhone into a voice keyboard for Windows or Mac. Click the prompt field in Cursor, Claude Code or Codex CLI, hold the microphone on your phone and describe a change. Release to insert the text, review it on your computer, then tap **Send**.

Save recurring prompts as [custom keys](#shortcuts-and-sending) or use [offline dictation](#offline-dictation) with your own vocabulary. Your devices connect directly over the local network. No account or API key is required.

## Android screenshots

| Dictate and review | Customize shortcuts | Set up offline Whisper |
| :---: | :---: | :---: |
| [<img src="web/public/android/en-1.png" width="250" alt="Voice keyboard with a draft prompt and the Hold to talk and Send controls">](web/public/android/en-1.png) | [<img src="web/public/android/en-2.png" width="250" alt="Shortcut editor with a custom Test key and the Add shortcut button">](web/public/android/en-2.png) | [<img src="web/public/android/en-3.png" width="250" alt="Windows Whisper selected with Nuxt, TypeScript and Vercel in the custom vocabulary">](web/public/android/en-3.png) |

*These Android test screens show a simulated Windows connection and sample text. Select an image to enlarge it.*

## Quick start

Pick one phone app and one desktop receiver. The paths under `dist/` refer to local build outputs.

| Platform | Installation and permissions |
| --- | --- |
| Android 9+ | Install the [release-signed APK](https://vibe-key-mobile.vercel.app/downloads/VibeKeyMobile.apk). Allow camera access for pairing and microphone access for dictation. |
| iOS 17+ | Open `ios/VibeKeyMobile.xcodeproj` in Xcode, select a development team and your iPhone, then sign and run. Allow local network, camera and microphone access. Apple dictation also needs speech recognition permission. |
| Windows | Run `dist/VibeKeyMobile.exe` directly. Allow private networks only in the firewall. The 32-bit build targets Windows 7 and later. Testing on Windows 7 hardware is pending. |
| Apple Silicon Mac, macOS 15+ | Unzip `dist/VibeKeyMobile-Mac.zip` and move the app to Applications. The build uses an ad hoc signature and has no Apple notarization. Open the waveform menu bar icon and enable Vibe Key Mobile in System Settings → Privacy & Security → Accessibility. Allow local network access and incoming connections. |

1. **Pair.** Connect both devices to the same trusted Wi-Fi network. Select **Show QR code** on Windows or Wi-Fi pairing in the Mac menu bar. On your phone, open **Pair computer → Scan QR code**. You can also transfer the full Mac pairing string over a trusted channel and paste it manually.
2. **Try a sentence.** Close the pairing window. Click into a blank Notepad or Notes document. Hold the voice button on your phone and wait for the listening indicator. After granting microphone access for the first time, hold again. Say “Debounce the search field by 300 milliseconds.” Release and review the text. By default, only **Send** presses Enter.
3. **Start coding.** Focus the chat or terminal input and dictate a change. The latest transcript stays in the phone draft. To revise it, select the text to replace on your computer, edit the draft and tap **Insert**. **Send** only presses Enter. The next dictation replaces your phone draft.

**Languages.** The site and apps support Chinese, English, Japanese, Korean, Spanish, Portuguese, French, German and Russian. Apps follow the system UI language. You can set a per-app language on supported systems. Choose Chinese or English for dictation separately. Android’s bundled Vosk model recognizes Chinese only. Custom key labels and phrases stay as written.

### Running in the background

- **Windows.** Closing or minimizing hides the QR code and keeps the receiver in the system tray. Click the icon or launch the app again to restore the window. Right-click to pause, resume, revoke pairings or quit. Check the hidden icons area if necessary. Pairing codes hide after 60 seconds.
- **Mac.** Use the waveform menu bar icon to pause or quit. The app has no Dock icon. Quit before replacing it during updates. Pairings are preserved. If necessary, grant Accessibility access again and restart the app. A copied pairing string clears after 60 seconds if the clipboard is unchanged.

## Shortcuts and sending

The first row contains Undo, New line and Paste. Tap **More** to expand the keyboard. Use **Edit** to change, add or hide keys, or long-press a key to edit it. With per-app layouts enabled, wait a few seconds for the app name on your phone to match the active desktop window.

| Action field | Result |
| --- | --- |
| `text:Run the tests, fix failures and summarize the changes.` | Insert a reusable prompt. |
| `Cmd+Shift+P` | Open the command palette in compatible editors. Windows maps Cmd to Ctrl and Cmd+Tab to Alt+Tab. |
| `Shift+Enter` | Insert a line break in apps that support this shortcut. |
| `F7` | Undo an unsent edit in compatible Codex CLI terminals. Regular Undo uses Cmd+Z. |
| `Ctrl+C` | Send an interrupt after confirmation. In Codex CLI this can clear a nonempty draft while awaiting input. With an empty prompt or a running task it can exit or interrupt the session. |

Combine Cmd, Ctrl, Alt or Option, Shift with letters, numbers, `-`, `=`, Enter, Tab, Space, Esc, Delete or arrow keys. Add F7 and Ctrl+C yourself if needed. **Clear** beside the phone draft only clears local text. Terminal key handling varies. The receiver cannot identify the active terminal tab, shell process or draft contents, or undo a submitted request.

**Manual send** lets you place the Send key on either side and optionally tap to start and stop recording. **Auto-send on release** is available on Mac. It waits for both release and recognition to finish, then pastes the transcript and presses Enter once. Edited drafts, saved phrases and input-method dictation do not trigger automatic Enter. Enter can execute a command immediately in a terminal.

## Offline dictation

### Phone

Android’s included Vosk Small model needs time to unpack on first use. You can dictate into the draft even while disconnected. System dictation may go online. Android error 2 indicates a network failure. If speech services are unavailable, dictate with the phone keyboard into the draft and tap **Insert**. On iPhone, Apple dictation requires on-device recognition by default, subject to device and language support. Disabling offline mode may send audio to Apple.

### Windows Whisper

1. Click **Choose model** or **Manage models**. Select **Base (148 MB)** or **Large V3 Turbo Q5_0 (574 MB)**. Start with Base on older PCs. Choose Hugging Face or the third-party HF-Mirror in the model submenu. Downloads can be canceled or retried. Startup never downloads weights automatically.
2. If the Base download fails, try switching sources. Downloads support the current user’s manual Windows proxy settings. The `HTTPS_PROXY` environment variable takes priority. When a manual system proxy is detected, you can select the direct HF-Mirror option to download without the proxy. Alternatively, download the matching binary below in a browser and choose **Import model…** in that model’s submenu. Other quantizations, English-only base.en and Core ML files are incompatible.
3. The receiver checks file size and SHA-256 and attempts to load the model. Download a fresh copy on verification failure. Check free space and write permissions for disk errors. Free RAM or switch to Base for loading errors. Both models can coexist under `%LOCALAPPDATA%\VibeKeyMobile\`. Switching verifies the selected model. Removing the current model leaves other models and pairings intact.
4. Once ready, select **Whisper · Offline on Windows** on Android or enable Windows Whisper on iPhone. After changing computers on Android, select desktop transcription again. Confirm sending manually on Windows.

| [whisper.cpp](https://github.com/ggml-org/whisper.cpp/tree/v1.5.4) model | SHA-256 |
| --- | --- |
| [ggml-base.bin](https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin) | `60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe` |
| [ggml-large-v3-turbo-q5_0.bin](https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo-q5_0.bin) | `394221709cd5ad1f40c46e6031ca61bce88931e6e088c188294c6d5a55ffa7e2` |

### Mac WhisperKit

Choose **Download WhisperKit · Large V3 Turbo (632 MB)** in the Mac menu bar. Reopen the menu to see progress. The first load creates a local cache. Once ready, choose **WhisperKit · Offline on Mac** on Android or enable Mac WhisperKit on iPhone. Removing the model from the menu preserves pairings. The app stores files in `~/Library/Application Support/VoicePad/WhisperKit` and uses [WhisperKit 1.1.1](https://github.com/argmaxinc/argmax-oss-swift/tree/v1.1.1) and [Large V3 Turbo](https://huggingface.co/argmaxinc/whisperkit-coreml/tree/main/openai_whisper-large-v3-v20240930_turbo_632MB).

### Custom vocabulary and long recordings

With desktop transcription selected, open **Custom vocabulary** in phone settings. Enter one term per line with the desired capitalization, such as `Nuxt`, `TypeScript` or `Claude Code`. Saving removes blank lines and duplicates and joins terms with a comma and space, up to 200 UTF-8 bytes. Clear and save to disable it. Vocabulary is stored on your phone and sent encrypted with desktop transcription audio. It guides recognition. Always check names and paths.

Desktop recording lasts up to two minutes. Audio is processed in memory and the receiver saves no audio files. Split longer requests, especially on older CPUs or during first load. The phone waits up to four minutes for transcription. The original focus token expires after three minutes. If it expires, check your phone draft and computer cursor before inserting manually.

## Troubleshooting

- **Timeout.** Check TCP 39681, the firewall and guest Wi-Fi isolation. Windows uses private IPv4. Use **Switch network** to select another adapter or **Refresh network** after connecting. Mac prefers en0 and offers IPv4 and link-local IPv6 in its dual-stack code. The phone switches addresses only if connecting or receiving the initial challenge fails. Sent commands are never replayed. Try a phone hotspot and scan again whenever the computer IP changes.
- **Sent but no text.** Test a regular text field. Mac overwrites the clipboard and simulates Cmd+V. Windows simulates Unicode input. Elevated windows, terminals and custom controls can ignore it. “Sent” means dispatched. Check the computer before retrying after a timeout.
- **Focus changed.** Automatic insertion checks the target at recording start and delivery. Browsers and terminals may report multiple inputs as one control. Manual insertions, phrases and shortcuts act on the current focus. Avoid sensitive windows.
- **Pairing security.** QR codes and pairing strings grant keyboard control. Never share them or expose the port publicly. Paired phones share a key. Forgetting a computer clears only the phone record. Revoke all pairings on the computer if a phone is lost. Keys are stored in Android app-private preferences, iPhone Keychain, a Windows user DPAPI-protected file or the Mac user’s Application Support/VoicePad directory. Mac storage is not hardware-backed.
- **Data flow.** Phone and desktop exchange text, key commands, desktop transcription audio and vocabulary directly over AES-256-GCM with a fresh challenge per request. The desktop returns the foreground app name. There is no relay server. System and keyboard dictation follow their provider’s data handling.

## Build and test

Run the scripts from the repository root. Initial builds need network access.

| Target | Commands and requirements |
| --- | --- |
| Android | JDK 17, Android SDK platform 35 and build-tools 35.0.0. Set `ANDROID_HOME` and run `bash android.sh`. It fetches and verifies the Vosk Chinese model, Vosk Android, JNA and ZXing core 3.5.3. See `android/assets` for licenses. |
| Windows | Linux or WSL with Go 1.20.14 and MinGW-w64 i686 POSIX compilers (Ubuntu package `g++-mingw-w64-i686-posix`). Run `bash windows.sh` to verify the pinned whisper.cpp source, embed SSE2 and AVX2 engines, run host tests and perform static checks. Run `build/receiver.test.exe` on Windows. |
| Mac | Install Xcode. Run `bash mac.sh` to fetch and verify WhisperKit source, then `bash test.sh`. A loopback receiver on port 39682 tests Java/Swift authentication, Unicode, token reuse rejection and shortcuts without emitting real keystrokes. |
| iPhone | Boot an iPhone simulator and run `bash ios.sh`. Optionally set `SIMULATOR` to its UDID. After building the Mac app, run `bash ios.sh test` on a dedicated simulator. The test changes and restores the first default key. Pair manually in the simulator. Simulator builds cannot be installed on real phones. |

Desktop model weights are downloaded separately. Check camera pairing, Wi-Fi, recognition quality, focus switching and input in target apps on physical devices before release.

### Android signing and updates

The website distributes release-signed APKs starting with 0.7.1. Install the update directly over the website’s 0.7 build. The APK includes proof of signing key rotation so Android can retain existing pairings and settings. Builds signed with an unrelated key may conflict. Uninstalling erases local data.

Verify the download with `apksigner verify --verbose --print-certs VibeKeyMobile.apk`. The release certificate SHA-256 fingerprint is `e2e66fb98572cdbd54d84d072fbe5b7dfbd3db88efa69be476e210de078926cb`.

- For development, `bash android.sh` produces `dist/VibeKeyMobile-debug.apk`. In WSL, you can use the Windows JDK and SDK with a mounted path for `ANDROID_HOME`. For SDK 34 set `ANDROID_PLATFORM=34` and `ANDROID_BUILD_TOOLS=34.0.0`.
- Maintainers run `bash android.sh release` to build the website’s `dist/VibeKeyMobile.apk`. Point `VIBE_SIGNING_DIR` to the directory containing `release.p12` (alias `vibe-key-mobile`) and `release.lineage`. Point `VIBE_SIGNING_PASSWORD_FILE` to a separate password file. Keep secure backups outside the repository and reuse the same key and lineage for future updates.

## Nuxt and Vercel

The website includes a home page and a guide in each of nine languages, for 18 pages. Chinese uses `/` and `/guide/`. Prefix either path with `en`, `ja`, `ko`, `es`, `pt`, `fr`, `de` or `ru`, as in `/en/guide/`. Localized Android screenshots use a test environment and sample drafts.

On `/` and `/guide/`, the site picks the first supported language in browser preference order and falls back to English. A manual choice is saved in this browser until you select **Use browser language**. Links with a language prefix always open in that language.

Use Node.js 22.12+ or 24. For development run `npm ci` and `npm run dev` in `web/`. Replace the example domain for static builds.

```sh
cd web
npm ci
export SITE_URL=https://your-domain.example
npm run generate
npm test
```

Serve `web/.output/public/` at the domain root. On Vercel set **Root Directory to `web`**. The included `web/vercel.json` handles the build and tests. Redeploy after changing variables or packages.

| Variable | Purpose |
| --- | --- |
| `SITE_URL` | Full HTTPS origin. Defaults to [VERCEL_PROJECT_PRODUCTION_URL](https://vercel.com/docs/environment-variables/system-environment-variables). With no origin, the build omits canonical URLs, language alternates and the sitemap. Preview pages use noindex and omit the sitemap. |
| `GITHUB_REPO_URL` | Header and footer repository link, defaulting to `https://github.com/Shiuwn/voice-pad`. Verify anonymous access. |
| `ANDROID_DOWNLOAD_URL`, `WINDOWS_DOWNLOAD_URL`, `MAC_DOWNLOAD_URL` | Public HTTPS links override local `dist/` files. Git ignores build outputs, so publish packages to GitHub Releases or object storage first. Missing packages are shown as unpublished. Avoid secrets in URLs and verify downloads after deployment. |
