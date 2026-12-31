#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."

app=target/Ripple.app
contents="$app/Contents"
lib="$contents/Frameworks/libripple.dylib"
mkdir -p "$contents"/{MacOS,Frameworks,Resources}
cp apps/macos/Info.plist "$contents/"
cp assets/{space,logo,board,ball{0..4}}.png "$contents/Resources/"
sips -z 512 512 -s format icns assets/ball2.png --out "$contents/Resources/Ripple.icns" >/dev/null

# Relocate only the bundled copy, so the app can run outside the Cargo workspace.
cp target/release/libripple.dylib "$lib"
install_name_tool -id @rpath/libripple.dylib "$lib"
codesign --force --sign - "$lib"

xcrun --sdk macosx swiftc -parse-as-library -O -target "$(uname -m)-apple-macos13.0" \
    -I apps/macos -L "$contents/Frameworks" -lripple \
    -Xlinker -rpath -Xlinker @executable_path/../Frameworks \
    apps/macos/*.swift -o "$contents/MacOS/Ripple"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
