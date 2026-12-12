#!/bin/bash
# Runs the unit tests, then deletes everything the run leaves behind: the build folder and the preference files the
# tests write (~/Library/Preferences/com.lwouis.alt-tab-macos.tests.*). 68 failures are expected: the trial, licence
# and Pro-prompt tests, which this build turns off (see Tab.md).
#
# Usage, from anywhere: scripts/tab/test.sh [more xcodebuild options, e.g. -only-testing:unit-tests/NateayThemeTests]
set -uo pipefail
cd "$(dirname "$0")/../.."

DERIVED="$(pwd)/DerivedData.noindex" # absolute, so LaunchServices can match it when unregistering
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/LaunchServices.framework/Versions/A/Support/lsregister"
LOG="$(mktemp -t tab-tests)"

echo "› Testing (this builds the Debug app first)…"
xcodebuild test -project alt-tab-macos.xcodeproj -scheme Test -configuration Debug -derivedDataPath "$DERIVED" "$@" > "$LOG" 2>&1
status=$?
grep -E "Executed [0-9]+ tests" "$LOG" | tail -1
grep -E "error: .*(\.swift|\.m):[0-9]+:[0-9]+: error" "$LOG" | head -20
echo "Failing test cases by class (expected: LateReminderTests, LicenseManagerTests, ProPromptFlowTests, SidebarListTests):"
grep -E "^Test Case .* failed" "$LOG" | sed -E 's/.*\[unit_tests\.([A-Za-z]+) .*/\1/' | sort | uniq -c

echo "› Deleting what the run left behind…"
for plist in "$HOME"/Library/Preferences/com.lwouis.alt-tab-macos.tests.*.plist; do
  [ -e "$plist" ] || continue
  defaults delete "$(basename "$plist" .plist)" >/dev/null 2>&1 || true
  rm -f "$plist"
done
find "$DERIVED/Build/Products" -name "*.app" -type d -exec "$LSREGISTER" -u {} \; 2>/dev/null || true
rm -rf "$DERIVED" "$LOG"
exit $status
