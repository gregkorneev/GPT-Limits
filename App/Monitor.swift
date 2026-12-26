import OSLog
import SwiftUI
import WidgetKit

@MainActor
final class Monitor: ObservableObject {
    @Published private(set) var data: [Profile: Snapshot] = [:]
    @Published private(set) var errors: [Profile: String] = [:]
    @Published private(set) var widgetErrors: Set<Profile> = []
    @Published private(set) var busy: Set<Profile> = []
    private let logger = Logger(subsystem: "com.gregkorneev.GPTLimits", category: "cache")
    private var polling: Task<Void, Never>?

    @Published private(set) var profiles: [Profile] = []
    @Published private(set) var scanning = true
    @Published private(set) var hasClient = false
    private var scan: Task<Void, Never>?
    private var extras: [String] { UserDefaults.standard.stringArray(forKey: "extraHomes") ?? [] }

    init() {
        rescan()
        polling = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(180))
                for profile in self?.profiles ?? [] { self?.refresh(profile) }
            }
        }
    }

    func rescan() {
        scanning = true
        scan?.cancel()
        scan = Task { [weak self] in
            let (found, available) = await Task.detached { Discovery.scan() }.value
            guard let self, !Task.isCancelled else { return }
            self.hasClient = available
            if self.profiles != found { self.profiles = found }
            self.scanning = false
            self.data = self.data.filter { found.contains($0.key) }
            self.errors = self.errors.filter { found.contains($0.key) }
            self.widgetErrors.removeAll()
            self.publishProfiles()
            for profile in found {
                if self.data[profile] == nil { self.data[profile] = Cache.read(profile.widget) }
                self.refresh(profile)
            }
        }
    }

    func customize(_ profile: Profile, title: String, symbol: String) {
        objectWillChange.send()
        profile.saveAppearance(title: title, symbol: symbol)
        publishProfiles()
    }

    private func publishProfiles() {
        do {
            try Cache.publish(profiles.map(\.widget))
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            widgetErrors.formUnion(profiles)
        }
    }

    func addFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.showsHiddenFiles = true
        panel.message = "Выберите доверенную папку авторизованного профиля Codex"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let path = url.resolvingSymlinksInPath().standardizedFileURL.path
        let markers = ["auth.json", "config.toml", "sessions", "version.json"]
        guard markers.contains(where: { FileManager.default.fileExists(atPath: url.appendingPathComponent($0).path) }) else {
            let alert = NSAlert()
            alert.messageText = "В этой папке нет признаков профиля Codex"
            alert.informativeText = "Выберите папку данных Codex после входа в приложение."
            alert.runModal()
            return
        }
        guard !profiles.contains(where: { $0.home.path == path }), !extras.contains(path) else { return }
        UserDefaults.standard.set(extras + [path], forKey: "extraHomes")
        rescan()
    }

    func isCustom(_ profile: Profile) -> Bool { extras.contains(profile.home.path) }

    func remove(_ profile: Profile) {
        UserDefaults.standard.set(extras.filter { $0 != profile.home.path }, forKey: "extraHomes")
        rescan()
    }

    deinit { polling?.cancel() }

    func refresh(_ profile: Profile) {
        guard profiles.contains(profile), busy.insert(profile).inserted else { return }
        Task {
            defer { busy.remove(profile) }
            do {
                let snapshot = try await Reader.fetch(profile)
                guard profiles.contains(profile) else { return }
                data[profile] = snapshot
                errors[profile] = nil
                do {
                    try Cache.write(snapshot, for: profile.widget)
                    if Cache.profiles().contains(profile.widget) { widgetErrors.remove(profile) }
                    WidgetCenter.shared.reloadAllTimelines()
                } catch {
                    logger.error("Cache write failed: \((error as NSError).code, privacy: .public)")
                    widgetErrors.insert(profile)
                }
            } catch {
                if profiles.contains(profile) { errors[profile] = error.localizedDescription }
            }
        }
    }
}
