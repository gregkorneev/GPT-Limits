#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/build.sh CODE_SIGNING_ALLOWED=NO "$@"
app=.build/Build/Products/Debug/GPTLimits.app
# Manual ad hoc signing does not expand Xcode build settings.
for target in App Widget; do
    sed 's/$(DEVELOPMENT_TEAM)/group/g' "$target.entitlements" > ".build/$target.entitlements"
done
codesign --force --sign - --entitlements .build/Widget.entitlements "$app/Contents/PlugIns/LimitsWidgets.appex"
codesign --force --sign - --entitlements .build/App.entitlements "$app"
codesign --verify --strict --deep "$app"
open "$app"
