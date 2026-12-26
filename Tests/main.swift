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
precondition(renamed.id == original.id && renamed.title == "Работа 🚀" && renamed.symbol == "book.fill")
let secondary = many[1].presentation(in: defaults)
precondition(secondary.title == "Secondary" && secondary.symbol == "person.fill")
let legacy = try JSONDecoder().decode(WidgetProfile.self, from: Data(#"{"id":"old","title":"Personal","isPrimary":false}"#.utf8))
precondition(legacy.symbol == "person.fill")
single[0].saveAppearance(title: "  ", symbol: original.symbol, in: defaults)
precondition(single[0].presentation(in: defaults) == original)
print("Profile appearance checks passed")
