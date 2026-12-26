#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ ! ${DEVELOPMENT_TEAM:-} =~ ^[A-Z0-9]{10}$ ]]; then
    echo "Set DEVELOPMENT_TEAM to the 10-character Apple Development team ID." >&2
    exit 1
fi
app=.build/development/Build/Products/Debug/GPTLimits.app
xcodebuild -project GPTLimits.xcodeproj -scheme GPTLimits -configuration Debug \
    -derivedDataPath .build/development DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" \
    CODE_SIGN_IDENTITY="Apple Development" -allowProvisioningUpdates build
codesign --verify --strict --deep "$app"
for bundle in "$app" "$app/Contents/PlugIns/LimitsWidgets.appex"; do
    codesign -dv "$bundle" 2>&1 | grep -Fxq "TeamIdentifier=$DEVELOPMENT_TEAM"
    group=$(codesign -d --entitlements - --xml "$bundle" 2>/dev/null |
        plutil -extract com\\.apple\\.security\\.application-groups.0 raw -)
    [[ "$group" == "$DEVELOPMENT_TEAM.com.gregkorneev.GPTLimits" ]] || exit 1
done
open "$app"
