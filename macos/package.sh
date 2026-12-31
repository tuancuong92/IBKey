#!/bin/sh
# Builds build/IBKey-<version>.pkg, which installs IBKey for the current user, and its checksum.
. "$(dirname "$0")/common.sh"
./build.sh
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)
identifier=org.ibkey.pkg.IBKey
package=IBKey-$version.pkg
work=build/package
rm -rf "$work" "build/$package" "build/$package.sha256"
mkdir -p "$work/root"
cp -R build/IBKey.app "$work/root/"
pkgbuild --analyze --root "$work/root" "$work/components.plist"
# A relocatable bundle would be written over whichever copy of IBKey macOS knows about.
plutil -replace 0.BundleIsRelocatable -bool NO "$work/components.plist"
# Lets an older version replace a newer one.
plutil -replace 0.BundleIsVersionChecked -bool NO "$work/components.plist"
# The location is relative to the home folder, the only domain distribution.xml allows.
pkgbuild --root "$work/root" --component-plist "$work/components.plist" \
    --scripts Installer/scripts --identifier $identifier --version "$version" \
    --install-location "/Library/Input Methods" "$work/IBKey.pkg"
sed "s/@VERSION@/$version/" Installer/distribution.xml >"$work/distribution.xml"
productbuild --distribution "$work/distribution.xml" --package-path "$work" "build/$package"
# Run in build/ so that the checksum file names the package without a directory.
(cd build && shasum -a 256 "$package" >"$package.sha256")
echo "macos/build/$package"
