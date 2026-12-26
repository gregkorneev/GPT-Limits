#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/build.sh CODE_SIGNING_ALLOWED=NO "$@"
app=.build/Build/Products/Debug/GPTLimits.app
codesign --force --sign - --entitlements Widget.entitlements "$app/Contents/PlugIns/LimitsWidgets.appex"
codesign --force --sign - --entitlements App.entitlements "$app"
codesign --verify --strict --deep "$app"
open "$app"
