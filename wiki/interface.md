# Interface

[Agent index](index.md)

GPTLimitsApp owns one Monitor. AppDelegate retains StatusItems, which creates an NSStatusItem per profile and one dashboard shortcut when empty. StatusItems.update prefers 300 or 10080 minutes according to showWeek and falls back to the first available window. compactLabels controls names. A trailing ! means refresh failed. The panel reports widget cache errors separately. ProfilePanel uses SwiftUI glassEffect, GlassEffectContainer and glass buttons. System accessibility settings govern transparency.

Widget kind GPTLimits.profile uses SelectProfile and ProfileQuery for each instance. Re-add legacy widgets. Supported sizes include small and medium sizes. WidgetKit controls tinted and clear rendering. QuotaProvider reads only the shared snapshot and schedules entries for resets. The requested reload interval is 15 minutes or earlier at reset. System scheduling can delay it. QuotaView hides expired values and shows the last refresh time. Gallery previews use synthetic values.

Manual checks: compare both panels against their accounts, switch the preferred period, test light and dark modes, place both widget sizes and verify timestamps after a manual refresh.

The dashboard is a single SwiftUI Window (id dashboard). Launch presents it. All profile panels can reopen it. Closing it leaves status items and shared Monitor alive. AppDelegate.dashboardOpen keeps the Dock icon visible while the dashboard is open, including when minimized. AppDelegate.updateDock uses showDock after closing the window. DisplaySettings controls this background preference.

Click a Dashboard card heading to open ProfileEditor. Choose a preset or type an SF Symbols name validated by NSImage on this Mac. A blank title restores the discovered name. «По умолчанию» resets both fields when saved. Monitor.customize updates the dashboard, status item, panel and widget metadata without fetching limits.
