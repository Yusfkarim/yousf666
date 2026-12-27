#!/usr/bin/env bash
# Builds the APK and publishes it on a GitHub release.
#
#   bash tools/release.sh            # builds, then uses the version in ./version
#   TAG=arcode-v1.0.4 bash tools/release.sh
#
# Requires the gh CLI (authenticated) and, unless ARCODE_TOOLCHAIN points at a
# ready toolchain, a previous run of tools/bootstrap.sh.
#
# Assets normally upload to uploads.github.com. On networks where that host is
# blocked the script keeps a copy in release/ instead, so the APK can be
# committed and downloaded straight from the repository.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$here/.." && pwd)"

version_name="$(cut -d+ -f1 "$root/version")"
tag="${TAG:-arcode-v$version_name}"
apk="$root/build/arcode-mobile-$version_name.apk"
kept="$root/release/arcode-mobile-$version_name.apk"

if [ ! -f "$apk" ]; then
  echo "==> building"
  (cd "$root" && bash tools/build.sh)
fi

[ -f "$apk" ] || { echo "missing $apk" >&2; exit 1; }

repo="$(gh repo view --json nameWithOwner -q .nameWithOwner)"
mkdir -p "$root/release"
cp "$apk" "$kept"
link="https://github.com/$repo/raw/main/arcode_android/release/$(basename "$apk")"

notes="$(cat <<EOF
Arcode for Android $version_name — the gate-free Arcode workspace as a single APK.

- Android 7.0+ (API 24), ~200 KB, signed, no Play services and no account needed.
- Direct mode: stream replies from your own key (OpenAI-compatible, OpenRouter,
  DeepSeek, Groq, Anthropic, Gemini).
- Engine mode: connect to \`opencode serve\` on your computer on the same network.
- Sessions, keys and settings stay on the device; six themes; Sorani Kurdish RTL UI.

**Download:** [$link]($link)

Install: open the link on the phone, download
\`$(basename "$apk")\`, allow installing unknown apps for your browser or file
manager, then open the file. SHA-256: \`$(sha256sum "$apk" | cut -d' ' -f1)\`
EOF
)"

if gh release view "$tag" >/dev/null 2>&1; then
  echo "==> release $tag exists"
else
  echo "==> creating release $tag"
  gh release create "$tag" --title "Arcode for Android $version_name" --notes "$notes" --latest
fi

gh release edit "$tag" --title "Arcode for Android $version_name" --notes "$notes" >/dev/null

if gh release upload "$tag" "$apk" --clobber 2>/dev/null; then
  echo "==> asset uploaded"
else
  echo "==> asset upload unavailable on this network"
  echo "    commit and push release/$(basename "$apk") to publish the download link:"
  echo "    $link"
fi
