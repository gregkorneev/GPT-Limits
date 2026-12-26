import SwiftUI
import WidgetKit

private struct QuotaEntry: TimelineEntry {
    let date: Date
    let snapshot: Snapshot?
}

private struct QuotaProvider: TimelineProvider {
    let profile: Profile

    func placeholder(in context: Context) -> QuotaEntry {
        let now = Date()
        return QuotaEntry(date: now, snapshot: Snapshot(windows: [
            LimitWindow(minutes: 300, remaining: 82, reset: now.addingTimeInterval(7200)),
            LimitWindow(minutes: 10080, remaining: 61, reset: now.addingTimeInterval(172800))
        ], updated: now))
    }

    func getSnapshot(in context: Context, completion: @escaping (QuotaEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : current())
    }

    private func current() -> QuotaEntry {
        QuotaEntry(date: Date(), snapshot: Cache.read(profile))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<QuotaEntry>) -> Void) {
        let entry = current()
        let refresh = entry.date.addingTimeInterval(900)
        // Expire old percentages locally even when WidgetKit delays a reload.
        let resets = entry.snapshot?.windows.compactMap(\.reset).filter { $0 > entry.date } ?? []
        let changes = Set(resets).sorted().map { QuotaEntry(date: $0, snapshot: entry.snapshot) }
        completion(Timeline(entries: [entry] + changes, policy: .after(min(refresh, changes.first?.date ?? refresh))))
    }
}

private struct QuotaView: View {
    let profile: Profile
    let entry: QuotaEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode

    private var accent: Color {
        mode == .fullColor ? (profile == .work ? .blue : .purple) : .primary
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Label(profile.title, systemImage: profile == .work ? "briefcase.fill" : "person.fill")
                .font(.headline)
                .foregroundStyle(accent)
                .widgetAccentable()
            Spacer(minLength: 0)
            if let snapshot = entry.snapshot, !snapshot.windows.isEmpty {
                ForEach(Array(snapshot.windows.prefix(2).enumerated()), id: \.offset) { _, window in
                    row(window)
                }
                Spacer(minLength: 0)
                HStack(spacing: 4) {
                    Image(systemName: "clock.arrow.circlepath")
                    Text(snapshot.updated, style: .time)
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                .accessibilityLabel(Text("Обновлено \(snapshot.updated, style: .relative) назад"))
            } else {
                Text("Откройте GPT Limits для обновления")
                    .lineLimit(3)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .frame(maxWidth: .infinity, alignment: .leading)
        .containerBackground(for: .widget) { Rectangle().fill(.background) }
    }

    private func row(_ window: LimitWindow) -> some View {
        let expired = window.reset.map { $0 <= entry.date } ?? false
        return VStack(spacing: 2) {
            HStack(spacing: 4) {
                Text(period(window.minutes))
                if family == .systemMedium, let reset = window.reset, !expired {
                    Image(systemName: "arrow.clockwise")
                    Text(reset, style: .relative)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 2)
                Text(expired ? "—" : "\(window.remaining)%")
                    .bold()
                    .monospacedDigit()
            }
            .font(.subheadline)
            ProgressView(value: expired ? 0 : Double(window.remaining), total: 100)
                .tint(mode == .fullColor && window.remaining <= 10 ? .orange : accent)
                .widgetAccentable()
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }

    private func period(_ minutes: Int) -> String {
        if minutes == 10080 { return "Неделя" }
        if minutes <= 0 { return "Лимит" }
        if minutes % 1440 == 0 { return "\(minutes / 1440) д" }
        if minutes % 60 == 0 { return "\(minutes / 60) ч" }
        return "\(minutes) мин"
    }
}

@MainActor
private func configuration(_ profile: Profile) -> some WidgetConfiguration {
    StaticConfiguration(kind: "GPTLimits.\(profile.rawValue)", provider: QuotaProvider(profile: profile)) {
        QuotaView(profile: profile, entry: $0)
    }
    .configurationDisplayName(Text("GPT Limits · \(profile.title)"))
    .description("Остаток лимитов профиля и время до сброса в среднем виджете.")
    .supportedFamilies([.systemSmall, .systemMedium])
}

private struct WorkWidget: Widget {
    var body: some WidgetConfiguration { configuration(.work) }
}

private struct PlusWidget: Widget {
    var body: some WidgetConfiguration { configuration(.plus) }
}

@main
struct LimitsWidgets: WidgetBundle {
    var body: some Widget {
        WorkWidget()
        PlusWidget()
    }
}
