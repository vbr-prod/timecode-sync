#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
headers=${SONY_HEADERS:-../work/sony-sdk/simpleCli/app/CRSDK}
runtime=${SONY_RUNTIME:-../work/tc-runtime}
notices=${SONY_NOTICES:-../work/sony-sdk/NOTICE.md}
version=${VERSION:-0.1.0}
repository=${GITHUB_REPOSITORY:-}
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
[[ -z "$repository" || "$repository" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]]
export MACOSX_DEPLOYMENT_TARGET=13.0
mkdir -p build
stage=$(mktemp -d "$PWD/build/stage.XXXXXX")
trap 'rm -rf "$stage"' EXIT
app="$stage/TC Sync.app"
bin="$app/Contents/MacOS"
fw="$app/Contents/Frameworks"
res="$app/Contents/Resources"
mkdir -p "$bin" "$fw/CrAdapter" "$res"
for lib in libCr_Core libmonitor_protocol libmonitor_protocol_pf; do
    cp -L "$runtime/$lib.dylib" "$fw/"
done
cp -L "$runtime"/CrAdapter/*.dylib "$fw/CrAdapter/"
cp "$notices" "$res/Third-party notices.txt"
xcrun clang++ -std=c++17 -O2 -arch arm64 -arch x86_64 -I"$headers" Sources/Camera.cpp -L"$fw" -lCr_Core -framework CoreFoundation -framework IOKit -Wl,-rpath,@executable_path/../Frameworks -o "$bin/tc-camera"
cp scripts/session.sh "$res/session.sh"
xcrun clang++ -std=c++17 -O2 -arch arm64 -arch x86_64 Sources/USBReset.cpp -framework IOKit -framework CoreFoundation -o "$bin/tc-usb-reset"
for arch in arm64 x86_64; do
    xcrun swiftc -O -parse-as-library -target "$arch-apple-macos13.0" Sources/Assistant.swift -o "$stage/ui-$arch"
done
lipo -create "$stage/ui-arm64" "$stage/ui-x86_64" -output "$bin/TCSync"
plist="$app/Contents/Info.plist"
plutil -create xml1 "$plist"
put() { plutil -insert "$1" -string "$2" "$plist"; }
put CFBundleName 'TC Sync'
put CFBundleExecutable TCSync
put CFBundleIdentifier fr.tcsync.mac
put CFBundlePackageType APPL
put CFBundleShortVersionString "$version"
put CFBundleVersion "$version"
put LSMinimumSystemVersion "$MACOSX_DEPLOYMENT_TARGET"
put CFBundleDevelopmentRegion fr
put NSCameraUsageDescription 'TC Sync accède à votre FX30 pour régler son timecode.'
put NSUSBTransportUsageDescription 'TC Sync utilise la connexion USB de la FX30 pour régler son timecode.'
if [[ -n "$repository" ]]; then put TCReleasesURL "https://github.com/$repository/releases/latest"; fi
identity=${SIGN_IDENTITY:--}
sign() {
    if [[ "$identity" == "-" ]]; then
        codesign --force --sign - "$1"
    else
        codesign --force --options runtime --timestamp --sign "$identity" "$1"
    fi
}
for lib in "$fw"/CrAdapter/*.dylib "$fw"/*.dylib; do sign "$lib"; done
sign "$bin/tc-usb-reset"
sign "$bin/tc-camera"
sign "$app"
codesign --verify --deep --strict "$app"
if [[ -n "${NOTARY_PROFILE:-}" ]]; then
    ditto -c -k --keepParent "$app" "$stage/notary.zip"
    xcrun notarytool submit "$stage/notary.zip" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$app"
    xcrun stapler validate "$app"
fi
zipname="TC-Sync-$version-macOS.zip"
ditto -c -k --keepParent "$app" "$stage/$zipname"
mkdir -p dist
ditto "$app" "dist/TC Sync.app"
mv "$stage/$zipname" "dist/$zipname"
(cd dist && shasum -a 256 "$zipname" > "$zipname.sha256")
