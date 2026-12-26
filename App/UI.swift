import ServiceManagement
import SwiftUI
import Combine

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

@MainActor
final class StatusItems {
    private var items: [NSStatusItem] = []
    private var subscriptions = Set<AnyCancellable>()
    private let panel = NSPopover()
    private var showDashboard: () -> Void = {}
    private weak var monitor: Monitor?

    func attach(_ monitor: Monitor, dashboard: @escaping () -> Void) {
        showDashboard = dashboard
        guard self.monitor !== monitor else { return }
        self.monitor = monitor
        monitor.$profiles.sink { [weak self] profiles in
            self?.rebuild(profiles)
        }.store(in: &subscriptions)
        monitor.objectWillChange.receive(on: RunLoop.main).sink { [weak self] in
            self?.update()
        }.store(in: &subscriptions)
        NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
            .receive(on: RunLoop.main).sink { [weak self] _ in self?.update() }
            .store(in: &subscriptions)
    }

    private func rebuild(_ profiles: [Profile]) {
        panel.performClose(nil)
        items.forEach { NSStatusBar.system.removeStatusItem($0) }
        items = (0..<max(1, profiles.count)).map { index in
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            item.button?.tag = index
            item.button?.target = self
            item.button?.action = #selector(toggle(_:))
            item.button?.title = "GPT Limits"
            return item
        }
        Task { @MainActor in update() }
    }

    private func update() {
        guard let monitor else { return }
        let defaults = UserDefaults.standard
        let period = defaults.bool(forKey: "showWeek") ? 10080 : 300
        for (item, profile) in zip(items, monitor.profiles) {
            let visible = defaults.object(forKey: profile.menuBarKey) as? Bool ?? true
            if item.isVisible != visible {
                if !visible && current == item.button?.tag { panel.performClose(nil) }
                item.isVisible = visible
            }
            guard visible, let button = item.button else { continue }
            let display = profile.presentation()
            let windows = monitor.data[profile]?.windows ?? []
            let limit = windows.first { $0.minutes == period } ?? windows.first
            let value = limit.map { "\($0.remaining)%" } ?? "…"
            let title = defaults.bool(forKey: "compactLabels") ? "" : String(display.title.prefix(16)) + " "
            button.image = NSImage(systemSymbolName: display.symbol, accessibilityDescription: display.title)
            button.imagePosition = .imageLeading
            button.title = title + value + (monitor.errors[profile] == nil ? "" : "!")
            button.toolTip = display.title
        }
    }

    @objc private func toggle(_ sender: NSStatusBarButton) {
        guard let monitor else { return }
        if panel.isShown {
            let same = current == sender.tag
            panel.performClose(nil)
            if same { return }
        }
        guard monitor.profiles.indices.contains(sender.tag) else { showDashboard(); return }
        current = sender.tag
        let view = ProfilePanel(profile: monitor.profiles[sender.tag], monitor: monitor,
            dashboard: { [weak self] in self?.panel.performClose(nil); self?.showDashboard() })
        panel.behavior = .transient
        panel.contentViewController = NSHostingController(rootView: view)
        panel.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
    }

    private var current: Int?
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

private struct ProfilePanel: View {
    let profile: Profile
    @ObservedObject var monitor: Monitor
    let dashboard: () -> Void
    @AppStorage("compactLabels") private var compact = false
    @State private var launchError = false

    var body: some View {
        let snapshot = monitor.data[profile]
        let display = profile.presentation()
        let refreshing = !monitor.busy.isEmpty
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
                if monitor.busy.contains(profile) {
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
                        let url = URL(fileURLWithPath: profile.appPath)
                        launchError = !NSWorkspace.shared.open(url)
                    } label: {
                        Label("Открыть ChatGPT", systemImage: "arrow.up.forward.app")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(profile.tint)
                    .disabled(monitor.isCustom(profile))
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

    private struct Flip: ViewModifier, Animatable {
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

private struct LoginItemToggle: View {
    @State private var status = SMAppService.mainApp.status
    @State private var errorMessage: String?

    var body: some View {
        Toggle("Запускать при входе в macOS", isOn: Binding(
            get: { status == .enabled },
            set: setEnabled
        ))
        .toggleStyle(.switch)
        .onAppear { status = SMAppService.mainApp.status }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            status = SMAppService.mainApp.status
        }
        if status == .requiresApproval {
            Button("Разрешить автозапуск в Системных настройках…") {
                SMAppService.openSystemSettingsLoginItems()
            }
            .buttonStyle(.link)
        } else if let errorMessage {
            Text(errorMessage)
                .font(.caption)
                .foregroundStyle(.red)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func setEnabled(_ enabled: Bool) {
        let service = SMAppService.mainApp
        errorMessage = nil
        defer { status = service.status }
        do {
            if enabled {
                if service.status == .requiresApproval {
                    SMAppService.openSystemSettingsLoginItems()
                } else if service.status != .enabled {
                    try service.register()
                }
            } else if service.status == .enabled {
                try service.unregister()
            }
        } catch {
            errorMessage = "Не удалось изменить автозапуск. " + error.localizedDescription
        }
    }
}

private struct DisplaySettings: View {
    let updateDock: () -> Void
    @AppStorage("showDock") private var showDock = false
    @AppStorage("compactLabels") private var compact = false
    @AppStorage("showWeek") private var showWeek = false

    var body: some View {
        Form {
            Section("Приложение") {
                LoginItemToggle()
                Toggle("Оставлять значок в Dock после закрытия окна", isOn: $showDock)
                    .onChange(of: showDock) { updateDock() }
            }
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
        .frame(width: 440, height: 365)
    }
}
