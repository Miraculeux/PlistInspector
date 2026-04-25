import Foundation

enum ConfigKind: Hashable {
    case plistFile(URL)
    case textFile(URL)
    case defaultsDomain(String)
}

enum ConfigCategory: String, CaseIterable, Identifiable, Hashable {
    case userPlists = "User Plists"
    case shellConfig = "Shell Config"
    case defaultsDomains = "defaults Domains"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .userPlists: "doc.badge.gearshape"
        case .shellConfig: "terminal"
        case .defaultsDomains: "slider.horizontal.3"
        }
    }
}

struct ConfigItem: Identifiable, Hashable {
    let id: String
    let name: String
    let subtitle: String?
    let category: ConfigCategory
    let kind: ConfigKind

    static func plist(url: URL) -> ConfigItem {
        ConfigItem(
            id: "plist:" + url.path,
            name: url.lastPathComponent,
            subtitle: url.deletingLastPathComponent().path
                .replacingOccurrences(of: NSHomeDirectory(), with: "~"),
            category: .userPlists,
            kind: .plistFile(url)
        )
    }

    static func text(url: URL, displayName: String? = nil) -> ConfigItem {
        let exists = FileManager.default.fileExists(atPath: url.path)
        return ConfigItem(
            id: "text:" + url.path,
            name: displayName ?? url.lastPathComponent,
            subtitle: (exists ? "" : "(missing) ") + url.path
                .replacingOccurrences(of: NSHomeDirectory(), with: "~"),
            category: .shellConfig,
            kind: .textFile(url)
        )
    }

    static func domain(_ name: String) -> ConfigItem {
        ConfigItem(
            id: "defaults:" + name,
            name: name,
            subtitle: nil,
            category: .defaultsDomains,
            kind: .defaultsDomain(name)
        )
    }
}
