#!/usr/bin/env bash
# Builds the APK and publishes it: GitHub release notes + GitHub Pages hosting.
#
#   bash tools/release.sh            # builds, then uses the version in ./version
#   TAG=arcode-v1.0.5 bash tools/release.sh
#
# Requires the gh CLI (authenticated) and, unless ARCODE_TOOLCHAIN points at a
# ready toolchain, a previous run of tools/bootstrap.sh.
#
# The APK is hosted from docs/ on the default branch, which GitHub Pages serves
# from <owner>.github.io/<repo>/ — a different host from raw.githubusercontent,
# so a blocked raw domain does not block the download. Release assets need
# uploads.github.com, which some networks block; when that happens the Pages copy
# is the download link and the script says so.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$here/.." && pwd)"
site="$(cd "$root/.." && pwd)/docs"

version_name="$(cut -d+ -f1 "$root/version")"
tag="${TAG:-arcode-v$version_name}"
apk="$root/build/arcode-mobile-$version_name.apk"
name="$(basename "$apk")"
kept="$site/$name"

if [ ! -f "$apk" ]; then
  echo "==> building"
  (cd "$root" && bash tools/build.sh)
fi

[ -f "$apk" ] || { echo "missing $apk" >&2; exit 1; }

repo="$(gh repo view --json nameWithOwner -q .nameWithOwner)"
owner="$(echo "${repo%%/*}" | tr '[:upper:]' '[:lower:]')"
short="${repo##*/}"

page_url="https://$owner.github.io/$short/$name"
vercel_url="https://arcode-apk.vercel.app/$name"
raw_url="https://github.com/$repo/raw/main/docs/$name"
jsdelivr_url="https://cdn.jsdelivr.net/gh/$repo@main/docs/$name"
statically_url="https://cdn.statically.io/gh/$repo/main/docs/$name"
sha256="$(sha256sum "$apk" | cut -d' ' -f1)"

mkdir -p "$site"
cp "$apk" "$kept"
touch "$site/.nojekyll"

# Pages may still be disabled on a fresh repository.
if ! gh api "repos/$repo/pages" >/dev/null 2>&1; then
  echo "==> enabling GitHub Pages from main:/docs"
  printf '{"source":{"branch":"main","path":"/docs"}}' \
    | gh api -X POST "repos/$repo/pages" --input - >/dev/null 2>&1 || true
fi

notes="$(cat <<EOF
Arcode for Android $version_name — the gate-free Arcode workspace as a single APK.

- Android 7.0+ (API 24), ~200 KB, signed, no Play services and no account needed.
- Direct mode: stream replies from your own key (OpenAI-compatible, OpenRouter,
  DeepSeek, Groq, Anthropic, Gemini).
- Engine mode: connect to \`opencode serve\` on your computer on the same network.
- Sessions, keys and settings stay on the device; six themes; Sorani Kurdish RTL UI.

**Download:** [$vercel_url]($vercel_url)

Mirrors if that host is blocked: [GitHub raw]($raw_url) ·
[jsDelivr]($jsdelivr_url) · [Statically]($statically_url) ·
[GitHub Pages]($page_url)

Install: open the link on the phone, download \`$name\`, allow installing unknown
apps for your browser or file manager, then open the file.
SHA-256: \`$sha256\`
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
  echo "==> release asset uploaded"
else
  echo "==> release asset upload unavailable on this network; the Pages copy is the link"
fi

echo
echo "downloaded from : $vercel_url"
echo "mirrors         : $page_url"
echo "                  $raw_url"
echo "                  $jsdelivr_url"
echo "                  $statically_url"
echo "sha256          : $sha256"
echo
echo "commit and push docs/$name so the hosted link serves the new build."
