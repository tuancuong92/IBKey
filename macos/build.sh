#!/bin/sh
# Builds build/IBKey.app for Apple silicon, signed for this computer only.
. "$(dirname "$0")/common.sh"
app=build/IBKey.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
compile -module-name IBKey Sources/*.swift -o "$app/Contents/MacOS/IBKey"
cp Resources/Info.plist "$app/Contents/"
swift Resources/make-icon.swift "$app/Contents/Resources/MenuIcon.pdf"
codesign --force --sign "${CODESIGN_IDENTITY:--}" "$app"
