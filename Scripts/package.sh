#!/bin/bash
# Builds a universal release of Lahza and packs it into a disk image for distribution:
# build/Lahza-<version>.dmg, holding Lahza.app and a shortcut to the Applications folder.
#
# Signing follows Scripts/bundle.sh. A build that isn't signed with an Apple Developer ID
# and notarized is stopped by Gatekeeper on other Macs until the user allows it; the
# README explains how.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
version="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$root/Support/Info.plist")"
dmg="$root/build/Lahza-$version.dmg"

UNIVERSAL=1 "$root/Scripts/bundle.sh" release

staging="$(mktemp -d)"
trap 'rm -rf "$staging"' EXIT
cp -R "$root/build/Lahza.app" "$staging/"
ln -s /Applications "$staging/Applications"

rm -f "$dmg"
hdiutil create -quiet -volname "Lahza" -srcfolder "$staging" -format UDZO "$dmg"

echo "Packaged $dmg"
