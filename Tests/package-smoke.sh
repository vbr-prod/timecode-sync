#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
headers=${SONY_HEADERS:-../work/sony-sdk/simpleCli/app/CRSDK}
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
version=${VERSION:-0.5.6}
(cd dist && shasum -c "TC-Sync-$version-macOS.zip.sha256")
ditto -x -k "dist/TC-Sync-$version-macOS.zip" "$stage"
app="$stage/TC Sync.app"
plist="$app/Contents/Info.plist"
app_name=$(basename "$app" .app)
for key in CFBundleName CFBundleDisplayName; do
    test "$(plutil -extract "$key" raw "$plist")" = "$app_name"
done
test -s "$app/Contents/Frameworks/Sparkle.framework/Sparkle"
for asset in AppIcon.icns Assets.car; do
    test -s "$app/Contents/Resources/$asset"
done
for asset in FX30.jpg setup.png display.png tcub.png tc.png duration.png usb.pdf; do
    test -s "$app/Contents/Resources/Tutorial/$asset"
done
codesign --verify --deep --strict "$app"
for binary in "$app"/Contents/MacOS/* "$app"/Contents/Frameworks/*.dylib "$app"/Contents/Frameworks/CrAdapter/*.dylib; do
    arches=$(lipo -archs "$binary")
    [[ " $arches " == *" arm64 "* && " $arches " == *" x86_64 "* ]]
done
xcrun clang++ -std=c++17 Tests/SDKSmoke.cpp -I"$headers" -L"$app/Contents/Frameworks" -lCr_Core -framework CoreFoundation -Wl,-rpath,@executable_path/../Frameworks -o "$app/Contents/MacOS/sdk-smoke"
(cd "$app" && Contents/MacOS/sdk-smoke)
