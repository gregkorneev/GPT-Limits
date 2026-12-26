import Foundation
import CryptoKit

struct ProfileAppearance: Equatable {
    let title: String
    let symbol: String
}

struct Profile: Hashable, Identifiable, Sendable {
    let title: String
    let home: URL
    let appPath: String
    let cli: String
    enum Source: Hashable, Sendable {
        case primary
        case launcher
        case folder(String)
    }

    let source: Source
    var isPrimary: Bool { source == .primary }
    var isCustom: Bool {
        if case .folder = source { return true }
        return false
    }

    private var approvalKey: String { "approvedLauncher." + id }

    func requiresApproval(in defaults: UserDefaults = .standard) -> Bool {
        source == .launcher && defaults.string(forKey: approvalKey) != appPath
    }

    func revokeApproval(in defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: approvalKey)
    }

    func approve(in defaults: UserDefaults = .standard) {
        guard source == .launcher else { return }
        defaults.set(appPath, forKey: approvalKey)
    }

    var id: String {
        SHA256.hash(data: Data(home.standardizedFileURL.path.utf8))
            .map { String(format: "%02x", $0) }.joined()
    }

    var menuBarKey: String { "menuBarVisible." + id }
    private var appearanceKey: String { "appearance." + id }
    var defaultSymbol: String { isPrimary ? "briefcase.fill" : "person.fill" }

    func presentation(in defaults: UserDefaults = .standard) -> ProfileAppearance {
        let saved = defaults.dictionary(forKey: appearanceKey)
        return ProfileAppearance(title: saved?["title"] as? String ?? title,
                                 symbol: saved?["symbol"] as? String ?? defaultSymbol)
    }

    func saveAppearance(title: String, symbol: String, in defaults: UserDefaults = .standard) {
        var saved: [String: String] = [:]
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty && name != self.title { saved["title"] = name }
        if symbol != defaultSymbol { saved["symbol"] = symbol }
        if saved.isEmpty {
            defaults.removeObject(forKey: appearanceKey)
        } else {
            defaults.set(saved, forKey: appearanceKey)
        }
    }
}
