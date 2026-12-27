#!/usr/bin/env bash
# Fetches a self-contained Android build toolchain (Temurin JDK 17, build-tools
# 34, platform 34) from the public android-sdk-bundle mirror on GitHub.
#
# Usage:  tools/bootstrap.sh [cache-dir]
# Env:    ARCODE_TOOLCHAIN  (default: $TMPDIR/arcode-toolchain)
set -euo pipefail

CACHE="${1:-${ARCODE_TOOLCHAIN:-${TMPDIR:-/tmp}/arcode-toolchain}}"
BUNDLE="https://github.com/whynusn/android-sdk-bundle.git"

if [ -x "$CACHE/jdk/bin/javac" ] \
  && [ -x "$CACHE/sdk/build-tools/34.0.0/aapt2" ] \
  && [ -x "$CACHE/sdk/build-tools/34.0.0/d8" ] \
  && [ -f "$CACHE/sdk/platforms/android-34/android.jar" ]; then
  echo "toolchain already present in $CACHE"
  exit 0
fi

echo "fetching toolchain into $CACHE"
mkdir -p "$CACHE"
WORK="$CACHE/.download"
rm -rf "$WORK"
mkdir -p "$WORK"

git clone --depth 1 --filter=blob:none --sparse "$BUNDLE" "$WORK/bundle"
(
  cd "$WORK/bundle"
  git sparse-checkout set --no-cone \
    "/OpenJDK17.tar.gz.part-00" \
    "/OpenJDK17.tar.gz.part-01" \
    "/OpenJDK17.tar.gz.part-02" \
    "/build-tools_r34-linux.zip" \
    "/platform-34_r03.zip"
)

echo "unpacking JDK"
mkdir -p "$CACHE/jdk"
cat "$WORK/bundle/OpenJDK17.tar.gz.part-"* > "$WORK/jdk.tar.gz"
tar xzf "$WORK/jdk.tar.gz" -C "$CACHE/jdk" --strip-components=1

echo "unpacking build-tools + platform"
mkdir -p "$CACHE/sdk/build-tools" "$CACHE/sdk/platforms"
unzip -q -o "$WORK/bundle/build-tools_r34-linux.zip" -d "$WORK/build-tools"
unzip -q -o "$WORK/bundle/platform-34_r03.zip" -d "$WORK/platform"
rm -rf "$CACHE/sdk/build-tools/34.0.0" "$CACHE/sdk/platforms/android-34"
mv "$WORK/build-tools/android-14" "$CACHE/sdk/build-tools/34.0.0"
mv "$WORK/platform/android-34" "$CACHE/sdk/platforms/android-34"

rm -rf "$WORK"
echo "toolchain ready:"
"$CACHE/jdk/bin/javac" -version
"$CACHE/sdk/build-tools/34.0.0/aapt2" version
