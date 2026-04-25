import Foundation

/// Order-preserving, type-safe plist value tree.
/// Built specifically so the SwiftUI editor can mutate dictionary keys,
/// array items, and leaf values through bindings without losing key order
/// or coercing types.
indirect enum PlistValue: Equatable {
    case string(String)
    case bool(Bool)
    case integer(Int64)
    case real(Double)
    case date(Date)
    case data(Data)
    case array([PlistValue])
    case dict([DictEntry])

    struct DictEntry: Equatable, Identifiable {
        let id: UUID
        var key: String
        var value: PlistValue

        init(id: UUID = UUID(), key: String, value: PlistValue) {
            self.id = id
            self.key = key
            self.value = value
        }
    }

    enum Kind: String, CaseIterable, Identifiable {
        case string, bool, integer, real, date, data, array, dict
        var id: String { rawValue }
        var displayName: String {
            switch self {
            case .string: "String"
            case .bool: "Bool"
            case .integer: "Integer"
            case .real: "Real"
            case .date: "Date"
            case .data: "Data"
            case .array: "Array"
            case .dict: "Dictionary"
            }
        }
    }

    var kind: Kind {
        switch self {
        case .string: .string
        case .bool: .bool
        case .integer: .integer
        case .real: .real
        case .date: .date
        case .data: .data
        case .array: .array
        case .dict: .dict
        }
    }

    static func defaultValue(for kind: Kind) -> PlistValue {
        switch kind {
        case .string: .string("")
        case .bool: .bool(false)
        case .integer: .integer(0)
        case .real: .real(0)
        case .date: .date(Date())
        case .data: .data(Data())
        case .array: .array([])
        case .dict: .dict([])
        }
    }

    // MARK: - Foundation bridging

    static func fromFoundation(_ object: Any) -> PlistValue {
        if let dict = object as? [String: Any] {
            // Preserve a stable key order: rely on NSDictionary's enumeration when possible,
            // falling back to alphabetical for Swift dicts (which are unordered).
            let entries: [DictEntry]
            if let nsdict = object as? NSDictionary {
                var ordered: [DictEntry] = []
                ordered.reserveCapacity(nsdict.count)
                nsdict.enumerateKeysAndObjects { k, v, _ in
                    if let key = k as? String {
                        ordered.append(DictEntry(key: key, value: fromFoundation(v)))
                    }
                }
                entries = ordered
            } else {
                entries = dict
                    .sorted { $0.key.localizedCaseInsensitiveCompare($1.key) == .orderedAscending }
                    .map { DictEntry(key: $0.key, value: fromFoundation($0.value)) }
            }
            return .dict(entries)
        }
        if let array = object as? [Any] {
            return .array(array.map(fromFoundation))
        }
        if let b = object as? Bool, type(of: object) == type(of: NSNumber(value: true)),
           CFGetTypeID(object as CFTypeRef) == CFBooleanGetTypeID() {
            return .bool(b)
        }
        if let n = object as? NSNumber {
            // NSNumber may carry a Bool — checked above. Otherwise classify by encoding.
            let type = String(cString: n.objCType)
            if type == "q" || type == "i" || type == "l" || type == "s" || type == "Q" {
                return .integer(n.int64Value)
            }
            return .real(n.doubleValue)
        }
        if let s = object as? String { return .string(s) }
        if let d = object as? Date { return .date(d) }
        if let data = object as? Data { return .data(data) }
        return .string(String(describing: object))
    }

    func toFoundation() -> Any {
        switch self {
        case .string(let s): return s
        case .bool(let b): return NSNumber(value: b)
        case .integer(let i): return NSNumber(value: i)
        case .real(let r): return NSNumber(value: r)
        case .date(let d): return d
        case .data(let data): return data
        case .array(let items):
            return items.map { $0.toFoundation() }
        case .dict(let entries):
            let result = NSMutableDictionary()
            for entry in entries {
                result[entry.key] = entry.value.toFoundation()
            }
            return result
        }
    }
}

@MainActor
final class PlistDocument: ObservableObject {
    @Published var root: PlistValue
    let format: PropertyListSerialization.PropertyListFormat

    init(root: PlistValue, format: PropertyListSerialization.PropertyListFormat) {
        self.root = root
        self.format = format
    }

    func toFoundation() -> Any { root.toFoundation() }
}
