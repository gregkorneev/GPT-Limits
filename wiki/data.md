# Data flow

[Agent index](index.md)

Profile.work maps to ~/.codex and Profile.plus to ~/.codex-personal. These are fixed local conventions. Reader starts the CLI inside ChatGPT.app for both profiles with a distinct CODEX_HOME. The CLI handles authentication. Preserve the environment allowlist.

The JSONL sequence is initialize, initialized, account/rateLimits/read. Only id 2 is consumed. Reader.parse accepts primary and secondary in result.rateLimits, sorts by windowDurationMins and converts usedPercent to remaining. resetsAt is Unix seconds. Do not infer missing windows. The installed CLI protocol can change. Recheck its schema after ChatGPT upgrades.

Monitor polls every 180 seconds and prevents concurrent requests for the same profile. Reader times out after 20 seconds. Failed reads retain previous data. Cache writes atomic Codable snapshots to work.json and plus.json inside group.com.gregkorneev.GPTLimits. WidgetKit receives a reload request after successful writes. Never put raw responses in this cache.
