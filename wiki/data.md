# Data flow

[Agent index](index.md)

Discovery.scan resolves ChatGPT/Codex through Launch Services and checks the bundled CLI signature. Reader repeats the check before execution. Discovery.collect normalizes directories, resolves symlinks and deduplicates by path. Sources in priority order are CODEX_HOME (fallback ~/.codex), CodexProfileLauncher profile.json in system/user Applications, then extraHomes from UserDefaults. Only the CLI handles authentication. Preserve the environment allowlist. A directory is not evidence of an active login.

Monitor.rescan runs at startup and on demand. Profile.id is a SHA-256 digest of the normalized path, independent of display title. Cache publishes widget-safe metadata in profiles.json. App paths stay in the host. Existing snapshots for removed profiles may remain on disk but are excluded from widget selection.

The JSONL sequence is initialize, initialized, account/rateLimits/read. Only id 2 is consumed. Reader.parse accepts primary and secondary in result.rateLimits, sorts by windowDurationMins and converts usedPercent to remaining. resetsAt is Unix seconds. Do not infer missing windows. The installed CLI protocol can change. Recheck its schema after ChatGPT upgrades.

Monitor polls every 180 seconds and prevents concurrent requests for the same profile. Reader times out after 20 seconds. Failed reads retain previous data. Cache writes atomic Codable snapshots to <profile-id>.json inside the signed App Group. Cache.group reads the entitlement in each process. Development builds use <TeamID>.com.gregkorneev.GPTLimits and local ad hoc builds use group.com.gregkorneev.GPTLimits. WidgetKit receives a reload request after successful writes. Never put raw responses in this cache.

Profile.saveAppearance stores optional title and symbol overrides under appearance.<Profile.id> in local UserDefaults. Profile.presentation(in:) applies them without changing Profile equality. WidgetProfile.customSymbol is optional for legacy caches.
