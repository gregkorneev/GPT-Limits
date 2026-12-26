import Foundation

struct Snapshot: Sendable {
    let windows: [LimitWindow]
    let updated: Date
}

struct LimitWindow: Sendable {
    let minutes: Int
    let remaining: Int
    let reset: Date?
}
