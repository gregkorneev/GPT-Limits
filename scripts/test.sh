#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
swiftc -swift-version 6 App/Monitor.swift App/Models.swift App/Profile.swift App/Discovery.swift App/Reader.swift Tests/main.swift -o .build/reader-tests
.build/reader-tests
python3 - <<'PY'
import json
from pathlib import Path
for topic in json.loads(Path("wiki/index.json").read_text())["topics"]:
    for path in [topic["page"], *topic["paths"]]:
        assert Path(path).is_file(), path
print("Wiki index passed")
PY
