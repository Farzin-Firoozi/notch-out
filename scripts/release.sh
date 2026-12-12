#!/usr/bin/env bash
# Builds dist/NotchOut-<version>.zip and its .sha256, and updates the Homebrew cask in packaging/.
# Ad-hoc signed, not notarized. Publishes nothing.
set -euo pipefail
die() { echo "error: $*" >&2; exit 1; }

cd "$(dirname "${BASH_SOURCE[0]}")/.."
VERSION="$(sed -nE 's/^ *CFBundleShortVersionString: *"([0-9]+\.[0-9]+\.[0-9]+)".*/\1/p' project.yml)"
[[ -n "$VERSION" ]] || die "no x.y.z version in project.yml"

# A published zip must match its tag, and rebuilding one would change its checksum.
[[ -z "$(git tag --list "v$VERSION")" ]] || die "v$VERSION is already tagged, raise the version in project.yml first"
[[ -z "$(git status --porcelain -- . ':!packaging/homebrew/notch-out.rb')" ]] || die "commit your changes first"

make test
rm -rf build/Build/Products/Release
xcodebuild -project NotchOut.xcodeproj -scheme NotchOut -configuration Release -derivedDataPath build \
  -destination 'generic/platform=macOS' ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO build

APP=build/Build/Products/Release/NotchOut.app
codesign --force --sign - --options runtime --timestamp=none "$APP"

ZIP="NotchOut-$VERSION.zip"
mkdir -p dist
rm -f "dist/$ZIP" "dist/$ZIP.sha256"
CHECK="$(mktemp -d)"
trap 'rm -rf "$CHECK"' EXIT
ditto -c -k --keepParent --norsrc --noextattr --noqtn "$APP" "$CHECK/$ZIP"

# Check what users will get, not what was built.
ditto -x -k "$CHECK/$ZIP" "$CHECK"
OUT="$CHECK/NotchOut.app"
codesign --verify --deep --strict "$OUT" || die "signature is broken"
# Captured first: with pipefail, `grep -q` can make a codesign pipe fail by closing it early.
SIGNATURE="$(codesign -dv "$OUT" 2>&1)"
ENTITLEMENTS="$(codesign -d --entitlements - "$OUT" 2>&1)"
[[ "$SIGNATURE" =~ flags=[^[:space:]]*runtime ]] || die "hardened runtime is off"
[[ "$ENTITLEMENTS" != *get-task-allow* ]] || die "debug entitlement left in"
ARCHS="$(lipo -archs "$OUT/Contents/MacOS/NotchOut")"
[[ "$ARCHS" == *arm64* && "$ARCHS" == *x86_64* ]] || die "not a universal app"
[[ "$(plutil -extract CFBundleShortVersionString raw "$OUT/Contents/Info.plist")" == "$VERSION" ]] || die "wrong version"
for file in AppIcon.icns tip.m4a nudge.m4a success.m4a NotchOutCore_NotchOutCore.bundle; do
  [[ -e "$OUT/Contents/Resources/$file" ]] || die "missing $file"
done
# The app would fall back to English or the system font without a word.
for file in Vazirmatn.ttf $(cd Packages/NotchOutCore/Sources/NotchOutCore/Resources/Languages && ls -- *.json); do
  [[ -e "$OUT/Contents/Resources/NotchOutCore_NotchOutCore.bundle/Contents/Resources/$file" ]] || die "missing $file"
done
[[ -z "$(find "$OUT" -name '.*')" ]] || die "hidden files left in the app"

mv "$CHECK/$ZIP" dist/
(cd dist && shasum -a 256 "$ZIP" > "$ZIP.sha256")
SHA="$(cut -d' ' -f1 "dist/$ZIP.sha256")"
sed -i '' -E "s/^  version \".*\"/  version \"$VERSION\"/; s/^  sha256 \".*\"/  sha256 \"$SHA\"/" packaging/homebrew/notch-out.rb
echo "Built dist/$ZIP from $(git rev-parse --short HEAD)"
echo "sha256 $SHA"
