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
    let isPrimary: Bool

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
