import Combine
import SwiftUI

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
        subscriptions.removeAll()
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
        // Keep a dashboard shortcut available when all launcher approvals are revoked.
        let count = profiles.count + (profiles.contains(where: { $0.source != .launcher }) ? 0 : 1)
        items = (0..<count).map { index in
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            item.isVisible = false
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
        if items.count > monitor.profiles.count, let shortcut = items.last {
            let needed = monitor.profiles.allSatisfy { $0.requiresApproval() }
            if shortcut.isVisible != needed { shortcut.isVisible = needed }
        }
        for (item, profile) in zip(items, monitor.profiles) {
            let visible = !profile.requiresApproval() && (defaults.object(forKey: profile.menuBarKey) as? Bool ?? true)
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
