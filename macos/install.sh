#!/bin/sh
# Builds IBKey and installs it for the current user.
set -e
cd "$(dirname "$0")"
./build.sh
destination="$HOME/Library/Input Methods"
mkdir -p "$destination"
# macOS starts the new version when it is needed.
pkill -x IBKey || true
rm -rf "$destination/IBKey.app"
cp -R build/IBKey.app "$destination/"
"$destination/IBKey.app/Contents/MacOS/IBKey" --register
