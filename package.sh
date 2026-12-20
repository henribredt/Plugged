#!/bin/sh
# A local build, with no Apple account or notarization service.
set -eu
cd "$(dirname "$0")"
sh test.sh
xcodebuild -quiet -project Plugged.xcodeproj -scheme Plugged -configuration Release \
  -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath build \
  ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO DEVELOPMENT_TEAM= build
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
app="$stage/Plugged.app"
ditto build/Build/Products/Release/Plugged.app "$app"
xcrun strip -S -x "$app/Contents/MacOS/Plugged"
codesign --force --sign - --timestamp=none --options runtime "$app"
codesign --verify --strict --deep "$app"
ln -s /Applications "$stage/Applications"
cp LICENSE "$stage/License.txt"
cat > "$stage/Read Me.txt" <<'NOTE'
Plugged for macOS

This local build is not notarized. macOS may block downloaded copies.
Only install software you trust.

Drag Plugged into Applications, eject the disk image, then launch Plugged
from Applications. Approving the administrator prompt installs a background
service, enables Keep Awake on battery and AC, and enables Open at Login.

Keep Awake can drain your battery. Turn it off before packing your Mac.
Before deleting Plugged, open the lid and choose Uninstall Power Helper
from the menu bar. Deleting the app alone leaves the service installed.
NOTE
dmg="build/Plugged-$(uname -m)-local.dmg"
hdiutil create -quiet -ov -volname Plugged -srcfolder "$stage" -fs HFS+ -format UDZO "$dmg"
hdiutil verify -quiet "$dmg"
shasum -a 256 "$dmg"
