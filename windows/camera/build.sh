#!/bin/sh
set -eu

if [ "$#" -lt 2 ] || [ "$#" -gt 3 ]; then
    echo "Usage: build.sh SONY_SIMPLE_DIRECTORY OUTPUT_DIRECTORY [WINDOWS_CXX]" >&2
    exit 2
fi

sdk_directory=$(cd "$1" && pwd)
mkdir -p "$2"
output_directory=$(cd "$2" && pwd)
compiler=${3:-x86_64-w64-mingw32-clang++}
source_directory=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

if [ ! -f "$sdk_directory/app/CRSDK/CameraRemote_SDK.h" ]; then
    echo "SDK Sony incomplet. Indiquer le dossier simple contenant app/CRSDK." >&2
    exit 1
fi

"$compiler" -std=c++17 -O2 -Wall -Wextra -Wno-unused-parameter \
    -DUNICODE -D_UNICODE -D_WIN32_WINNT=0x0A00 \
    -isystem "$sdk_directory/app/CRSDK" \
    "$source_directory/CameraWindows.cpp" \
    -static -municode -lsetupapi -o "$output_directory/tc-camera.exe"

echo "$output_directory/tc-camera.exe"
