#!/bin/bash
# Build a local, signed archive. Upload and provisioning changes are deliberately separate.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${DEVELOPMENT_TEAM:?Set DEVELOPMENT_TEAM to the Apple developer team ID}"
: "${BUILD_NUMBER:?Set BUILD_NUMBER to a new App Store Connect build number}"
[[ "$BUILD_NUMBER" =~ ^[1-9][0-9]*$ ]] || exit 2
command -v xcodebuild >/dev/null
command -v xcodegen >/dev/null
python3 scripts/validate.py
swift test
xcodegen generate
archive="$PWD/DerivedData/RayoAI-$BUILD_NUMBER.xcarchive"
if [[ -e "$archive" ]]; then
    echo "Archive already exists: $archive" >&2
    exit 1
fi
xcodebuild archive -project RayoAI.xcodeproj -scheme RayoAI \
    -destination 'generic/platform=iOS' -configuration Release \
    -archivePath "$archive" DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" \
    CURRENT_PROJECT_VERSION="$BUILD_NUMBER" CODE_SIGN_STYLE=Automatic
app="$archive/Products/Applications/RayoAI.app"
extension="$app/PlugIns/RayoShare.appex"
for bundle in "$app" "$extension"; do
    codesign --verify --strict "$bundle"
    test "$(plutil -extract CFBundleVersion raw "$bundle/Info.plist")" = "$BUILD_NUMBER"
    codesign -d --entitlements - "$bundle" 2>/dev/null | \
        python3 -c 'import plistlib, sys
signed = plistlib.load(sys.stdin.buffer)
with open("Shared/RayoAI.entitlements","rb") as src:
    required = plistlib.load(src)
assert all(signed.get(k) == v for k,v in required.items())'
done
test -f "$app/PrivacyInfo.xcprivacy"
printf '%s\n' "$archive"
