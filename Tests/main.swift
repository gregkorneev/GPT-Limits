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
precondition(Profile.work.home != Profile.plus.home)
print("Parser and profile checks passed")
