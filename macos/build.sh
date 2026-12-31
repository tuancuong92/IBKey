#!/bin/sh
# Builds build/IBKey.app for Apple silicon and Intel, signed for this computer only.
. "$(dirname "$0")/common.sh"
app=build/IBKey.app
# Report a missing Rust target before touching the previous build.
rust_target_for arm64
rust_target_for x86_64
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
for slice in arm64 x86_64; do
    compile_for $slice -module-name IBKey Sources/*.swift -o build/IBKey-$slice
done
lipo -create build/IBKey-arm64 build/IBKey-x86_64 -output "$app/Contents/MacOS/IBKey"
rm build/IBKey-arm64 build/IBKey-x86_64
cp Resources/Info.plist "$app/Contents/"
swift Resources/make-icon.swift "$app/Contents/Resources/MenuIcon.pdf"
codesign --force --sign "${CODESIGN_IDENTITY:--}" "$app"
