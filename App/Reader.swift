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

    private static let workers: OperationQueue = {
        let queue = OperationQueue()
        queue.qualityOfService = .utility
        queue.maxConcurrentOperationCount = 4
        return queue
    }()

    static func fetch(_ profile: Profile) async throws -> Snapshot {
        // Blocking pipe I/O must not occupy Swift's cooperative executor.
        let progress = Progress(totalUnitCount: 1)
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                workers.addOperation {
                    continuation.resume(with: Result { try request(profile, progress: progress) })
                }
            }
        } onCancel: {
            progress.cancel()
        }
    }

    private static func request(_ profile: Profile, progress: Progress) throws -> Snapshot {
        guard !progress.isCancelled else { throw CancellationError() }
        let process = Process()
        let cli = profile.cli
        guard Discovery.trustedCLI(cli),
              profile.home.resolvingSymlinksInPath().path == profile.home.path,
              (try? profile.home.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else { throw Failure.missing }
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
        guard fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1) != -1 else {
            throw Failure.unavailable
        }
        guard !progress.isCancelled else { throw CancellationError() }
        do { try process.run() } catch { throw Failure.unavailable }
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
        do { try input.fileHandleForWriting.write(contentsOf: Data(messages.utf8)) }
        catch { throw Failure.unavailable }
        return try readResponse(output.fileHandleForReading, progress: progress)
    }

    static func readResponse(_ handle: FileHandle, timeout: TimeInterval = 20,
                             progress: Progress? = nil) throws -> Snapshot {
        var descriptor = pollfd(fd: handle.fileDescriptor, events: Int16(POLLIN), revents: 0)
        let deadline = ProcessInfo.processInfo.systemUptime + timeout
        let lineLimit = 1_048_576
        var pending = Data()
        var buffer = [UInt8](repeating: 0, count: 16_384)
        while ProcessInfo.processInfo.systemUptime < deadline {
            if progress?.isCancelled == true { throw CancellationError() }
            let count = poll(&descriptor, 1, 250)
            if count < 0 && errno == EINTR { continue }
            guard count >= 0 else { throw Failure.unavailable }
            if count == 0 { continue }
            let length = read(handle.fileDescriptor, &buffer, buffer.count)
            if length < 0 && errno == EINTR { continue }
            guard length > 0 else { throw Failure.unavailable }
            var chunk = buffer.prefix(length)
            while let end = chunk.firstIndex(of: 10) {
                pending.append(contentsOf: chunk[..<end])
                guard pending.count < lineLimit else { throw Failure.format }
                if let snapshot = try parse(pending) { return snapshot }
                pending.removeAll(keepingCapacity: true)
                chunk = chunk.suffix(from: end + 1)
            }
            pending.append(contentsOf: chunk)
            guard pending.count < lineLimit else { throw Failure.format }
        }
        throw Failure.timeout
    }

    // JSONSerialization bridges booleans to NSNumber as well as numbers.
    private static func integer(_ value: Any?) -> Int? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
        return number as? Int
    }

    static func parse(_ line: Data) throws -> Snapshot? {
        guard let response = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
              response["id"] as? Int == 2 else { return nil }
        guard let result = response["result"] as? [String: Any],
              let limits = result["rateLimits"] as? [String: Any] else { throw Failure.unavailable }
        let windows = ["primary", "secondary"].compactMap { key -> LimitWindow? in
            guard let window = limits[key] as? [String: Any],
                  let minutes = integer(window["windowDurationMins"]), minutes > 0,
                  let used = integer(window["usedPercent"]), used >= 0 else { return nil }
            let reset = integer(window["resetsAt"]).flatMap { seconds in
                (0...253_402_300_799).contains(seconds) ? Date(timeIntervalSince1970: Double(seconds)) : nil
            }
            return LimitWindow(minutes: minutes, remaining: max(0, 100 - used), reset: reset)
        }
        guard !windows.isEmpty else { throw Failure.format }
        return Snapshot(windows: windows.sorted { $0.minutes < $1.minutes }, updated: Date())
    }
}
