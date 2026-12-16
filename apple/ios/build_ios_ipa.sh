#!/usr/bin/env bash
# ============================================================
#  ? macOS ??? XCL ???? IPA(Sideloadly / AltStore / TrollStore ?)
#  ??: Xcode 15+, XcodeGen (brew install xcodegen)
#  ??: ?? iOS ? OpenJDK 8 Zero (arm64, ? JIT) ??? App
#  ??: cd apple/ios && ./build_ios_ipa.sh
# ============================================================
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
BUILD="$HERE/build"
SCHEME="XCL"
RES="$HERE/Resources"

JRE_URL_PRIMARY="https://github.com/PojavLauncherTeam/android-openjdk-build-multiarch/releases/download/jre8-99f3f8b/jre8-zero-aarch64-ios.tar.xz"
JRE_URL_FALLBACK="https://ghfast.top/https://github.com/PojavLauncherTeam/android-openjdk-build-multiarch/releases/download/jre8-99f3f8b/jre8-zero-aarch64-ios.tar.xz"

mkdir -p "$RES"

echo "== 1/7 ??????? jar =="
if [ -f "$ROOT/android/assets/index.html" ]; then
  cp "$ROOT/android/assets/index.html" "$RES/index.html"
fi
if [ -f "$ROOT/android/assets/smoke.jar" ]; then
  cp "$ROOT/android/assets/smoke.jar" "$RES/smoke.jar"
fi

echo "== 2/7 ?? iOS JRE(????? 42 MB) =="
if [ ! -f "$RES/jre8/lib/server/libjvm.dylib" ]; then
  TARBALL="$RES/jre8.tar.xz"
  rm -rf "$RES/jre8" "$RES/_jre_tmp"
  echo "   ??: $JRE_URL_PRIMARY"
  curl -L --retry 3 --retry-delay 2 --max-time 900 -o "$TARBALL" "$JRE_URL_PRIMARY" || \
    curl -L --retry 3 --retry-delay 2 --max-time 900 -o "$TARBALL" "$JRE_URL_FALLBACK"
  echo "   ??..."
  mkdir -p "$RES/_jre_tmp"
  tar -xJf "$TARBALL" -C "$RES/_jre_tmp"
  # ????????:??? lib/server/libjvm.dylib,????? JRE ???
  ROOTDIR="$(find "$RES/_jre_tmp" -type f -path '*/lib/server/libjvm.dylib' | head -n1 | sed 's|/lib/server/libjvm.dylib$||')"
  if [ -z "$ROOTDIR" ] || [ ! -f "$ROOTDIR/lib/server/libjvm.dylib" ]; then
    echo "   JRE ??????(??? lib/server/libjvm.dylib)"; find "$RES/_jre_tmp" -maxdepth 3 -type d | head -n 20; exit 1
  fi
  mv "$ROOTDIR" "$RES/jre8"
  rm -rf "$RES/_jre_tmp" "$TARBALL"
else
  echo "   ??? jre8, ????"
fi
echo "   libjvm: $(ls -lh "$RES/jre8/lib/server/libjvm.dylib" | awk '{print $5}')"

echo "== 3/7 ?? Xcode ?? =="
command -v xcodegen >/dev/null 2>&1 || { echo "????: brew install xcodegen"; exit 1; }
cd "$HERE"
xcodegen generate

echo "== 4/7 ??(???, ? sideload) =="
xcodebuild -project XCL.xcodeproj -scheme "$SCHEME" -configuration Release \
  -sdk iphoneos -derivedDataPath "$BUILD/DerivedData" \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=NO \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  build

echo "== 5/7 ?? Payload =="
APP="$(find "$BUILD/DerivedData/Build/Products/Release-iphoneos" -maxdepth 1 -name '*.app' | head -n1)"
[ -n "$APP" ] || { echo "??? .app ??"; exit 1; }
rm -rf "$BUILD/Payload" "$BUILD/XCL.ipa"
mkdir -p "$BUILD/Payload"
cp -R "$APP" "$BUILD/Payload/"

echo "== 6/7 ?? IPA =="
cd "$BUILD"
zip -qry XCL.ipa Payload
SIZE=$(du -h XCL.ipa | cut -f1)
echo "   ??: $BUILD/XCL.ipa ($SIZE)"

echo "== 7/7 ?? =="
unzip -l XCL.ipa | grep -E 'jre8/lib/server/libjvm.dylib|smoke.jar|Info.plist' | head -n 5 || true
shasum -a 256 XCL.ipa

echo
echo "??: Sideloadly ??, ? TrollStore ?????"
