#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
headers=${SONY_HEADERS:-../work/sony-sdk/simpleCli/app/CRSDK}
runtime=${SONY_RUNTIME:-../work/tc-runtime}
notices=${SONY_NOTICES:-../work/sony-sdk/NOTICE.md}
version=${VERSION:-0.5.6}
repository=$(scripts/github-repository.sh)
sparkle=$(scripts/sparkle.sh)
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
cp -L "$runtime/libCr_Core.dylib" "$fw/"
cp -L "$runtime/CrAdapter/libCr_PTP_USB.dylib" "$runtime/CrAdapter/libusb-1.0.0.dylib" "$fw/CrAdapter/"
ditto "$sparkle/Sparkle.framework" "$fw/Sparkle.framework"
cp "$sparkle/LICENSE" "$res/Sparkle-LICENSE.txt"
cp Resources/AppIcon.icns "$res/"
xcrun actool --compile "$res" --platform macosx --target-device mac \
    --minimum-deployment-target "$MACOSX_DEPLOYMENT_TARGET" Resources/Brand.xcassets
cp -R Resources/Tutorial "$res/"
cp "$notices" "$res/Third-party notices.txt"
xcrun clang++ -std=c++17 -O2 -arch arm64 -arch x86_64 -I"$headers" Sources/Camera.cpp -L"$fw" -lCr_Core -framework CoreFoundation -framework IOKit -Wl,-rpath,@executable_path/../Frameworks -o "$bin/tc-camera"
for arch in arm64 x86_64; do
    xcrun swiftc -O -F "$fw" -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks -parse-as-library -target "$arch-apple-macos13.0" Sources/Assistant.swift Sources/Home.swift Sources/VisualGuide.swift Sources/InterfaceStyle.swift Sources/Roadmap.swift -o "$stage/ui-$arch"
done
lipo -create "$stage/ui-arm64" "$stage/ui-x86_64" -output "$bin/TCSync"
plist="$app/Contents/Info.plist"
plutil -create xml1 "$plist"
put() { plutil -insert "$1" -string "$2" "$plist"; }
put CFBundleName 'TC Sync'
put CFBundleDisplayName 'TC Sync'
put CFBundleIconFile AppIcon.icns
put CFBundleExecutable TCSync
put CFBundleIdentifier fr.tcsync.mac
put CFBundlePackageType APPL
put CFBundleShortVersionString "$version"
put CFBundleVersion "$version"
put LSMinimumSystemVersion "$MACOSX_DEPLOYMENT_TARGET"
put LSApplicationCategoryType public.app-category.utilities
plutil -insert MDItemKeywords -json '["Timecode Sync","Timecode"]' "$plist"
put CFBundleDevelopmentRegion fr
put NSCameraUsageDescription 'Timecode Sync accède à votre FX30 pour régler son timecode.'
put SUPublicEDKey "$(cat Resources/update-public-key.txt)"
plutil -insert SUEnableAutomaticChecks -bool true "$plist"
plutil -insert SUScheduledCheckInterval -integer 86400 "$plist"
plutil -insert SUAutomaticallyUpdate -bool false "$plist"
plutil -insert SUVerifyUpdateBeforeExtraction -bool true "$plist"
if [[ -n "$repository" ]]; then
    put SUFeedURL "https://github.com/$repository/releases/latest/download/appcast.xml"
fi
identity=${SIGN_IDENTITY:--}
sign() {
    if [[ "$identity" == "-" ]]; then
        codesign --force --sign - "$1"
    else
        codesign --force --options runtime --timestamp --sign "$identity" "$1"
    fi
}
for lib in "$fw"/CrAdapter/*.dylib "$fw"/*.dylib; do sign "$lib"; done
if [[ "$identity" != "-" ]]; then
    components="$fw/Sparkle.framework/Versions/B"
    for component in "$components"/XPCServices/*.xpc "$components/Autoupdate" "$components/Updater.app" "$fw/Sparkle.framework"; do
        codesign --force --options runtime --timestamp --preserve-metadata=entitlements --sign "$identity" "$component"
    done
fi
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
if [[ -d "dist/TC Sync.app" ]]; then mv "dist/TC Sync.app" "$stage/previous.app"; fi
mv "$app" "dist/TC Sync.app"
mv "$stage/$zipname" "dist/$zipname"
(cd dist && shasum -a 256 "$zipname" > "$zipname.sha256")
