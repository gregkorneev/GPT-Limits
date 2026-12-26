import Foundation
import Darwin

enum Reader {
    enum Failure: String, LocalizedError {
        case missing = "Профиль или приложение ChatGPT не найдены."
        case unavailable = "Не удалось получить лимиты. Проверьте подключение и вход в профиль."
        case timeout = "ChatGPT не ответил за 20 секунд."
        case format = "ChatGPT не вернул поддерживаемые лимиты."

        var errorDescription: String? { rawValue }
    }

    static func fetch(_ profile: Profile) async throws -> Snapshot {
        try await Task.detached(priority: .utility) { try request(profile) }.value
    }

    private static func request(_ profile: Profile) throws -> Snapshot {
        let process = Process()
        let cli = Profile.work.appPath + "/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex"
        guard FileManager.default.isExecutableFile(atPath: cli),
              FileManager.default.fileExists(atPath: profile.home.path) else { throw Failure.missing }
        process.executableURL = URL(fileURLWithPath: cli)
        process.arguments = ["app-server"]
        process.currentDirectoryURL = FileManager.default.homeDirectoryForCurrentUser
        // Never inherit credentials or session overrides from the launching shell.
        process.environment = [
            "HOME": FileManager.default.homeDirectoryForCurrentUser.path,
            "CODEX_HOME": profile.home.path,
            "PATH": "/usr/bin:/bin"
        ]
        let input = Pipe(), output = Pipe()
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        defer {
            try? input.fileHandleForWriting.close()
            // EOF allows app-server to shut down gracefully.
            DispatchQueue.global().asyncAfter(deadline: .now() + 2) {
                if process.isRunning { process.terminate() }
            }
        }
        let messages = """
        {"id":1,"method":"initialize","params":{"clientInfo":{"name":"gpt_limits","version":"1"}}}
        {"method":"initialized"}
        {"id":2,"method":"account/rateLimits/read"}

        """
        try input.fileHandleForWriting.write(contentsOf: Data(messages.utf8))
        let handle = output.fileHandleForReading
        var descriptor = pollfd(fd: handle.fileDescriptor, events: Int16(POLLIN), revents: 0)
        let deadline = ProcessInfo.processInfo.systemUptime + 20
        var pending = Data()
        while ProcessInfo.processInfo.systemUptime < deadline {
            let count = poll(&descriptor, 1, 250)
            if count < 0 && errno == EINTR { continue }
            guard count >= 0 else { throw Failure.unavailable }
            if count == 0 { continue }
            let chunk = handle.availableData
            guard !chunk.isEmpty else { throw Failure.unavailable }
            pending.append(chunk)
            guard pending.count < 1_048_576 else { throw Failure.format }
            while let end = pending.firstIndex(of: 10) {
                let line = pending[..<end]
                pending.removeSubrange(...end)
                if let snapshot = try parse(line) { return snapshot }
            }
        }
        throw Failure.timeout
    }

    static func parse(_ line: Data) throws -> Snapshot? {
        guard let response = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
              response["id"] as? Int == 2 else { return nil }
        guard let result = response["result"] as? [String: Any],
              let limits = result["rateLimits"] as? [String: Any] else { throw Failure.unavailable }
        let windows = ["primary", "secondary"].compactMap { key -> LimitWindow? in
            guard let window = limits[key] as? [String: Any],
                  let minutes = window["windowDurationMins"] as? Int, minutes > 0,
                  let used = window["usedPercent"] as? Int, used >= 0 else { return nil }
            let reset = (window["resetsAt"] as? Double).map(Date.init(timeIntervalSince1970:))
            return LimitWindow(minutes: minutes, remaining: max(0, 100 - used), reset: reset)
        }
        guard !windows.isEmpty else { throw Failure.format }
        return Snapshot(windows: windows.sorted { $0.minutes < $1.minutes }, updated: Date())
    }
}
