#!/bin/sh
# Local build using Command Line Tools. No developer account or network calls.
set -eu
case "$*" in
    ""|--install|--no-reveal) ;;
    *) echo "Usage: sh Build.command [--install | --no-reveal]" >&2; exit 2 ;;
esac
cd "$(dirname "$0")"
if [ "$(id -u)" = 0 ]; then
    echo "Run this build as your regular user, without sudo." >&2
    exit 1
fi
if ! xcode-select -p >/dev/null 2>&1; then
    echo "Install Apple’s Command Line Tools with xcode-select --install, then run this again."
    exit 1
fi
sdk=$(xcrun --sdk macosx --show-sdk-version 2>/dev/null || true)
if ! [ "${sdk%%.*}" -ge 26 ] 2>/dev/null || ! xcrun --find swiftc >/dev/null 2>&1 || ! command -v python3 >/dev/null; then
    echo "Update Apple’s Command Line Tools in System Settings → Software Update. Plugged needs Swift, Python 3 and the macOS 26 SDK or newer." >&2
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
            CFBundleIconFile="Plugged.icns", CFBundlePackageType="APPL",
            LSUIElement=True, LSMinimumSystemVersion=setting("MACOSX_DEPLOYMENT_TARGET"))
Path(sys.argv[1]).write_bytes(plistlib.dumps(info))
PY
cp Awake.png Inactive.png docs/Plugged.icns "$contents/Resources/"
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
echo "Built and verified $PWD/build/Plugged.app"
case "${1:-}" in
    --no-reveal) exit 0 ;;
    --install)
        destination=/Applications/Plugged.app
        if [ -e "$destination" ] || [ -L "$destination" ]; then
            echo "Plugged is already installed. Quit the menu before replacing the app in Finder."
        elif [ -w /Applications ]; then
            # Reserve the destination before copying so existing apps are never merged.
            if mkdir "$destination"; then
                ditto build/Plugged.app "$destination"
                codesign --verify --strict "$destination"
                echo "Installed. Opening Plugged for setup…"
                open "$destination"
                exit 0
            fi
        fi
        ;;
esac
echo "Drag Plugged.app into Applications, then open it there."
open -R "$PWD/build/Plugged.app"
