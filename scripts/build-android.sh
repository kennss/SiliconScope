#!/usr/bin/env bash
#
#  File:      build-android.sh
#  Created:   2027-01-02
#  Updated:   2027-01-02
#  Developer: Kennt Kim / Calida Lab
#  Overview:  Tests the Android viewer (android/) and builds the APK to attach to a GitHub release.
#  Notes:     Output: dist/SiliconScope-Android-<version>.apk, the version being versionName in
#             android/app/build.gradle.kts. Run it after package.sh, which empties dist/.
#             CERT is the SHA-256 of the release certificate (public). Android installs an update only when it
#             carries the same certificate, so an APK signed with any other key must never be published. The key
#             itself is in ~/.siliconscope-keys/, outside the repository. It can't be replaced if it is lost.
#             Raise versionCode for every APK that is published, and change the download link in README.md and its
#             five translations: it names the release and the version, so it keeps working after later releases.
#
set -euo pipefail
cd "$(dirname "$0")/.."

CERT="1b4ea15b98a67f06fc1759da656c908eab64a318686693c464fba9285422d7ad"
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}"

VERSION="$(sed -n 's/^ *versionName = "\(.*\)"$/\1/p' android/app/build.gradle.kts)"
[ -n "$VERSION" ] || { echo "✗ versionName not found in android/app/build.gradle.kts" >&2; exit 1; }

echo "▸ Testing and building the Android viewer ${VERSION}…"
(cd android && ./gradlew --quiet :app:testDebugUnitTest :app:lintRelease :app:assembleRelease)

APK="android/app/build/outputs/apk/release/app-release.apk"
TOOLS="$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -1)"
SIGNER="$("$TOOLS/apksigner" verify --print-certs "$APK" | sed -n 's/^.*certificate SHA-256 digest: //p')"
if [ "$SIGNER" != "$CERT" ]; then
  echo "✗ Signed with ${SIGNER:-nothing}, not with the release key. Don't publish this APK." >&2
  exit 1
fi

mkdir -p dist
OUT="dist/SiliconScope-Android-$VERSION.apk"
cp "$APK" "$OUT"
echo "✓ $OUT ($("$TOOLS/aapt2" dump badging "$APK" | sed -n "s/^package: name='\([^']*\)' versionCode='\([^']*\)'.*/\1, versionCode \2/p"))"
