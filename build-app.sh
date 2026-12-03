#!/bin/zsh
# Builds LabelMaker.app (release) next to this script.
set -euo pipefail
cd "${0:A:h}"

swift build -c release
BIN="$(swift build -c release --show-bin-path)/LabelMaker"

APP="LabelMaker.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/LabelMaker"
cp Sources/LabelMaker/Resources/*.pdf "$APP/Contents/Resources/"

# App icon: render Icon/icon-1024.png if missing, then build AppIcon.icns from it.
[[ -f Icon/icon-1024.png ]] || swift Icon/make-icon.swift Icon/icon-1024.png
ICONSET="$(mktemp -d)/AppIcon.iconset"
mkdir -p "$ICONSET"
for s in 16 32 128 256 512; do
    sips -z $s $s Icon/icon-1024.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
    sips -z $((s*2)) $((s*2)) Icon/icon-1024.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>Label Maker</string>
    <key>CFBundleDisplayName</key><string>Label Maker</string>
    <key>CFBundleIdentifier</key><string>local.labelmaker</string>
    <key>CFBundleExecutable</key><string>LabelMaker</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSPrincipalClass</key><string>NSApplication</string>
    <key>CFBundleDocumentTypes</key>
    <array>
        <dict>
            <key>CFBundleTypeName</key><string>Image</string>
            <key>CFBundleTypeRole</key><string>Viewer</string>
            <key>LSHandlerRank</key><string>Alternate</string>
            <key>LSItemContentTypes</key>
            <array><string>public.png</string><string>public.jpeg</string><string>public.image</string></array>
        </dict>
    </array>
</dict>
</plist>
PLIST

codesign --force --sign - "$APP" >/dev/null
echo "Built $(pwd)/$APP"

# Install to /Applications (quit the running copy first, if any).
DEST="/Applications/Label Maker.app"
if pgrep -x LabelMaker >/dev/null; then
    osascript -e 'quit app "Label Maker"' 2>/dev/null || true
    for _ in {1..20}; do pgrep -x LabelMaker >/dev/null || break; sleep 0.25; done
    pkill -x LabelMaker 2>/dev/null || true
fi
rm -rf "$DEST"
cp -R "$APP" "$DEST"
touch "$DEST"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$DEST"
echo "Installed $DEST"
