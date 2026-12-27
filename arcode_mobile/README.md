# Arcode Mobile (ئارکۆد بۆ ئەندرۆید)

Arcode for Android: the same gate-free idea as
[`e2sy/arcode-opensource`](https://github.com/e2sy/arcode-opensource), rebuilt as
a native Android app instead of an Electron window.

The desktop app is an Electron shell around the OpenCode engine, which only
ships binaries for Windows, Linux and macOS — there is no Android build of that
engine. So the Android app keeps the part that matters on a phone:

| Mode | What it does |
| --- | --- |
| **Direct with an API key** | Streams replies from OpenAI-compatible APIs (OpenAI, OpenRouter, DeepSeek, Groq, any custom `/v1` base URL), Anthropic and Google Gemini. No computer involved; the key stays in the app's private storage. |
| **Arcode / OpenCode engine** | Connects to `opencode serve` running on your own PC or server (`/api/info`, `/api/session`, `/api/session/:id/message`, `/api/session/:id/prompt`), lists sessions, sends prompts and streams the answers back. |

Everything else mirrors the desktop look and feel: Arcode's dark palette
(`#101010` base, `#60a5fa` accent), six themes, Markdown with copyable code
blocks, session history, and a fully RTL Kurdish (Sorani) interface next to
English.

## Install

Grab the APK from the latest `arcode-v*` release on this repository and open it
on the phone (Android 7.0 / API 24 or newer). Allow install from unknown
sources when Android asks.

## First run

1. Pick **Direct with an API key**, choose a provider, paste the key, tap
   **Fetch models**, then **Start**.
   Or pick **Arcode / OpenCode engine** and enter `http://<pc-ip>:4096`
   (start it with `opencode serve --hostname 0.0.0.0`).
2. Tap **Test connection** to confirm the app can reach your provider/engine.
3. Chat. Sessions are stored on the device.

## Build

The Android wrapper is generated in CI on every push, so only the Dart source is
committed here:

```sh
cd arcode_mobile
flutter create --platforms=android --org com.arcode --project-name arcode_mobile .
python3 ../.github/scripts/prepare_arcode_android.py \
  --android-dir android --icons android_icons --project-dir .
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter build apk --release
```

`.github/workflows/arcode-android.yml` runs exactly those steps and publishes
`arcode-mobile-<version>.apk` to the `arcode-v<version>` GitHub release.

## Privacy

API keys and engine keys are written to `SharedPreferences` inside the app's
private sandbox, are never logged, and only leave the device in the request that
goes to the endpoint you configured.
