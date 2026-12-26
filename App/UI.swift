import SwiftUI

@main
struct GPTLimitsApp: App {
    @StateObject private var monitor = Monitor()

    var body: some Scene {
        MenuBarExtra {
            ProfilePanel(profile: .work, monitor: monitor)
        } label: {
            StatusLabel(profile: .work, monitor: monitor)
        }
        .menuBarExtraStyle(.window)

        MenuBarExtra {
            ProfilePanel(profile: .plus, monitor: monitor)
        } label: {
            StatusLabel(profile: .plus, monitor: monitor)
        }
        .menuBarExtraStyle(.window)

        Settings {
            DisplaySettings()
        }
        .windowResizability(.contentSize)
    }
}

private extension Profile {
    var symbol: String { self == .work ? "briefcase.fill" : "person.fill" }
    var tint: Color { self == .work ? .blue : .purple }
}

private extension LimitWindow {
    var label: String {
        if minutes == 10_080 { return "Неделя" }
        if minutes % 1_440 == 0 { return "\(minutes / 1_440) дн." }
        if minutes % 60 == 0 { return "\(minutes / 60) ч" }
        return "\(minutes) мин"
    }

    var tint: Color {
        remaining <= 10 ? .red : remaining <= 20 ? .orange : .green
    }
}

private struct StatusLabel: View {
    let profile: Profile
    @ObservedObject var monitor: Monitor
    @AppStorage("compactLabels") private var compact = false
    @AppStorage("showWeek") private var showWeek = false

    var body: some View {
        let windows = monitor.data[profile]?.windows ?? []
        let limit = windows.first { $0.minutes == (showWeek ? 10_080 : 300) } ?? windows.first
        let value = limit.map { "\($0.remaining)%" } ?? "…"
        let failed = monitor.errors[profile] != nil
        HStack(spacing: 4) {
            Image(systemName: profile.symbol)
            if !compact { Text(profile.title) }
            Text(failed ? (limit == nil ? "!" : value + "!") : value).monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(profile.title), \(failed ? "Ошибка обновления" : value)")
    }
}

private struct ProfilePanel: View {
    let profile: Profile
    @ObservedObject var monitor: Monitor
    @Environment(\.openSettings) private var openSettings
    @State private var launchError = false

    var body: some View {
        let snapshot = monitor.data[profile]
        let busy = monitor.busy.contains(profile)
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: profile.symbol)
                    .font(.title3)
                    .frame(width: 40, height: 40)
                    .glassEffect(.regular.tint(profile.tint.opacity(0.25)), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(profile.title).font(.title2.bold())
                    if let snapshot {
                        HStack(spacing: 4) {
                            Text("Обновлено")
                            Text(snapshot.updated, style: .relative)
                            Text("назад")
                        }
                        .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Button {
                    monitor.refresh(profile)
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .symbolEffect(.rotate, isActive: busy)
                }
                .disabled(busy)
                .buttonStyle(.glass)
                .help("Обновить лимиты")
            }

            if monitor.widgetErrors.contains(profile) {
                Label("Виджет без данных. Нет доступа к общему хранилищу.", systemImage: "square.grid.2x2")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }

            if let error = monitor.errors[profile] {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
                if snapshot != nil {
                    Text("Показаны последние полученные данные.").font(.caption)
                }
            }

            if let snapshot, !snapshot.windows.isEmpty {
                ScrollView {
                    VStack(spacing: 18) {
                        ForEach(snapshot.windows.indices, id: \.self) { index in
                            LimitRow(limit: snapshot.windows[index])
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: min(320, CGFloat(snapshot.windows.count) * 94 - 12))
            } else if monitor.errors[profile] == nil {
                if busy {
                    ProgressView("Загрузка лимитов…").frame(maxWidth: .infinity)
                } else {
                    Text("Нет данных о лимитах").foregroundStyle(.secondary)
                }
            }

            GlassEffectContainer(spacing: 6) {
                HStack(spacing: 8) {
                    Button {
                        let url = URL(fileURLWithPath: profile.appPath)
                        launchError = !NSWorkspace.shared.open(url)
                    } label: {
                        Label("Открыть ChatGPT", systemImage: "arrow.up.forward.app")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(profile.tint)
                    Button {
                        NSApp.activate(ignoringOtherApps: true)
                        openSettings()
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .help("Настройки")
                    Button {
                        NSApp.terminate(nil)
                    } label: {
                        Image(systemName: "power")
                    }
                    .help("Завершить GPT Limits")
                }
                .buttonStyle(.glass)
                .controlSize(.large)
            }
            if launchError {
                Text("Не удалось открыть \(profile.appPath)").font(.caption)
            }
        }
        .padding(18)
        .frame(width: 348)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }
}

private struct LimitRow: View {
    let limit: LimitWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline) {
                Text(limit.label).font(.headline)
                Spacer()
                Text("Осталось").foregroundStyle(.secondary)
                Text("\(limit.remaining)%")
                    .font(.title.bold().monospacedDigit())
                    .contentTransition(.numericText())
            }
            ProgressView(value: Double(limit.remaining), total: 100)
                .tint(limit.tint)
            if let reset = limit.reset {
                Text("Сброс \(reset.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .animation(.default, value: limit.remaining)
    }
}

private struct DisplaySettings: View {
    @AppStorage("compactLabels") private var compact = false
    @AppStorage("showWeek") private var showWeek = false

    var body: some View {
        Form {
            Section("Строка меню") {
                Toggle("Скрыть названия профилей", isOn: $compact)
                Picker("Показывать остаток", selection: $showWeek) {
                    Text("За 5 часов").tag(false)
                    Text("За неделю").tag(true)
                }
                .pickerStyle(.segmented)
                Text("Если выбранный период недоступен, отображается первый доступный лимит.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
        .frame(width: 420, height: 200)
    }
}
