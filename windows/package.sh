#!/bin/bash
# Build the Windows desktop UI and setup on macOS, with a prebuilt x64 camera bridge.
set -euo pipefail
windows=$(cd "$(dirname "$0")" && pwd)
repo=$(dirname "$windows")
sdk=${SONY_WIN_SDK:?Set SONY_WIN_SDK to the extracted official Windows SDK directory}
bridge=${WINDOWS_CAMERA_EXE:?Set WINDOWS_CAMERA_EXE to the x64 camera helper}
toolchain=${LLVM_MINGW:?Set LLVM_MINGW to the toolchain distribution directory}
terms=${SONY_LICENSE_HTML:?Set SONY_LICENSE_HTML to the accepted Sony SDK agreement}
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage"/{camera/CrAdapter,art,Notices,Driver} "$repo/dist"
unzip -q "$sdk/SimpleCli.zip" -d "$stage/sdk"
runtime="$stage/sdk/external/crsdk"
cp "$bridge" "$stage/camera/tc-camera.exe"
cp "$runtime"/*.dll "$stage/camera/"
cp "$runtime/CrAdapter"/*.dll "$stage/camera/CrAdapter/"
cp "$toolchain/LICENSE.TXT" "$stage/Notices/LLVM-MinGW.txt"
cp "$toolchain"/x86_64-w64-mingw32/share/mingw32/COPYING* "$stage/Notices/"
cp "$terms" "$stage/Notices/Sony.html"
cp "$stage/sdk/README.md" "$stage/Notices/Sony-Third-Party.txt"
cp "$sdk/SourceCodeOfOpenSourceSoftware/libusb.zip" "$stage/Notices/"
unzip -q "$sdk/Driver.zip" -d "$stage/Driver"
cp "$repo/Resources/Tutorial/"*.png "$repo/Resources/Tutorial/FX30.jpg" "$stage/art/"
pdftoppm -scale-to 900 -png -singlefile "$repo/Resources/Tutorial/usb.pdf" "$stage/art/usb"
sips -s format ico -Z 256 "$repo/Resources/TimecodeSync.png" --out "$stage/app.ico" >/dev/null
mcs -sdk:4.7.2 -target:winexe -platform:x64 -optimize+ -r:System.Web.Extensions -r:System.Windows.Forms -r:System.Drawing "-win32icon:$stage/app.ico" "-out:$stage/TimecodeSync.exe" "$windows/TimecodeSync.cs"
out="$repo/dist/Timecode-Sync-0.5.2-Windows-x64-Setup.exe"
makensis -V2 "-DSTAGE=$stage" "-DOUTPUT=$out" "$windows/setup.nsi"
(cd "$repo/dist" && shasum -a 256 "$(basename "$out")" > "$(basename "$out").sha256")
