# GPT Limits · agent index

| Intent / keywords | Read | Entry points |
|---|---|---|
| Discovery.scan, RPC, auth, profile, quota, timeout | [Data flow](data.md) | App/Reader.swift → Reader.fetch, Reader.parse |
| Polling, launcher approval, cancellation, stale data | [Data flow](data.md) | App/Monitor.swift → Monitor.refreshAll, App/Models.swift → Snapshot |
| LoginItemToggle, FlipPercentage, About, Credits.rtf, compactLabels, MenuBarToggle, ProfileEditor, SF Symbols, showDock, NSStatusItem, Liquid Glass, settings | [Interface](interface.md) | App/UI.swift, App/StatusItems.swift, App/DisplaySettings.swift, App/Dashboard.swift |
| AppIcon.icon, Quota Orbit, productName, automatic gradient, signing, run, test, diagnose | [Build](build.md) | project.yml, scripts/, Tests/main.swift |

Machine-readable routing lives in [index.json](index.json). Paths are relative to repository root.
