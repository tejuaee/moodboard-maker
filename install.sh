#!/bin/zsh
# builds Moodboard.app, adds the "Make Moodboard" Quick Action to Finder, binds ⌃⇧M
set -e
cd "${0:A:h}"

APP="$HOME/Applications/Moodboard.app"
echo "☕︎ building…"
mkdir -p build "$APP/Contents/MacOS"
swiftc -O Sources/*.swift -o build/Moodboard
cp build/Moodboard "$APP/Contents/MacOS/Moodboard"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleExecutable</key><string>Moodboard</string>
  <key>CFBundleIdentifier</key><string>local.moodboard-maker</string>
  <key>CFBundleName</key><string>Moodboard</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign --force -s - "$APP" >/dev/null 2>&1 || true

echo "🎀 installing quick action…"
mkdir -p "$HOME/Library/Services"
rm -rf "$HOME/Library/Services/Make Moodboard.workflow"
cp -R "QuickAction/Make Moodboard.workflow" "$HOME/Library/Services/"

echo "⌨︎  binding ⌃⇧M…"
defaults write pbs NSServicesStatus -dict-add \
  '"(null) - Make Moodboard - runWorkflowAsService"' \
  '{ "key_equivalent" = "^$m"; "enabled_context_menu" = 1; "enabled_services_menu" = 1; }'
/System/Library/CoreServices/pbs -flush 2>/dev/null || true
/System/Library/CoreServices/pbs -update 2>/dev/null || true

echo "\n♡ done! select some photos in Finder and press ⌃⇧M"
echo "  (or right-click → Quick Actions → Make Moodboard)"
