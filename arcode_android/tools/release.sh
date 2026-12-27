#!/usr/bin/env bash
# Builds the APK and publishes it on a GitHub release.
#
#   bash tools/release.sh            # builds, then uses the version in ./version
#   TAG=arcode-v1.0.4 bash tools/release.sh
#
# Requires the gh CLI (authenticated) and, unless ARCODE_TOOLCHAIN points at a
# ready toolchain, a previous run of tools/bootstrap.sh.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$here/.." && pwd)"

version_name="$(cut -d+ -f1 "$root/version")"
tag="${TAG:-arcode-v$version_name}"
apk="$root/build/arcode-mobile-$version_name.apk"

if [ ! -f "$apk" ]; then
  echo "==> building"
  (cd "$root" && bash tools/build.sh)
fi

[ -f "$apk" ] || { echo "missing $apk" >&2; exit 1; }

notes="$(cat <<EOF
Arcode for Android $version_name — the gate-free Arcode workspace as a single APK.

- Android 7.0+ (API 24), ~200 KB, signed, no Play services and no account needed.
- Direct mode: stream replies from your own key (OpenAI-compatible, OpenRouter,
  DeepSeek, Groq, Anthropic, Gemini).
- Engine mode: connect to \`opencode serve\` on your computer on the same network.
- Sessions, keys and settings stay on the device; six themes; Sorani Kurdish RTL UI.

Install: download \`$(basename "$apk")\`, allow installing unknown apps for your
file manager or browser, then open the file.
EOF
)"

if gh release view "$tag" >/dev/null 2>&1; then
  echo "==> release $tag exists, uploading asset"
  gh release upload "$tag" "$apk" --clobber
  gh release edit "$tag" --title "Arcode for Android $version_name" --notes "$notes"
else
  echo "==> creating release $tag"
  gh release create "$tag" "$apk" \
    --title "Arcode for Android $version_name" \
    --notes "$notes" \
    --latest
fi

echo "==> https://github.com/$(gh repo view --json nameWithOwner -q .nameWithOwner)/releases/latest"
