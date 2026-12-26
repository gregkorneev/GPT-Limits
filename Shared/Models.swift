import Foundation

struct WidgetProfile: Codable, Hashable, Sendable, Identifiable {
    let id: String
    let title: String
    let isPrimary: Bool
    var customSymbol: String?
    static func defaultSymbol(isPrimary: Bool) -> String { isPrimary ? "briefcase.fill" : "person.fill" }
    var symbol: String { customSymbol ?? Self.defaultSymbol(isPrimary: isPrimary) }
}

struct Snapshot: Codable, Sendable {
    let windows: [LimitWindow]
    let updated: Date
}

struct LimitWindow: Codable, Sendable {
    let minutes: Int
    let remaining: Int
    let reset: Date?
}

enum Cache {
    static let group = "group.com.gregkorneev.GPTLimits"
    private static var index: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appendingPathComponent("profiles.json")
    }

    static func profiles() -> [WidgetProfile] {
        guard let index, let data = try? Data(contentsOf: index) else { return [] }
        return (try? JSONDecoder().decode([WidgetProfile].self, from: data)) ?? []
    }

    static func publish(_ profiles: [WidgetProfile]) throws {
        guard let index else { throw CocoaError(.fileWriteNoPermission) }
        try JSONEncoder().encode(profiles).write(to: index, options: .atomic)
    }

    private static func file(_ profile: WidgetProfile) -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appendingPathComponent("\(profile.id).json")
    }

    static func read(_ profile: WidgetProfile) -> Snapshot? {
        guard let url = file(profile), let bytes = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Snapshot.self, from: bytes)
    }

    static func write(_ snapshot: Snapshot, for profile: WidgetProfile) throws {
        guard let url = file(profile) else { throw CocoaError(.fileWriteNoPermission) }
        try JSONEncoder().encode(snapshot).write(to: url, options: .atomic)
    }
}
