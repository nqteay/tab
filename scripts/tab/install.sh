#!/bin/bash
# Builds Tab and installs it as /Applications/Tab.app (the name is APP_DISPLAY_NAME in config/base.xcconfig).
#
# - It builds into DerivedData.noindex: Spotlight skips folders ending in ".noindex", so the build copy never shows
#   up in search next to the real app.
# - It only ever touches copies of this exact app (same bundle ID, read from the build). Tab has its own bundle ID,
#   so an official AltTab on the same Mac is never quit, replaced or deleted.
# - It signs with the local certificate "Local Self-Signed" (scripts/tab/setup_signing.sh makes it once), so macOS
#   keeps the Accessibility and Screen Recording permissions from one build to the next.
# - Afterwards it deletes the whole build folder (about 1 GB) and macOS's records of the build copy, so nothing is
#   left over. The next install builds from scratch, which takes about a minute.
#
# Usage, from anywhere: scripts/tab/install.sh
set -euo pipefail
cd "$(dirname "$0")/../.."

DERIVED="$(pwd)/DerivedData.noindex" # absolute, so LaunchServices can match it when unregistering
BUILT="$DERIVED/Build/Products/Release/AltTab.app"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/LaunchServices.framework/Versions/A/Support/lsregister"

if ! security find-identity -v -p codesigning | grep -q '"Local Self-Signed"'; then
  echo "✗ Tab needs a signing certificate first (once per Mac). Run: scripts/tab/setup_signing.sh" >&2
  exit 1
fi

echo "› Building (Release)…"
xcodebuild -project alt-tab-macos.xcodeproj -scheme Release -derivedDataPath "$DERIVED" -quiet build

NAME=$(/usr/libexec/PlistBuddy -c "Print :CFBundleName" "$BUILT/Contents/Info.plist")
BUNDLE_ID=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$BUILT/Contents/Info.plist")
DEST="/Applications/$NAME.app"

# Never replace someone else's app that happens to have the same name.
if [ -e "$DEST" ] && [ "$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$DEST/Contents/Info.plist" 2>/dev/null || true)" != "$BUNDLE_ID" ]; then
  echo "✗ $DEST already exists and is a different app. Move or rename it, then run this again." >&2
  rm -rf "$DERIVED"
  exit 1
fi

# How many copies of this app (by bundle ID) are running; with "terminate", asks them to quit first.
running() {
  osascript -l JavaScript -e "ObjC.import('AppKit');
    const apps = \$.NSRunningApplication.runningApplicationsWithBundleIdentifier('$BUNDLE_ID');
    if ('${1:-}' === 'terminate') for (let i = 0; i < apps.count; i++) apps.objectAtIndex(i).terminate;
    apps.count"
}

echo "› Quitting the running copy…"
running terminate >/dev/null
for _ in $(seq 1 50); do [ "$(running)" = "0" ] && break; sleep 0.2; done
if [ "$(running)" != "0" ]; then echo "✗ Tab didn't quit; quit it from its menu bar icon and run this again." >&2; exit 1; fi

for app in /Applications/*.app; do
  [ "$app" = "$DEST" ] && continue
  id=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$app/Contents/Info.plist" 2>/dev/null || true)
  if [ "$id" = "$BUNDLE_ID" ]; then
    echo "› Removing the older copy $app"
    "$LSREGISTER" -u "$app" || true
    rm -rf "$app"
  fi
done

echo "› Installing $DEST…"
rm -rf "$DEST"
ditto "$BUILT" "$DEST"
codesign --verify --deep --strict "$DEST"

echo "› Deleting the build files so only $DEST is left…"
# macOS registered every app the build made (the app and Sparkle's Updater.app inside it); forget them first
find "$DERIVED/Build/Products" -name "*.app" -type d -exec "$LSREGISTER" -u {} \; 2>/dev/null || true
rm -rf "$DERIVED"

"$LSREGISTER" -f "$DEST"
open "$DEST"
# Again at the very end: the build's own registration can land a moment after the build finishes, after the step
# above. Unregistering a deleted path still works, so nothing of the build copy stays in macOS's app list.
"$LSREGISTER" -u "$BUILT/Contents/Frameworks/Sparkle.framework/Versions/A/Updater.app" 2>/dev/null || true
"$LSREGISTER" -u "$BUILT" 2>/dev/null || true
echo "✓ $NAME is installed and running from $DEST"
