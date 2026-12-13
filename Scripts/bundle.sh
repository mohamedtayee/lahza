#!/bin/bash
# Builds Lahza and wraps the executable in a signed .app bundle at build/Lahza.app.
#
# Usage: Scripts/bundle.sh [debug|release]
#
# UNIVERSAL=1 builds for both Apple silicon and Intel instead of only this Mac's
# architecture.
#
# CODESIGN_IDENTITY picks the signing identity. Without it, the script uses the
# "Lahza Dev" certificate (see Scripts/create-dev-certificate.sh), then the first valid
# identity in your keychain, then ad hoc signing ("-"). macOS ties the Accessibility
# and Screen Recording grants to the signature, so with ad hoc signing you have to
# grant them again after every rebuild.
set -euo pipefail

configuration="${1:-debug}"
root="$(cd "$(dirname "$0")/.." && pwd)"
app="$root/build/Lahza.app"

cd "$root"
build=(swift build -c "$configuration")
if [[ "${UNIVERSAL:-}" == 1 ]]; then
    build+=(--arch arm64 --arch x86_64)
fi
"${build[@]}"
binary="$("${build[@]}" --show-bin-path)/Lahza"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$binary" "$app/Contents/MacOS/Lahza"
cp "$root/Support/Info.plist" "$app/Contents/Info.plist"

identity="${CODESIGN_IDENTITY:-}"
if [[ -z "$identity" ]] && security find-identity -p codesigning | grep -q '"Lahza Dev"'; then
    identity="Lahza Dev"
fi
if [[ -z "$identity" ]]; then
    identity="$(security find-identity -v -p codesigning | awk 'NR==1 && /^ *1\)/ {print $2}')"
fi
codesign --force --sign "${identity:--}" "$app"

echo "Built $app (signed with ${identity:-an ad hoc signature})"
