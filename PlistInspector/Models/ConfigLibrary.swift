import Foundation
import SwiftUI

@MainActor
final class ConfigLibrary: ObservableObject {
    @Published private(set) var itemsByCategory: [ConfigCategory: [ConfigItem]] = [:]
    @Published private(set) var isLoading = false

    private var lookup: [String: ConfigItem] = [:]

    func item(for id: ConfigItem.ID) -> ConfigItem? {
        lookup[id]
    }

    func reload() async {
        isLoading = true
        defer { isLoading = false }

        async let plists = Self.loadUserPlists()
        async let shells = Self.loadShellConfigs()
        async let domains = Self.loadDefaultsDomains()

        let result: [ConfigCategory: [ConfigItem]] = [
            .userPlists: await plists,
            .shellConfig: await shells,
            .defaultsDomains: await domains
        ]
        itemsByCategory = result
        lookup = Dictionary(uniqueKeysWithValues: result.values.flatMap { $0 }.map { ($0.id, $0) })
    }

    private static func loadUserPlists() async -> [ConfigItem] {
        let prefs = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Preferences", isDirectory: true)
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(
            at: prefs,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }
        return entries
            .filter { $0.pathExtension.lowercased() == "plist" }
            .sorted { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }
            .map { ConfigItem.plist(url: $0) }
    }

    private static func loadShellConfigs() async -> [ConfigItem] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let candidates: [(String, String)] = [
            (".profile", "POSIX login profile"),
            (".bash_profile", "Bash login profile"),
            (".bashrc", "Bash interactive rc"),
            (".zprofile", "Zsh login profile"),
            (".zshrc", "Zsh interactive rc"),
            (".zshenv", "Zsh environment"),
            (".zlogin", "Zsh login"),
            (".zlogout", "Zsh logout"),
            (".inputrc", "Readline config"),
            (".gitconfig", "Git global config"),
            (".ssh/config", "SSH client config")
        ]
        return candidates.map { (rel, label) in
            let url = home.appendingPathComponent(rel)
            return ConfigItem.text(url: url, displayName: rel + "  —  " + label)
        }
    }

    private static func loadDefaultsDomains() async -> [ConfigItem] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        process.arguments = ["domains"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()
        do {
            try process.run()
            process.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let raw = String(data: data, encoding: .utf8) ?? ""
            return raw
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
                .map { ConfigItem.domain($0) }
        } catch {
            return []
        }
    }
}
