import Foundation
import CryptoKit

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

    var widget: WidgetProfile { WidgetProfile(id: id, title: title, isPrimary: isPrimary) }
}
