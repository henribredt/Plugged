#!/bin/sh
# Local build using Command Line Tools. No developer account or network calls.
set -eu
cd "$(dirname "$0")"
if ! xcode-select -p >/dev/null 2>&1; then
    echo "Install Apple’s Command Line Tools with xcode-select --install, then run this again."
    exit 1
fi
mkdir -p build
work=$(mktemp -d "$PWD/build/compile.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
app="$work/Plugged.app"
contents="$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
python3 generate.py helper.sh "$work/Payload.swift"
python3 - "$contents/Info.plist" <<'PY'
import plistlib, re, sys
from pathlib import Path
project = Path("Plugged.xcodeproj/project.pbxproj").read_text()
def setting(key):
    return re.search(r'\b' + key + r' = ([^;]+);', project).group(1)
info = dict(CFBundleName="Plugged", CFBundleExecutable="Plugged",
            CFBundleIdentifier=setting("PRODUCT_BUNDLE_IDENTIFIER"),
            CFBundleShortVersionString=setting("MARKETING_VERSION"),
            CFBundleVersion=setting("CURRENT_PROJECT_VERSION"),
            CFBundleIconFile="Frost.icns", CFBundlePackageType="APPL",
            LSUIElement=True, LSMinimumSystemVersion=setting("MACOSX_DEPLOYMENT_TARGET"))
Path(sys.argv[1]).write_bytes(plistlib.dumps(info))
PY
cp Awake.png Inactive.png docs/Frost.icns "$contents/Resources/"
target=$(plutil -extract LSMinimumSystemVersion raw "$contents/Info.plist")
echo "Building Plugged for $(uname -m)…"
xcrun swiftc -swift-version 5 -O -target "$(uname -m)-apple-macosx$target" \
    -module-cache-path "$PWD/build/Modules" main.swift MenuState.swift "$work/Payload.swift" \
    -o "$contents/MacOS/Plugged"
codesign --force --sign - --timestamp=none --options runtime "$app"
codesign --verify --strict "$app"
if [ -e build/Plugged.app ]; then
    mv build/Plugged.app "$work/previous.app"
fi
if ! mv "$app" build/Plugged.app; then
    if [ -e "$work/previous.app" ]; then mv "$work/previous.app" build/Plugged.app; fi
    exit 1
fi
echo "Ready. Drag build/Plugged.app into Applications."
if [ "$#" = 0 ]; then open -R "$PWD/build/Plugged.app"; fi
