import SwiftUI
import UniformTypeIdentifiers

/// Inline tree editor for a `PlistDocument`. Leaves use type-appropriate controls,
/// dictionary keys are renameable, and rows can be added / deleted / type-changed.
struct PlistTreeEditor: View {
    @ObservedObject var document: PlistDocument

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            NodeView(
                label: .root,
                value: $document.root,
                depth: 0
            )
        }
    }
}

private enum NodeLabel: Equatable {
    case root
    case key(String)              // dictionary entry
    case index(Int)               // array element

    var display: String {
        switch self {
        case .root: "Root"
        case .key(let k): k
        case .index(let i): "[\(i)]"
        }
    }
}

private struct NodeView: View {
    let label: NodeLabel
    @Binding var value: PlistValue
    let depth: Int

    // Mutators provided by the parent container so the row can rename its
    // own dictionary key, delete itself, etc.
    var onKeyChange: ((String) -> Void)? = nil
    var onDelete: (() -> Void)? = nil
    var onDuplicate: (() -> Void)? = nil
    var onMoveUp: (() -> Void)? = nil
    var onMoveDown: (() -> Void)? = nil

    @State private var isExpanded: Bool = true

    var body: some View {
        switch value {
        case .dict, .array:
            container
        default:
            leaf
        }
    }

    // MARK: - Container (dict / array)

    @ViewBuilder
    private var container: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            VStack(alignment: .leading, spacing: 4) {
                switch value {
                case .dict(let entries):
                    DictChildrenView(entries: entries, depth: depth + 1) { newEntries in
                        value = .dict(newEntries)
                    }
                case .array(let items):
                    ArrayChildrenView(items: items, depth: depth + 1) { newItems in
                        value = .array(newItems)
                    }
                default:
                    EmptyView()
                }
            }
            .padding(.leading, 14)
        } label: {
            HStack(spacing: 8) {
                keyOrIndexLabel
                typeBadge
                Spacer()
                containerSummary
                rowMenu
            }
        }
    }

    @ViewBuilder
    private var containerSummary: some View {
        switch value {
        case .dict(let e):
            Text("\(e.count) item\(e.count == 1 ? "" : "s")")
                .font(.caption).foregroundStyle(.secondary)
        case .array(let a):
            Text("\(a.count) item\(a.count == 1 ? "" : "s")")
                .font(.caption).foregroundStyle(.secondary)
        default: EmptyView()
        }
    }

    // MARK: - Leaf

    @ViewBuilder
    private var leaf: some View {
        HStack(spacing: 8) {
            keyOrIndexLabel
            typeBadge
            Spacer(minLength: 12)
            leafEditor
                .frame(minWidth: 160, maxWidth: 360, alignment: .trailing)
            rowMenu
        }
        .padding(.vertical, 1)
    }

    @ViewBuilder
    private var leafEditor: some View {
        switch value {
        case .string(let s):
            TextField("", text: Binding(
                get: { s },
                set: { value = .string($0) }
            ))
            .textFieldStyle(.roundedBorder)
            .font(.system(.body, design: .monospaced))
        case .bool(let b):
            Toggle("", isOn: Binding(
                get: { b },
                set: { value = .bool($0) }
            ))
            .labelsHidden()
        case .integer(let i):
            TextField("", value: Binding(
                get: { i },
                set: { value = .integer($0) }
            ), format: .number)
            .textFieldStyle(.roundedBorder)
            .font(.system(.body, design: .monospaced))
            .multilineTextAlignment(.trailing)
        case .real(let r):
            TextField("", value: Binding(
                get: { r },
                set: { value = .real($0) }
            ), format: .number)
            .textFieldStyle(.roundedBorder)
            .font(.system(.body, design: .monospaced))
            .multilineTextAlignment(.trailing)
        case .date(let d):
            DatePicker(
                "",
                selection: Binding(
                    get: { d },
                    set: { value = .date($0) }
                ),
                displayedComponents: [.date, .hourAndMinute]
            )
            .labelsHidden()
        case .data(let data):
            Text("<\(data.count) bytes>  \(hexPreview(data))")
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
                .lineLimit(1)
                .truncationMode(.middle)
        default:
            EmptyView()
        }
    }

    private func hexPreview(_ data: Data) -> String {
        let head = data.prefix(8)
        let hex = head.map { String(format: "%02x", $0) }.joined(separator: " ")
        return data.count > head.count ? hex + " …" : hex
    }

    // MARK: - Common bits

    @ViewBuilder
    private var keyOrIndexLabel: some View {
        switch label {
        case .root:
            Text("Root").fontWeight(.semibold)
        case .index(let i):
            Text("[\(i)]")
                .font(.system(.body, design: .monospaced))
                .foregroundStyle(.secondary)
        case .key(let k):
            TextField("key", text: Binding(
                get: { k },
                set: { onKeyChange?($0) }
            ))
            .textFieldStyle(.plain)
            .fontWeight(.semibold)
            .frame(minWidth: 80, maxWidth: 220, alignment: .leading)
        }
    }

    private var typeBadge: some View {
        Menu {
            ForEach(PlistValue.Kind.allCases) { kind in
                Button(kind.displayName) {
                    if kind != value.kind {
                        value = PlistValue.defaultValue(for: kind)
                    }
                }
            }
        } label: {
            Text(value.kind.displayName)
                .font(.caption2)
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                .background(.quaternary, in: Capsule())
                .foregroundStyle(.secondary)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Change type")
    }

    @ViewBuilder
    private var rowMenu: some View {
        if onDelete != nil || onDuplicate != nil || onMoveUp != nil || onMoveDown != nil {
            Menu {
                if let onDuplicate { Button("Duplicate", action: onDuplicate) }
                if let onMoveUp { Button("Move Up", action: onMoveUp) }
                if let onMoveDown { Button("Move Down", action: onMoveDown) }
                if let onDelete {
                    Divider()
                    Button("Delete", role: .destructive, action: onDelete)
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .foregroundStyle(.secondary)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
    }
}

// MARK: - Children containers

private struct DictChildrenView: View {
    let entries: [PlistValue.DictEntry]
    let depth: Int
    let commit: ([PlistValue.DictEntry]) -> Void

    var body: some View {
        ForEach(Array(entries.enumerated()), id: \.element.id) { idx, entry in
            NodeView(
                label: .key(entry.key),
                value: Binding(
                    get: { entry.value },
                    set: { newValue in
                        var copy = entries
                        copy[idx].value = newValue
                        commit(copy)
                    }
                ),
                depth: depth,
                onKeyChange: { newKey in
                    var copy = entries
                    copy[idx].key = newKey
                    commit(copy)
                },
                onDelete: {
                    var copy = entries
                    copy.remove(at: idx)
                    commit(copy)
                },
                onDuplicate: {
                    var copy = entries
                    let dup = PlistValue.DictEntry(
                        key: uniqueKey(base: entry.key + " copy", in: entries),
                        value: entry.value
                    )
                    copy.insert(dup, at: idx + 1)
                    commit(copy)
                },
                onMoveUp: idx > 0 ? {
                    var copy = entries
                    copy.swapAt(idx, idx - 1)
                    commit(copy)
                } : nil,
                onMoveDown: idx < entries.count - 1 ? {
                    var copy = entries
                    copy.swapAt(idx, idx + 1)
                    commit(copy)
                } : nil
            )
        }
        addRow
    }

    private var addRow: some View {
        HStack {
            Menu {
                ForEach(PlistValue.Kind.allCases) { kind in
                    Button("Add \(kind.displayName)") {
                        var copy = entries
                        copy.append(PlistValue.DictEntry(
                            key: uniqueKey(base: "newKey", in: entries),
                            value: PlistValue.defaultValue(for: kind)
                        ))
                        commit(copy)
                    }
                }
            } label: {
                Label("Add key", systemImage: "plus")
                    .font(.caption)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            Spacer()
        }
        .padding(.top, 2)
    }

    private func uniqueKey(base: String, in entries: [PlistValue.DictEntry]) -> String {
        let existing = Set(entries.map(\.key))
        if !existing.contains(base) { return base }
        var i = 2
        while existing.contains("\(base) \(i)") { i += 1 }
        return "\(base) \(i)"
    }
}

private struct ArrayChildrenView: View {
    let items: [PlistValue]
    let depth: Int
    let commit: ([PlistValue]) -> Void

    var body: some View {
        ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
            NodeView(
                label: .index(idx),
                value: Binding(
                    get: { item },
                    set: { newValue in
                        var copy = items
                        copy[idx] = newValue
                        commit(copy)
                    }
                ),
                depth: depth,
                onDelete: {
                    var copy = items
                    copy.remove(at: idx)
                    commit(copy)
                },
                onDuplicate: {
                    var copy = items
                    copy.insert(item, at: idx + 1)
                    commit(copy)
                },
                onMoveUp: idx > 0 ? {
                    var copy = items
                    copy.swapAt(idx, idx - 1)
                    commit(copy)
                } : nil,
                onMoveDown: idx < items.count - 1 ? {
                    var copy = items
                    copy.swapAt(idx, idx + 1)
                    commit(copy)
                } : nil
            )
        }
        addRow
    }

    private var addRow: some View {
        HStack {
            Menu {
                ForEach(PlistValue.Kind.allCases) { kind in
                    Button("Add \(kind.displayName)") {
                        var copy = items
                        copy.append(PlistValue.defaultValue(for: kind))
                        commit(copy)
                    }
                }
            } label: {
                Label("Add item", systemImage: "plus")
                    .font(.caption)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            Spacer()
        }
        .padding(.top, 2)
    }
}
