import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let status = StatusItems()

    var dashboardOpen = false {
        didSet { updateDock() }
    }

    func updateDock() {
        let visible = dashboardOpen || UserDefaults.standard.bool(forKey: "showDock")
        let policy: NSApplication.ActivationPolicy = visible ? .regular : .accessory
        guard NSApp.activationPolicy() != policy else { return }
        NSApp.setActivationPolicy(policy)
        if dashboardOpen { NSApp.activate(ignoringOtherApps: true) }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

@main
struct GPTLimitsApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var monitor = Monitor()

    var body: some Scene {
        Window("GPT Limits", id: "dashboard") {
            MainContent(monitor: monitor, status: delegate.status)
                .onAppear { delegate.dashboardOpen = true }
                .onDisappear { delegate.dashboardOpen = false }
        }
        .defaultSize(width: 760, height: 460)
        .windowResizability(.contentMinSize)
        .defaultLaunchBehavior(.presented)
        .restorationBehavior(.disabled)
        .keyboardShortcut("1", modifiers: .command)

        Settings {
            DisplaySettings(updateDock: delegate.updateDock)
        }
        .windowResizability(.contentSize)
    }
}

extension Profile {
    var tint: Color { isPrimary ? .blue : .purple }
}

extension LimitWindow {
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

private struct MainContent: View {
    @Environment(\.openWindow) private var openWindow
    let monitor: Monitor
    let status: StatusItems

    var body: some View {
        Dashboard(monitor: monitor).onAppear {
            status.attach(monitor) { [openWindow] in
                NSApp.activate(ignoringOtherApps: true)
                openWindow(id: "dashboard")
            }
        }
    }
}

struct ProfilePanel: View {
    let profile: Profile
    @ObservedObject var monitor: Monitor
    let dashboard: () -> Void
    @AppStorage("compactLabels") private var compact = false
    @State private var launchError = false

    private func openClient() async {
        let url = URL(fileURLWithPath: profile.appPath)
        if profile.source == .launcher {
            let alert = NSAlert()
            alert.messageText = "Открыть стороннее приложение?"
            alert.informativeText = profile.appPath
            alert.addButton(withTitle: "Отмена")
            alert.addButton(withTitle: "Открыть")
            guard alert.runModal() == .alertSecondButtonReturn else { return }
        } else {
            let trusted = await Task.detached { Discovery.trustedApp(url) }.value
            guard trusted else { launchError = true; return }
        }
        launchError = !NSWorkspace.shared.open(url)
    }

    var body: some View {
        let snapshot = monitor.data[profile]
        let display = profile.presentation()
        let refreshing = monitor.refreshing
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: display.symbol)
                    .font(.title3)
                    .frame(width: 40, height: 40)
                    .glassEffect(.regular.tint(profile.tint.opacity(0.25)), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(display.title).font(.title2.bold()).lineLimit(1).help(display.title)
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
                    monitor.refreshAll()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .symbolEffect(.rotate, isActive: refreshing)
                }
                .disabled(refreshing)
                .accessibilityLabel("Обновить лимиты всех профилей")
                .buttonStyle(.glass)
                .help("Обновить лимиты всех профилей")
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
                if monitor.isRefreshing(profile) {
                    ProgressView("Загрузка лимитов…").frame(maxWidth: .infinity)
                } else {
                    Text("Нет данных о лимитах").foregroundStyle(.secondary)
                }
            }

            Button {
                dashboard()
            } label: {
                Label("Открыть GPT Limits", systemImage: "macwindow")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glass)
            .controlSize(.large)

            GlassEffectContainer(spacing: 6) {
                HStack(spacing: 8) {
                    Button {
                        Task { await openClient() }
                    } label: {
                        Label("Открыть ChatGPT", systemImage: "arrow.up.forward.app")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(profile.tint)
                    .disabled(profile.isCustom)
                    let action = compact ? "Показать названия профилей" : "Скрыть названия профилей"
                    Button {
                        compact.toggle()
                    } label: {
                        Image(systemName: compact ? "eye" : "eye.slash")
                            .frame(width: 18)
                    }
                    .accessibilityLabel(action)
                    .help(action)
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

private struct FlipPercentage: View {
    let value: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            // Keep each decimal place stable when crossing 9/10 or 99/100.
            ForEach([100, 10, 1], id: \.self) { place in
                if place == 1 || value >= place {
                    let digit = value / place % 10
                    ZStack {
                        Text(verbatim: String(digit))
                            .id(digit)
                            .transition(.asymmetric(
                                insertion: .modifier(active: Flip(angle: -180), identity: Flip(angle: 0)),
                                removal: .modifier(active: Flip(angle: 180), identity: Flip(angle: 0))
                            ))
                    }
                }
            }
            Text(verbatim: "%")
        }
        .font(.title.bold().monospacedDigit())
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.45), value: value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(value)%")
    }

    private struct Flip: ViewModifier, @MainActor Animatable {
        var angle: Double
        var animatableData: Double {
            get { angle }
            set { angle = newValue }
        }

        func body(content: Content) -> some View {
            // The outgoing face folds away before the new face opens.
            content
                .rotation3DEffect(.degrees(angle), axis: (x: 1, y: 0, z: 0))
                .opacity(abs(angle) < 90 ? 1 : 0)
        }
    }
}

struct LimitRow: View {
    let limit: LimitWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline) {
                Text(limit.label).font(.headline)
                Spacer()
                Text("Осталось").foregroundStyle(.secondary)
                FlipPercentage(value: limit.remaining)
            }
            ProgressView(value: Double(limit.remaining), total: 100)
                .tint(limit.tint)
                .animation(.default, value: limit.remaining)
            if let reset = limit.reset {
                Text("Сброс \(reset.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
