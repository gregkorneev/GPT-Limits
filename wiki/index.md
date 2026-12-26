# GPT Limits · agent index

| Intent / keywords | Read | Entry points |
|---|---|---|
| RPC, auth, profile, quota, timeout | [Data flow](data.md) | App/Reader.swift → Reader.fetch, Reader.parse |
| Polling, stale data, App Group | [Data flow](data.md) | App/Monitor.swift → Monitor.refresh, Shared/Models.swift → Cache |
| MenuBarExtra, Liquid Glass, settings | [Interface](interface.md) | App/UI.swift → StatusLabel, ProfilePanel, AppDelegate, Dashboard |
| WidgetKit, timeline, rendering | [Interface](interface.md) | Widget/Widgets.swift → QuotaProvider, QuotaView |
| Signing, run, test, diagnose | [Build](build.md) | project.yml, scripts/, Tests/main.swift |

Machine-readable routing lives in [index.json](index.json). Paths are relative to repository root.
