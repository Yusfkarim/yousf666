# Arcode for Android

A native Android build of [Arcode](https://github.com/e2sy/arcode-opensource) — the
gate-free AI coding workspace — packaged as a single installable APK.

- **Package:** `ai.arcode.mobile`
- **Version:** `1.0.5` (versionCode `6`)
- **Requires:** Android 7.0 (API 24) or newer
- **APK:** `build/arcode-mobile-1.0.5.apk` (~194 KB, signed)
- **Download (Vercel):** <https://arcode-apk.vercel.app/arcode-mobile-1.0.5.apk>
- **Download (GitHub):** <https://github.com/Yusfkarim/yousf666/raw/main/docs/arcode-mobile-1.0.5.apk>
- **Landing page:** <https://arcode-apk.vercel.app/>
- **Mirrors:** [jsDelivr](https://cdn.jsdelivr.net/gh/Yusfkarim/yousf666@main/docs/arcode-mobile-1.0.5.apk) · [Statically](https://cdn.statically.io/gh/Yusfkarim/yousf666/main/docs/arcode-mobile-1.0.5.apk)
- **Release notes:** <https://github.com/Yusfkarim/yousf666/releases/tag/arcode-v1.0.5>

## What it does

Arcode on the desktop is an Electron window over the OpenCode engine. Android has
no Electron and no Node, so the app keeps the product and rebuilds the shell:

| Desktop | Android |
| --- | --- |
| Electron window + renderer | One Java `Activity` + `WebView` hosting `assets/www` |
| Node main process (HTTP, files, keychain) | `JavascriptInterface` bridge (`ArcodeNative`) over `HttpURLConnection` + `SharedPreferences` |
| Chat with your own key | Same, streaming SSE, parsed in JS |
| Chat through `opencode serve` | Same routes: `/api/info`, `/api/session`, `/api/session/:id/message`, `/api/session/:id/prompt`, `/api/model` |
| Arcode palette, six themes | Re-implemented in CSS variables (`arcode-dark`, `arcode-light`, `midnight`, `forest`, `rose`, `amoled`) |
| Kurdish RTL interface | Same strings, RTL layout, Vazirmatn embedded |

Two connection modes, chosen on the first screen:

1. **Direct API key** — talk to the provider from the phone: OpenAI-compatible
   (OpenAI, OpenRouter, DeepSeek, Groq, any `/v1` endpoint), Anthropic, or Google
   Gemini. Keys stay in the app's private storage and are never sent anywhere
   except to the provider you configured.
2. **Arcode / OpenCode engine** — point the app at `opencode serve` running on
   your computer (`http://192.168.1.20:4096`), optionally with `x-arcode-key`.
   If `projectDir` is set, sessions are created in that directory on the engine.

Everything else works offline-first: sessions, titles, model choice, theme,
language and the system prompt are stored as one JSON document in
`SharedPreferences`, so the app reopens exactly where you left it.

## Layout

```
arcode_android/
├── AndroidManifest.xml            package, permissions, single activity
├── version                        1.0.5+6  (build.sh splits name/code)
├── src/ai/arcode/mobile/
│   ├── MainActivity.java          WebView host, back handling, lifecycle
│   ├── Bridge.java                the only native surface the UI may call
│   ├── Net.java                   pooled HTTP: whole-body and line-streaming
│   └── Store.java                 one JSON document in app-private prefs
├── assets/www/
│   ├── index.html                 view shell (onboarding/home/chat/settings)
│   ├── styles.css                 themes, layout, markdown, code blocks
│   ├── core.js                    pure logic: i18n, providers, SSE, markdown
│   ├── app.js                     rendering, navigation, streaming, persistence
│   └── fonts/                     Vazirmatn (OFL)
├── res/values/                    theme + strings, launcher icons in mipmap-*
├── tools/build.sh                 aapt2 → javac → d8 → zipalign → apksigner
├── tools/bootstrap.sh             fetches a JDK 17 + Android 34 toolchain
├── tools/release.sh               build + upload the APK to a GitHub release
└── test/                          node tests (logic + jsdom UI smoke tests)

The built APK also lives in `docs/` at the repository root. Vercel project
`arcode-apk` fetches it at build time and serves it from a different host, which
is what the public download link points at — see `tools/vercel/README.md`.
```

`core.js` is deliberately DOM-free so the provider contract, the SSE parser and
the markdown renderer are testable without a browser.

## Build

The build needs no Gradle and no Android Studio — only a JDK and
build-tools/platform jars:

```sh
cd arcode_android
bash tools/bootstrap.sh                      # once, downloads the toolchain
ARCODE_TOOLCHAIN=$PWD/.toolchain bash tools/build.sh
```

`tools/bootstrap.sh` assembles Temurin JDK 17, build-tools 34.0.0 and platform 34
from <https://github.com/whynusn/android-sdk-bundle> (a mirror for restricted
networks) into `ARCODE_TOOLCHAIN` (default `.toolchain`). Point `ARCODE_TOOLCHAIN`
at an existing Android SDK if you already have one.

Signing uses `keystore/arcode.jks` (alias `arcode`, store/key password
`arcode-mobile`, CN=Arcode Mobile, valid 30 years). Override with
`ARCODE_KEYSTORE` / `ARCODE_STOREPASS` for your own key. Keep that keystore: an
app update must be signed with the same key or Android refuses to install it.

The script prints the signed APK path and verifies the signature
(v1 + v2 + v3) at the end.

## Test

```sh
cd arcode_android
npm install          # jsdom, only needed for the UI tests
npm test
```

- `test/core.test.js` — URLs, provider request builders, SSE decoding, model
  parsing, engine routes, markdown escaping, i18n completeness (every English
  string must have a Kurdish one), state normalisation.
- `test/ui.test.js` — boots the real `index.html` in jsdom with a stub bridge and
  drives it: onboarding, first chat with a streamed reply, model sheet, theme and
  language switching, engine connection test, persistence across a reload, back
  navigation.

## Install

1. Open <https://arcode-apk.vercel.app/> (or a download link) on the phone. The APK is mirrored
   on Vercel and on GitHub (`docs/` on `main`), plus jsDelivr and Statically,
   because some networks block `raw.githubusercontent.com` but not the others.
2. Allow "install unknown apps" for the browser or file manager that opens it.
3. Open `arcode-mobile-1.0.5.apk` and install. Android 7.0 or newer.

The APK is signed with `keystore/arcode.jks`; every future release is signed with
the same key, so updates install over the previous version. If you rebuild with a
different key, uninstall the old app first.

## Limitations (honest ones)

- This is a faithful **re-implementation** of the Arcode experience for Android,
  not the Electron binary. Terminal tool output, local file editing and MCP
  servers kept running on the desktop are not reproduced inside the phone; those
  live behind the engine mode, where the engine on your computer does the work.
- Direct mode needs the provider to accept requests from a mobile client
  (all three supported providers do; for Anthropic the app sends the
  `anthropic-dangerous-direct-browser-access` header).
- The APK is built and tested here by building, unit/UI tests and static
  inspection; it was not installed on a physical device in this environment.
- Engine mode expects the phone and computer on the same network, and the engine
  must be reachable over plain HTTP (`usesCleartextTraffic` is enabled for that).
