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

    init() {
        for profile in Profile.allCases {
            data[profile] = Cache.read(profile)
        }
        polling = Task { [weak self] in
            while !Task.isCancelled {
                for profile in Profile.allCases { self?.refresh(profile) }
                try? await Task.sleep(for: .seconds(180))
            }
        }
    }

    deinit { polling?.cancel() }

    func refresh(_ profile: Profile) {
        guard busy.insert(profile).inserted else { return }
        Task {
            defer { busy.remove(profile) }
            do {
                let snapshot = try await Reader.fetch(profile)
                data[profile] = snapshot
                errors[profile] = nil
                do {
                    try Cache.write(snapshot, for: profile)
                    widgetErrors.remove(profile)
                    logger.notice("Saved snapshot for \(profile.rawValue, privacy: .public)")
                    WidgetCenter.shared.reloadAllTimelines()
                } catch {
                    logger.error("Cache write failed: \((error as NSError).code, privacy: .public)")
                    widgetErrors.insert(profile)
                }
            } catch {
                errors[profile] = error.localizedDescription
            }
        }
    }
}
