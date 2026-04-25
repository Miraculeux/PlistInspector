import Foundation

enum PlistService {
    static func read(_ url: URL) throws -> (Any, PropertyListSerialization.PropertyListFormat) {
        let data = try Data(contentsOf: url)
        var format = PropertyListSerialization.PropertyListFormat.xml
        let object = try PropertyListSerialization.propertyList(
            from: data, options: [.mutableContainersAndLeaves], format: &format
        )
        return (object, format)
    }

    static func write(_ object: Any, to url: URL,
                      format: PropertyListSerialization.PropertyListFormat) throws {
        let data = try PropertyListSerialization.data(
            fromPropertyList: object, format: format, options: 0
        )
        try data.write(to: url, options: .atomic)
    }

    static func prettyXML(_ object: Any) throws -> String {
        let data = try PropertyListSerialization.data(
            fromPropertyList: object, format: .xml, options: 0
        )
        return String(data: data, encoding: .utf8) ?? ""
    }

    static func parseXML(_ text: String) throws -> Any {
        guard let data = text.data(using: .utf8) else {
            throw NSError(domain: "PlistService", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Invalid UTF-8"])
        }
        var format = PropertyListSerialization.PropertyListFormat.xml
        return try PropertyListSerialization.propertyList(
            from: data, options: [.mutableContainersAndLeaves], format: &format
        )
    }
}
