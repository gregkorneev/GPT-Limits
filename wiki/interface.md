# Interface

[Agent index](index.md)

GPTLimitsApp owns one Monitor and two MenuBarExtra window scenes. StatusLabel prefers 300 or 10080 minutes according to showWeek and falls back to the first available window. compactLabels controls names. A trailing ! means refresh failed. The panel reports widget cache errors separately. ProfilePanel uses SwiftUI glassEffect, GlassEffectContainer and glass buttons. System accessibility settings govern transparency.

Widget kinds GPTLimits.work and GPTLimits.plus each support small and medium sizes. WidgetKit controls tinted and clear rendering. QuotaProvider reads only the shared snapshot and schedules entries for resets. The requested reload interval is 15 minutes or earlier at reset. System scheduling can delay it. QuotaView hides expired values and shows the last refresh time. Gallery previews use synthetic values.

Manual checks: compare both panels against their accounts, switch the preferred period, test light and dark modes, place both widget sizes and verify timestamps after a manual refresh.

The dashboard is a single SwiftUI Window (id dashboard). Launch presents it. Both profile panels can reopen it. Closing it leaves the two status items and shared Monitor alive. AppDelegate applies the persisted showDock policy at launch and DisplaySettings updates it immediately. LSUIElement keeps the default accessory launch free of a Dock icon.
