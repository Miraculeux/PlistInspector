import Foundation

enum DefaultsService {
    static func read(domain: String) throws -> String {
        try runDefaults(["read", domain])
    }

    static func readType(domain: String, key: String) -> String? {
        (try? runDefaults(["read-type", domain, key]))?
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func write(domain: String, key: String, type: DefaultsValueType, value: String) throws {
        var args = ["write", domain, key, type.flag]
        args.append(value)
        _ = try runDefaults(args)
    }

    static func delete(domain: String, key: String) throws {
        _ = try runDefaults(["delete", domain, key])
    }

    @discardableResult
    private static func runDefaults(_ args: [String]) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        process.arguments = args
        let out = Pipe()
        let err = Pipe()
        process.standardOutput = out
        process.standardError = err
        try process.run()
        process.waitUntilExit()
        let outData = out.fileHandleForReading.readDataToEndOfFile()
        let errData = err.fileHandleForReading.readDataToEndOfFile()
        if process.terminationStatus != 0 {
            let msg = String(data: errData, encoding: .utf8) ?? "defaults failed"
            throw NSError(domain: "DefaultsService", code: Int(process.terminationStatus),
                          userInfo: [NSLocalizedDescriptionKey: msg])
        }
        return String(data: outData, encoding: .utf8) ?? ""
    }
}

enum DefaultsValueType: String, CaseIterable, Identifiable {
    case string, int, float, bool, data, date
    var id: String { rawValue }
    var flag: String { "-" + rawValue }
}
