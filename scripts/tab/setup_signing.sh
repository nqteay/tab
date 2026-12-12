#!/bin/bash
# Once per Mac: makes the local signing certificate "Local Self-Signed" that scripts/tab/install.sh builds with, and
# trusts it for code signing (macOS asks for your password). A stable certificate means macOS keeps Tab's
# Accessibility and Screen Recording permissions from one build to the next, instead of asking again every time.
# The certificate stays in your keychain; the temporary files it's made from, including its private key, are deleted.
#
# Usage, from anywhere: scripts/tab/setup_signing.sh
set -euo pipefail
cd "$(dirname "$0")/../.."

if security find-identity -v -p codesigning | grep -q '"Local Self-Signed"'; then
  echo "✓ The signing certificate is already set up. Next: scripts/tab/install.sh"
  exit 0
fi
trap 'rm -f codesign.conf codesign.crt codesign.key codesign.p12' EXIT
scripts/codesign/setup_local.sh
echo "✓ Signing is set up. Next: scripts/tab/install.sh"
