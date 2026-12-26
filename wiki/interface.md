# Interface

[Agent index](index.md)

GPTLimitsApp owns one Monitor. AppDelegate retains StatusItems, which creates an NSStatusItem per profile and one dashboard shortcut when empty or all profiles await approval. StatusItems.update prefers 300 or 10080 minutes according to showWeek and falls back to the first available window. The eye button in ProfilePanel and the toggle in DisplaySettings share compactLabels. Both change all menu bar labels without hiding icons or percentages. A trailing ! means refresh failed. ProfilePanel uses SwiftUI glassEffect, GlassEffectContainer and glass buttons. System accessibility settings govern transparency.

ProfilePanel and Dashboard both call Monitor.refreshAll. Both refresh buttons stay disabled until the last request finishes. Menu bar visibility does not affect refresh.

Manual checks: compare both panels against their accounts, switch the preferred period, test light and dark modes and verify timestamps after a manual refresh.

The dashboard is a single SwiftUI Window (id dashboard). Launch presents it. All profile panels can reopen it. Closing it leaves status items and shared Monitor alive. AppDelegate.dashboardOpen keeps the Dock icon visible while the dashboard is open, including when minimized. AppDelegate.updateDock uses showDock after closing the window. DisplaySettings controls this background preference.

Click a Dashboard card heading to open ProfileEditor. Choose a preset or type an SF Symbols name validated by NSImage on this Mac. A blank title restores the discovered name. «По умолчанию» resets both fields when saved. Monitor.customize updates the dashboard, status item and panel without fetching limits.

MenuBarToggle stores visibility per Profile.menuBarKey in AppStorage (default true). StatusItems.update changes NSStatusItem.isVisible without changing button indices or polling. Hide the first profile and verify that the second opens its own panel. Hide both and reopen GPT Limits from Finder to restore them.

The standard macOS About panel reads the author and GitHub profile link from App/Credits.rtf in the app bundle.

LimitRow uses FlipPercentage in both ProfilePanel and Dashboard. Changed digits rotate around the horizontal axis over 0.45 seconds. The percent sign remains fixed. Reduce Motion skips the flip and VoiceOver reads a single percentage.

LoginItemToggle in DisplaySettings uses SMAppService.mainApp to register or unregister the application at login. Read the system status on appearance, after changes and on reactivation. If approval is required, offer the Login Items pane. No preference is written to UserDefaults.

Dashboard shows both paths before requesting launcher approval. The profile menu can revoke approval. ProfilePanel asks separately before opening a third-party launcher. The main client signature is rechecked before opening. Both panels label stale data after a failed refresh. StatusItems lives in App/StatusItems.swift and DisplaySettings and LoginItemToggle live in App/DisplaySettings.swift.
