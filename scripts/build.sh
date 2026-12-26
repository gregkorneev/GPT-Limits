#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
xcodebuild -project GPTLimits.xcodeproj -scheme GPTLimits -configuration Debug -derivedDataPath .build "$@" build
