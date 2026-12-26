import SwiftUI

@MainActor
final class Monitor: ObservableObject {
    @Published private(set) var data: [Profile: Snapshot] = [:]
    @Published private(set) var errors: [Profile: String] = [:]
    private struct Request {
        let token: UUID
        let task: Task<Void, Never>
    }

    @Published private var requests: [Profile: Request] = [:]
    var refreshing: Bool { !requests.isEmpty }
    func isRefreshing(_ profile: Profile) -> Bool { requests[profile] != nil }
    private let fetch: @Sendable (Profile) async throws -> Snapshot
    private let defaults: UserDefaults
    private var polling: Task<Void, Never>?

    @Published private(set) var profiles: [Profile] = []
    @Published private(set) var scanning = true
    @Published private(set) var hasClient = false
    private var scan: Task<Void, Never>?
    private var extras: [String] { defaults.stringArray(forKey: "extraHomes") ?? [] }

    init(defaults: UserDefaults = .standard, start: Bool = true,
         fetch: @escaping @Sendable (Profile) async throws -> Snapshot = { try await Reader.fetch($0) }) {
        self.defaults = defaults
        self.fetch = fetch
        guard start else { return }
        rescan()
        polling = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(180)) } catch { return }
                self?.refreshAll()
            }
        }
    }

    func rescan() {
        scanning = true
        scan?.cancel()
        scan = Task { [weak self] in
            let (found, available) = await Task.detached { Discovery.scan() }.value
            guard let self, !Task.isCancelled else { return }
            self.applyScan(found, hasClient: available)
        }
    }

    func applyScan(_ found: [Profile], hasClient: Bool) {
        self.hasClient = hasClient
        let active = Set(found.filter { !$0.requiresApproval(in: defaults) })
        for (profile, request) in requests where !active.contains(profile) {
            request.task.cancel()
        }
        requests = requests.filter { active.contains($0.key) }
        data = data.filter { active.contains($0.key) }
        errors = errors.filter { active.contains($0.key) }
        if profiles != found { profiles = found }
        scanning = false
        refreshAll()
    }

    func revokeApproval(_ profile: Profile) {
        guard profile.source == .launcher, profiles.contains(profile) else { return }
        profile.revokeApproval(in: defaults)
        requests.removeValue(forKey: profile)?.task.cancel()
        data[profile] = nil
        errors[profile] = nil
    }

    func approve(_ profile: Profile) {
        guard profiles.contains(profile), profile.requiresApproval(in: defaults) else { return }
        profile.approve(in: defaults)
        refresh(profile)
    }

    func customize(_ profile: Profile, title: String, symbol: String) {
        objectWillChange.send()
        profile.saveAppearance(title: title, symbol: symbol, in: defaults)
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
        defaults.set(extras + [path], forKey: "extraHomes")
        rescan()
    }

    func remove(_ profile: Profile) {
        guard case let .folder(path) = profile.source else { return }
        defaults.set(extras.filter { $0 != path }, forKey: "extraHomes")
        rescan()
    }

    isolated deinit {
        polling?.cancel()
        scan?.cancel()
        for request in requests.values { request.task.cancel() }
    }

    func refreshAll() {
        for profile in profiles where !isRefreshing(profile) && !profile.requiresApproval(in: defaults) {
            refresh(profile)
        }
    }

    private func refresh(_ profile: Profile) {
        let token = UUID()
        let task = Task { [weak self, fetch] in
            let result: Result<Snapshot, Error>
            do { result = .success(try await fetch(profile)) }
            catch { result = .failure(error) }
            // A removed and re-added profile may already have another request.
            guard let self, self.requests[profile]?.token == token else { return }
            self.requests[profile] = nil
            switch result {
            case .success(let snapshot):
                self.data[profile] = snapshot
                self.errors[profile] = nil
            case .failure(let error):
                self.errors[profile] = error.localizedDescription
            }
        }
        requests[profile] = Request(token: token, task: task)
    }
}
