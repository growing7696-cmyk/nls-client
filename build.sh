#!/bin/bash
# Builds dist/NLS Client.app and its zip for Apple silicon and Intel. Needs only the Xcode command line tools.
set -euo pipefail
cd "$(dirname "$0")"

bin="$(mktemp -d)/NLSClient"
slices=()
for arch in arm64 x86_64; do
    options=(-c release --triple "$arch-apple-macosx13.0" --scratch-path ".build/$arch")
    swift build "${options[@]}"
    slices+=("$(swift build "${options[@]}" --show-bin-path)/NLSClient")
done
lipo -create "${slices[@]}" -output "$bin"
strip -S -x "$bin" # debug symbols hold the builder's home folder path
codesign --force --sign - "$bin"
"$bin" --self-test

app="dist/NLS Client.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin" "$app/Contents/MacOS/"
cp Info.plist "$app/Contents/"
cp -R Mods "$app/Contents/Resources/Mods"

iconset="$(mktemp -d)/NLSClient.iconset"
mkdir "$iconset"
for size in 16 32 128 256 512; do
    sips -z $size $size icon.png --out "$iconset/icon_${size}x${size}.png" >/dev/null
    sips -z $((size * 2)) $((size * 2)) icon.png --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$iconset" -o "$app/Contents/Resources/NLSClient.icns"

cp LICENSE licenses/* "$app/Contents/Resources/"

codesign --force --sign - "$app"
ditto -c -k --keepParent "$app" "dist/NLS-Client.zip"
echo "$PWD/$app"
