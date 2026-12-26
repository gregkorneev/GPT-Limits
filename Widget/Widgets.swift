import AppIntents
import SwiftUI
import WidgetKit

extension WidgetProfile: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Профиль" }
    static var defaultQuery: ProfileQuery { ProfileQuery() }
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(title)") }
}

struct ProfileQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [WidgetProfile] {
        Cache.profiles().filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [WidgetProfile] { Cache.profiles() }
    func defaultResult() async -> WidgetProfile? { Cache.profiles().first }
}

struct SelectProfile: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "Выбор профиля" }
    @Parameter(title: "Профиль") var profile: WidgetProfile?
}

private struct QuotaEntry: TimelineEntry {
    let date: Date
    let profile: WidgetProfile?
    let snapshot: Snapshot?
}

private struct QuotaProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> QuotaEntry {
        let now = Date()
        let example = WidgetProfile(id: "preview", title: "ChatGPT", isPrimary: true)
        return QuotaEntry(date: now, profile: example, snapshot: Snapshot(windows: [
            LimitWindow(minutes: 300, remaining: 82, reset: now.addingTimeInterval(7200)),
            LimitWindow(minutes: 10080, remaining: 61, reset: now.addingTimeInterval(172800))
        ], updated: now))
    }

    func snapshot(for configuration: SelectProfile, in context: Context) async -> QuotaEntry {
        context.isPreview ? placeholder(in: context) : current(configuration)
    }

    private func current(_ configuration: SelectProfile) -> QuotaEntry {
        let profiles = Cache.profiles()
        let selected: WidgetProfile?
        if let id = configuration.profile?.id {
            selected = profiles.first { $0.id == id }
        } else {
            selected = profiles.first
        }
        return QuotaEntry(date: Date(), profile: selected, snapshot: selected.flatMap { Cache.read($0) })
    }

    func timeline(for configuration: SelectProfile, in context: Context) async -> Timeline<QuotaEntry> {
        let entry = current(configuration)
        let refresh = entry.date.addingTimeInterval(900)
        let resets = entry.snapshot?.windows.compactMap(\.reset).filter { $0 > entry.date } ?? []
        let changes = Set(resets).sorted().map {
            QuotaEntry(date: $0, profile: entry.profile, snapshot: entry.snapshot)
        }
        return Timeline(entries: [entry] + changes, policy: .after(min(refresh, changes.first?.date ?? refresh)))
    }
}

private struct QuotaView: View {
    let entry: QuotaEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode

    private var accent: Color {
        mode == .fullColor ? (entry.profile?.isPrimary == true ? .blue : .purple) : .primary
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Label(entry.profile?.title ?? "GPT Limits", systemImage: entry.profile?.isPrimary == true ? "briefcase.fill" : "person.fill")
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

@main
struct LimitsWidgets: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "GPTLimits.profile", intent: SelectProfile.self, provider: QuotaProvider()) {
            QuotaView(entry: $0)
        }
        .configurationDisplayName("GPT Limits")
        .description("Выберите профиль в настройках виджета, чтобы видеть остаток лимитов и время сброса.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
