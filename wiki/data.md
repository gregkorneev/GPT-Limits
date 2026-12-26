# Data flow

[Agent index](index.md)

Discovery.scan resolves ChatGPT/Codex through Launch Services and checks the host application and bundled CLI signatures. Reader repeats the check before execution. Discovery.collect normalizes directories, resolves symlinks and deduplicates by path. Sources in priority order are CODEX_HOME (fallback ~/.codex), CodexProfileLauncher profile.json in system/user Applications, then extraHomes from UserDefaults. Only the CLI handles authentication. Preserve the environment allowlist. A directory is not evidence of an active login.

Monitor.rescan runs at startup and on demand. Profile.id is a SHA-256 digest of the normalized path, independent of display title.

The JSONL sequence is initialize, initialized, account/rateLimits/read. Only id 2 is consumed. Reader.parse accepts primary and secondary in result.rateLimits, sorts by windowDurationMins and converts usedPercent to remaining. resetsAt is Unix seconds. Do not infer missing windows. The installed CLI protocol can change. Recheck its schema after ChatGPT upgrades.

Monitor.refreshAll starts independent requests for approved profiles after discovery, every 180 seconds and on manual refresh. It skips requests already in progress. Reader runs up to four blocking requests concurrently on an OperationQueue. Reader.readResponse allows 20 seconds after writing the request and limits each JSONL line to less than 1 MiB. Numeric fields reject booleans. Invalid reset timestamps are omitted. Failed reads retain previous data. Snapshots stay in memory until quit.

Profile.saveAppearance stores optional title and symbol overrides under appearance.<Profile.id> in local UserDefaults. Profile.presentation(in:) applies them without changing Profile equality.

Profile.Source records the winning discovery source. Only .folder entries can be removed through extraHomes. Launcher metadata must be a regular file of at most 64 KiB. Monitor.approve stores the resolved launcher path in approvedLauncher.<Profile.id>. Approval applies to the path pair, not the contents. Monitor.revokeApproval clears approval, cached data and errors and cancels the request. Monitor.applyScan also cancels removed requests. Each completion checks its request token before publishing.
