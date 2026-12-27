#!/usr/bin/env bash
# Builds, aligns and signs the Arcode Android APK without Gradle.
#
# Usage:  tools/build.sh
# Env:    ARCODE_TOOLCHAIN  toolchain cache (default: $TMPDIR/arcode-toolchain)
#         ARCODE_KEYSTORE   release keystore (default: ./keystore/arcode.jks)
#         ARCODE_STOREPASS  keystore/key password (default: arcode-mobile)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CACHE="${ARCODE_TOOLCHAIN:-${TMPDIR:-/tmp}/arcode-toolchain}"
JAVA_HOME="$CACHE/jdk"
SDK="$CACHE/sdk"
BT="$SDK/build-tools/34.0.0"
PLATFORM="$SDK/platforms/android-34/android.jar"
KEYSTORE="${ARCODE_KEYSTORE:-$ROOT/keystore/arcode.jks}"
STOREPASS="${ARCODE_STOREPASS:-arcode-mobile}"
ALIAS="arcode"

export JAVA_HOME
export PATH="$JAVA_HOME/bin:$PATH"

for needed in "$JAVA_HOME/bin/javac" "$BT/aapt2" "$BT/d8" "$BT/zipalign" "$BT/apksigner" "$PLATFORM"; do
  if [ ! -e "$needed" ]; then
    echo "missing toolchain component: $needed" >&2
    echo "run: $ROOT/tools/bootstrap.sh" >&2
    exit 1
  fi
done

VERSION_RAW="$(tr -d '[:space:]' < "$ROOT/version")"
VERSION="${VERSION_RAW%%+*}"
VERSION_CODE="1"
if [[ "$VERSION_RAW" == *"+"* ]]; then
  VERSION_CODE="${VERSION_RAW##*+}"
fi

OUT="$ROOT/build"
rm -rf "$OUT"
mkdir -p "$OUT/res" "$OUT/gen" "$OUT/gen-src/ai/arcode/mobile" "$OUT/classes" "$OUT/dex" "$OUT/package"

cat > "$OUT/gen-src/ai/arcode/mobile/Config.java" <<EOF
package ai.arcode.mobile;

final class Config {
    static final String VERSION = "$VERSION";

    private Config() {
    }
}
EOF

echo "==> aapt2 compile"
"$BT/aapt2" compile --dir "$ROOT/res" -o "$OUT/res/resources.zip"

echo "==> aapt2 link (version $VERSION, code $VERSION_CODE)"
"$BT/aapt2" link \
  -o "$OUT/package/base.apk" \
  -I "$PLATFORM" \
  --manifest "$ROOT/AndroidManifest.xml" \
  --java "$OUT/gen" \
  -R "$OUT/res/resources.zip" \
  -A "$ROOT/assets" \
  --min-sdk-version 24 \
  --target-sdk-version 34 \
  --version-code "$VERSION_CODE" \
  --version-name "$VERSION" \
  --auto-add-overlay

echo "==> javac"
find "$ROOT/src" "$OUT/gen-src" "$OUT/gen" -name '*.java' > "$OUT/sources.txt"
"$JAVA_HOME/bin/javac" \
  -encoding UTF-8 \
  -source 8 -target 8 \
  -Xlint:-options -nowarn \
  -bootclasspath "$PLATFORM" \
  -classpath "$PLATFORM" \
  -d "$OUT/classes" \
  @"$OUT/sources.txt"

echo "==> d8"
(
  cd "$OUT/classes"
  find . -name '*.class' -print0 | xargs -0 "$BT/d8" \
    --release --min-api 24 --lib "$PLATFORM" --output "$OUT/dex"
)

echo "==> package"
cp "$OUT/package/base.apk" "$OUT/package/unsigned.apk"
(
  cd "$OUT/dex"
  zip -q "$OUT/package/unsigned.apk" classes.dex
)
"$BT/zipalign" -p -f 4 "$OUT/package/unsigned.apk" "$OUT/package/aligned.apk"

echo "==> sign"
if [ ! -f "$KEYSTORE" ]; then
  mkdir -p "$(dirname "$KEYSTORE")"
  "$JAVA_HOME/bin/keytool" -genkeypair -v \
    -keystore "$KEYSTORE" \
    -storetype PKCS12 \
    -alias "$ALIAS" \
    -keyalg RSA -keysize 2048 -validity 10950 \
    -storepass "$STOREPASS" -keypass "$STOREPASS" \
    -dname "CN=Arcode Mobile, OU=Arcode, O=Arcode, L=Kurdistan, C=IQ" >/dev/null
fi

APK="$ROOT/build/arcode-mobile-$VERSION.apk"
"$BT/apksigner" sign \
  --ks "$KEYSTORE" \
  --ks-key-alias "$ALIAS" \
  --ks-pass "pass:$STOREPASS" \
  --key-pass "pass:$STOREPASS" \
  --v1-signing-enabled true \
  --v2-signing-enabled true \
  --v3-signing-enabled true \
  --out "$APK" \
  "$OUT/package/aligned.apk"

echo "==> verify"
"$BT/apksigner" verify --print-certs "$APK" | sed -n '1,4p'
"$BT/aapt2" dump badging "$APK" | sed -n '1,3p'

echo
echo "APK: $APK"
ls -lh "$APK"
