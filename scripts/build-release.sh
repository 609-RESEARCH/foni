#!/bin/bash
# Builds a release foni.app and packages it as dist/foni.dmg (drag-to-Applications
# disk image), plus a SHA-256 checksum and the Homebrew cask for that version
# (dist/foni.rb).
#
# Usage: scripts/build-release.sh
#
# Signing: ad-hoc and not notarized unless SIGN_IDENTITY names a Developer ID
# certificate, so macOS asks people to approve the app on first launch
# (System Settings → Privacy & Security → Open Anyway).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="$ROOT/dist"
BUILD="${FONI_RELEASE_DIR:-$HOME/Library/Caches/foni-release}"

rm -rf "$BUILD" "$DIST"
mkdir -p "$BUILD" "$DIST"

echo "› Building release (Apple Silicon)…"
FONI_BUILD_DIR="$BUILD" FONI_SIGNING=release "$ROOT/scripts/build.sh" > "$BUILD/build.log" 2>&1 || {
    grep -E "error:|failed" "$BUILD/build.log" >&2 || true
    echo "Build failed; full log: $BUILD/build.log" >&2
    exit 1
}

APP="$BUILD/foni.app"
codesign --verify --deep --strict "$APP"
echo "› Signed: $(codesign -dv "$APP" 2>&1 | grep -E '^(Signature|Authority)=' | head -1)"
echo "› Architectures: $(lipo -archs "$APP/Contents/MacOS/foni")"

VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$APP/Contents/Info.plist")
echo "› Packaging foni $VERSION…"

STAGING="$BUILD/dmg"
rm -rf "$STAGING"
mkdir -p "$STAGING"
ditto "$APP" "$STAGING/foni.app"
ln -s /Applications "$STAGING/Applications"

# A stable file name keeps the README's "latest release" download link valid.
hdiutil create \
    -volname "foni" \
    -srcfolder "$STAGING" \
    -fs HFS+ \
    -format UDZO \
    -ov \
    "$DIST/foni.dmg" >/dev/null

(cd "$DIST" && shasum -a 256 "foni.dmg" > "foni.dmg.sha256")

"$ROOT/scripts/generate-cask.sh" "$VERSION" "$DIST/foni.dmg" > "$DIST/foni.rb"

echo "› Done: dist/foni.dmg ($VERSION)"
cat "$DIST/foni.dmg.sha256"
