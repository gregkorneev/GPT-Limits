import Foundation

enum Profile: String, CaseIterable, Codable, Sendable {
    case work, plus
    var title: String { self == .work ? "Work" : "Plus" }
    var appPath: String { "/Applications/ChatGPT\(self == .plus ? " Plus" : "").app" }
    var home: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(self == .work ? ".codex" : ".codex-personal")
    }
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
    private static func file(_ profile: Profile) -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appendingPathComponent("\(profile.rawValue).json")
    }

    static func read(_ profile: Profile) -> Snapshot? {
        guard let url = file(profile), let bytes = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Snapshot.self, from: bytes)
    }

    static func write(_ snapshot: Snapshot, for profile: Profile) throws {
        guard let url = file(profile) else { throw CocoaError(.fileWriteNoPermission) }
        try JSONEncoder().encode(snapshot).write(to: url, options: .atomic)
    }
}
