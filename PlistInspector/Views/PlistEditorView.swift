import SwiftUI
import AppKit

/// Two-mode plist editor:
///  - Tree (inline editable: typed leaves, renameable keys, add/delete rows, change types)
///  - XML Source (free-form text; on switch the doc is serialized; on save back to tree the
///    XML is re-parsed and replaces the document)
struct PlistEditorView: View {
    let url: URL

    @StateObject private var docHolder = DocumentHolder()
    @State private var xmlText: String = ""
    @State private var originalSnapshot: Data = Data()  // serialized form at last load/save
    @State private var loadError: String?
    @State private var saveError: String?
    @State private var lastBackup: URL?
    @State private var mode: Mode = .tree
    @State private var isSaving = false
    @State private var showSaveConfirm = false

    enum Mode: String, CaseIterable, Identifiable {
        case tree = "Tree"
        case xml = "XML Source"
        var id: String { rawValue }
    }

    private var isWritable: Bool {
        FileManager.default.isWritableFile(atPath: url.path)
    }

    private var isDirty: Bool {
        guard let doc = docHolder.document else { return false }
        // Compare against the last saved snapshot via XML serialization for stability
        // across mode switches (binary plists round-trip stably too because we keep `format`).
        if let current = try? PropertyListSerialization.data(
            fromPropertyList: doc.toFoundation(), format: doc.format, options: 0
        ) {
            if current != originalSnapshot { return true }
        }
        if mode == .xml,
           let xmlOriginal = try? PlistService.prettyXML(PlistService.parseXMLOrEmpty(originalXMLString)) {
            _ = xmlOriginal // unused; reserved for future explicit XML diff
        }
        return false
    }

    private var originalXMLString: String {
        (try? String(decoding: PropertyListSerialization.data(
            fromPropertyList: docHolder.document?.toFoundation() ?? [:],
            format: .xml, options: 0
        ), as: UTF8.self)) ?? ""
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            content
            Divider()
            footer
        }
        .task(id: url) { await load() }
        .alert("Failed to load", isPresented: .constant(loadError != nil), actions: {
            Button("OK") { loadError = nil }
        }, message: { Text(loadError ?? "") })
        .alert("Save failed", isPresented: .constant(saveError != nil), actions: {
            Button("OK") { saveError = nil }
        }, message: { Text(saveError ?? "") })
        .confirmationDialog(
            "Save changes to \(url.lastPathComponent)?",
            isPresented: $showSaveConfirm,
            titleVisibility: .visible
        ) {
            Button("Save", role: .destructive) { Task { await save() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("A timestamped backup will be created next to the original file.")
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(url.lastPathComponent).font(.headline)
                Text(url.path).font(.caption).foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            Spacer()
            Picker("", selection: $mode) {
                ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .frame(width: 220)
            .onChange(of: mode) { old, new in
                handleModeChange(from: old, to: new)
            }
        }
        .padding(12)
    }

    @ViewBuilder
    private var content: some View {
        switch mode {
        case .tree:
            ScrollView {
                if let doc = docHolder.document {
                    PlistTreeEditor(document: doc)
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    Text("(no plist loaded)").foregroundStyle(.secondary).padding()
                }
            }
        case .xml:
            TextEditor(text: $xmlText)
                .font(.system(.body, design: .monospaced))
                .disableAutocorrection(true)
                .autocorrectionDisabled(true)
                .padding(8)
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            if !isWritable {
                Label("Read-only (insufficient permissions)", systemImage: "lock")
                    .foregroundStyle(.secondary)
            }
            if let backup = lastBackup {
                Label("Backup: \(backup.lastPathComponent)", systemImage: "clock.arrow.circlepath")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if isDirty {
                Text("Modified").foregroundStyle(.orange).font(.caption)
            }
            Button("Reload") { Task { await load() } }
            Button("Save…") { showSaveConfirm = true }
                .keyboardShortcut("s", modifiers: .command)
                .disabled(!isDirty || isSaving || !isWritable)
                .help("Save with backup")
        }
        .padding(12)
    }

    private func load() async {
        loadError = nil
        do {
            let (object, fmt) = try PlistService.read(url)
            let value = PlistValue.fromFoundation(object)
            let doc = PlistDocument(root: value, format: fmt)
            docHolder.document = doc
            xmlText = try PlistService.prettyXML(object)
            originalSnapshot = try PropertyListSerialization.data(
                fromPropertyList: doc.toFoundation(), format: doc.format, options: 0
            )
        } catch {
            docHolder.document = nil
            xmlText = ""
            originalSnapshot = Data()
            loadError = error.localizedDescription
        }
    }

    private func save() async {
        guard let doc = docHolder.document else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            // If we're in XML mode, parse the current XML buffer first and
            // replace the document with the parsed result.
            if mode == .xml {
                let parsed = try PlistService.parseXML(xmlText)
                let value = PlistValue.fromFoundation(parsed)
                doc.root = value
            }
            lastBackup = try BackupService.backup(url)
            let data = try PropertyListSerialization.data(
                fromPropertyList: doc.toFoundation(), format: doc.format, options: 0
            )
            try data.write(to: url, options: .atomic)
            originalSnapshot = data
            // Refresh XML buffer so the two views stay in sync after save.
            xmlText = try PlistService.prettyXML(doc.toFoundation())
        } catch {
            saveError = error.localizedDescription
        }
    }

    private func handleModeChange(from old: Mode, to new: Mode) {
        guard let doc = docHolder.document else { return }
        switch new {
        case .xml:
            // Serialize current document state into the XML buffer.
            xmlText = (try? PlistService.prettyXML(doc.toFoundation())) ?? xmlText
        case .tree:
            // Try to import edits made in the XML buffer back into the document.
            if let parsed = try? PlistService.parseXML(xmlText) {
                doc.root = PlistValue.fromFoundation(parsed)
            }
            // If parsing fails, we leave the in-memory document untouched and
            // the user can switch back to XML mode to fix the syntax.
            _ = old
        }
    }
}

@MainActor
private final class DocumentHolder: ObservableObject {
    @Published var document: PlistDocument?
}

extension PlistService {
    /// Convenience: parse XML or return an empty dict on failure (used for diffing scaffolding).
    static func parseXMLOrEmpty(_ text: String) -> Any {
        (try? parseXML(text)) ?? [String: Any]()
    }
}
