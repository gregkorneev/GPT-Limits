#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/build.sh CODE_SIGNING_ALLOWED=NO "$@"
app=.build/Build/Products/Debug/GPTLimits.app
codesign --force --sign - "$app"
codesign --verify --strict --deep "$app"
open "$app"
