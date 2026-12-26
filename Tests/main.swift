import Foundation

func parseWindows(_ json: String) throws -> [LimitWindow] {
    let line = Data(#"{"id":2,"result":{"rateLimits":\#(json)}}"#.utf8)
    return try Reader.parse(line)?.windows ?? []
}

let both = try parseWindows(#"{"primary":{"usedPercent":29,"windowDurationMins":10080},"secondary":{"usedPercent":103,"windowDurationMins":300,"resetsAt":123}}"#)
precondition(both.map(\.remaining) == [0, 71])
precondition(both.first?.reset == Date(timeIntervalSince1970: 123))
let week = try parseWindows(#"{"primary":null,"secondary":{"usedPercent":0,"windowDurationMins":10080}}"#)
precondition(week.count == 1 && week.first?.remaining == 100)
let unrelated = try Reader.parse(Data(#"{"id":1}"#.utf8))
precondition(unrelated == nil)
do {
    _ = try parseWindows("{}")
    fatalError("Expected invalid response")
} catch Reader.Failure.format {}

let files = FileManager.default
let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
let launcher = root.appendingPathComponent("Launcher.app")
let resources = launcher.appendingPathComponent("Contents/Resources")
try files.createDirectory(at: resources, withIntermediateDirectories: true)
defer { try? files.removeItem(at: root) }
let home = root.appendingPathComponent("Primary")
let other = root.appendingPathComponent("Another profile")
let custom = root.appendingPathComponent("Custom")
func discover(_ extras: [String] = []) -> [Profile] {
    Discovery.collect(app: root.appendingPathComponent("ChatGPT.app"), cli: "fixture",
                      launchers: [launcher], defaultHome: home.path, extraHomes: extras)
}
precondition(discover().isEmpty)
try files.createDirectory(at: home, withIntermediateDirectories: false)
let single = discover()
precondition(single.count == 1 && single[0].title == "ChatGPT" && single[0].isPrimary)
try files.createDirectory(at: other, withIntermediateDirectories: false)
try files.createDirectory(at: custom, withIntermediateDirectories: false)
try JSONEncoder().encode(["name":"Secondary", "codexHome":other.path])
    .write(to: resources.appendingPathComponent("profile.json"))
let link = root.appendingPathComponent("alias")
try files.createSymbolicLink(at: link, withDestinationURL: home)
let many = discover([link.path, other.path, custom.path, "/nonexistent-gptlimits-test"])
precondition(many.map(\.title) == ["ChatGPT", "Secondary", "Custom"])
precondition(Set(many.map(\.id)).count == 3 && many[0].id == single[0].id)
precondition(!Discovery.trustedCLI("/bin/ls"))
print("Parser, discovery and profile checks passed")

let suite = "ProfileTests." + UUID().uuidString
let defaults = UserDefaults(suiteName: suite)!
defer { defaults.removePersistentDomain(forName: suite) }
let original = single[0].presentation(in: defaults)
precondition(original.symbol == "briefcase.fill")
single[0].saveAppearance(title: "  Работа 🚀  ", symbol: "book.fill", in: defaults)
let renamed = discover()[0].presentation(in: defaults)
precondition(renamed.title == "Работа 🚀" && renamed.symbol == "book.fill")
let secondary = many[1].presentation(in: defaults)
precondition(secondary.title == "Secondary" && secondary.symbol == "person.fill")
single[0].saveAppearance(title: "  ", symbol: original.symbol, in: defaults)
precondition(single[0].presentation(in: defaults) == original)
print("Profile appearance checks passed")

for malformed in [
    #"{"primary":{"usedPercent":true,"windowDurationMins":300}}"#,
    #"{"primary":{"usedPercent":0,"windowDurationMins":true}}"#,
    #"{"primary":{"usedPercent":-1,"windowDurationMins":300}}"#
] {
    do {
        _ = try parseWindows(malformed)
        fatalError("Invalid window accepted")
    } catch Reader.Failure.format {}
}
let invalidDate = try parseWindows(#"{"primary":{"usedPercent":1,"windowDurationMins":300,"resetsAt":true}}"#)
precondition(invalidDate.first?.reset == nil)

let pipe = Pipe()
try pipe.fileHandleForWriting.write(contentsOf: Data("""
{"id":1}
{"id":2,"result":{"rateLimits":{"primary":{"usedPercent":40,"windowDurationMins":300}}}}

""".utf8))
let response = try Reader.readResponse(pipe.fileHandleForReading)
precondition(response.windows.first?.remaining == 60)
do {
    _ = try Reader.readResponse(pipe.fileHandleForReading, timeout: 0.01)
    fatalError("Expected timeout")
} catch Reader.Failure.timeout {}
try pipe.fileHandleForWriting.close()
do {
    _ = try Reader.readResponse(pipe.fileHandleForReading)
    fatalError("Expected EOF")
} catch Reader.Failure.unavailable {}
precondition(!Discovery.trustedApp(launcher))
precondition(!many[1].isCustom && many[2].isCustom)
print("RPC transport and validation checks passed")

actor FixtureReader {
    private var pending: [CheckedContinuation<Snapshot, Error>] = []

    func fetch() async throws -> Snapshot {
        try await withCheckedThrowingContinuation { pending.append($0) }
    }

    func waitForRequest() async throws {
        let deadline = ContinuousClock.now + .seconds(2)
        while pending.isEmpty {
            guard ContinuousClock.now < deadline else { throw Reader.Failure.timeout }
            await Task.yield()
        }
    }

    func finish(_ result: Result<Snapshot, Error>) async throws {
        try await waitForRequest()
        pending.removeFirst().resume(with: result)
    }
}

let fixture = FixtureReader()
let monitor = Monitor(defaults: defaults, start: false) { _ in try await fixture.fetch() }
let profile = many[1]
monitor.applyScan([profile], hasClient: true)
monitor.refreshAll()
precondition(!monitor.refreshing)
monitor.approve(profile)
monitor.refreshAll()
precondition(monitor.isRefreshing(profile))
let moved = Profile(title: profile.title, home: profile.home, appPath: "/Moved.app",
                    cli: profile.cli, source: .launcher)
precondition(moved.requiresApproval(in: defaults))
try await fixture.finish(.success(response))

@MainActor func waitUntilIdle() async throws {
    let deadline = ContinuousClock.now + .seconds(2)
    while monitor.refreshing {
        guard ContinuousClock.now < deadline else { throw Reader.Failure.timeout }
        await Task.yield()
    }
}

try await waitUntilIdle()
monitor.refreshAll()
try await fixture.finish(.failure(Reader.Failure.timeout))
try await waitUntilIdle()
precondition(monitor.data[profile]?.updated == response.updated && monitor.errors[profile] != nil)
monitor.refreshAll()
try await fixture.waitForRequest()
monitor.applyScan([], hasClient: false)
precondition(!monitor.refreshing && monitor.data.isEmpty && monitor.errors.isEmpty)
monitor.applyScan([profile], hasClient: true)
try await fixture.finish(.failure(Reader.Failure.format))
try await fixture.finish(.success(response))
try await waitUntilIdle()
precondition(monitor.data[profile] != nil && monitor.errors.isEmpty)
monitor.revokeApproval(profile)
monitor.refreshAll()
precondition(profile.requiresApproval(in: defaults) && !monitor.refreshing && monitor.data.isEmpty)
print("Approval, stale data and refresh lifecycle checks passed")

let cancelled = Progress(totalUnitCount: 1)
cancelled.cancel()
do {
    _ = try Reader.readResponse(pipe.fileHandleForReading, progress: cancelled)
    fatalError("Expected cancellation")
} catch is CancellationError {}

let oversized = root.appendingPathComponent("oversized.jsonl")
try Data(repeating: 32, count: 1_048_576).write(to: oversized)
let file = try FileHandle(forReadingFrom: oversized)
defer { try? file.close() }
do {
    _ = try Reader.readResponse(file)
    fatalError("Expected line size limit")
} catch Reader.Failure.format {}
print("Cancellation and oversized response checks passed")
