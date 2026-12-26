import AppKit
import Security

enum Discovery {
    private struct Launcher: Decodable {
        let name: String
        let codexHome: String
    }

    static func scan() -> (profiles: [Profile], hasClient: Bool) {
        let apps = ["com.openai.codex", "com.openai.chat", "com.openai.chatgpt"]
            .flatMap { NSWorkspace.shared.urlsForApplications(withBundleIdentifier: $0) }
        for app in apps {
            guard trustedApp(app), let cli = client(in: app) else { continue }
            return (collect(app: app, cli: cli, launchers: installedLaunchers(),
                           defaultHome: ProcessInfo.processInfo.environment["CODEX_HOME"] ?? "~/.codex",
                           extraHomes: UserDefaults.standard.stringArray(forKey: "extraHomes") ?? []), true)
        }
        return ([], false)
    }

    static func collect(app: URL, cli: String, launchers: [URL], defaultHome: String,
                        extraHomes: [String]) -> [Profile] {
        var profiles: [Profile] = []
        var seen: Set<String> = []
        func append(_ path: String, title: String, target: URL, source: Profile.Source) {
            let expanded = (path as NSString).expandingTildeInPath
            guard expanded.hasPrefix("/"), !expanded.utf8.contains(0) else { return }
            let home = URL(fileURLWithPath: expanded, isDirectory: true)
                .standardizedFileURL.resolvingSymlinksInPath()
            guard (try? home.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true,
                  seen.insert(home.path).inserted else { return }
            profiles.append(Profile(title: title, home: home, appPath: target.path,
                                    cli: cli, source: source))
        }
        append(defaultHome, title: app.deletingPathExtension().lastPathComponent, target: app, source: .primary)
        for url in launchers {
            let metadata = url.appendingPathComponent("Contents/Resources/profile.json")
            guard let info = try? metadata.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
                  info.isRegularFile == true, let size = info.fileSize, size <= 65_536,
                  let data = try? Data(contentsOf: metadata),
                  let profile = try? JSONDecoder().decode(Launcher.self, from: data) else { continue }
            append(profile.codexHome, title: profile.name, target: url.resolvingSymlinksInPath(), source: .launcher)
        }
        for path in extraHomes {
            append(path, title: (path as NSString).lastPathComponent, target: app, source: .folder(path))
        }
        return profiles
    }

    private static func installedLaunchers() -> [URL] {
        let files = FileManager.default
        return files.urls(for: .applicationDirectory, in: [.localDomainMask, .userDomainMask])
            .flatMap { (try? files.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil,
                                                       options: .skipsHiddenFiles)) ?? [] }
            .filter { $0.pathExtension == "app" &&
                Bundle(url: $0)?.executableURL?.lastPathComponent == "CodexProfileLauncher" }
            .sorted { $0.path < $1.path }
    }

    private static func client(in app: URL) -> String? {
        let layouts = ["codex-cli/CodexCLI.app/Contents/MacOS/codex", "codex-cli/bin/codex", "codex"]
        for layout in layouts {
            let path = app.appendingPathComponent("Contents/Resources/" + layout).path
            if trustedCLI(path) { return path }
        }
        return nil
    }

    // Launch Services registrations alone do not establish the identity of the CLI.
    static func trustedCLI(_ path: String) -> Bool {
        let rule = #"anchor apple generic and certificate leaf[subject.OU] = "2DC432GLL2" and identifier "codex""#
        return FileManager.default.isExecutableFile(atPath: path)
            && validSignature(URL(fileURLWithPath: path), rule: rule)
    }

    static func trustedApp(_ url: URL) -> Bool {
        let rule = #"anchor apple generic and certificate leaf[subject.OU] = "2DC432GLL2" and (identifier "com.openai.codex" or identifier "com.openai.chat" or identifier "com.openai.chatgpt")"#
        return validSignature(url, rule: rule)
    }

    private static func validSignature(_ url: URL, rule: String) -> Bool {
        var code: SecStaticCode?
        var requirement: SecRequirement?
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess,
              let code,
              SecRequirementCreateWithString(rule as CFString, [], &requirement) == errSecSuccess,
              let requirement else { return false }
        return SecStaticCodeCheckValidity(code, [], requirement) == errSecSuccess
    }
}
