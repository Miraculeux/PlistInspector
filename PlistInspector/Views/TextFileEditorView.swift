import SwiftUI

struct TextFileEditorView: View {
    let url: URL

    @State private var text: String = ""
    @State private var originalText: String = ""
    @State private var loadError: String?
    @State private var saveError: String?
    @State private var lastBackup: URL?
    @State private var fileExists = false
    @State private var showSaveConfirm = false
    @State private var ownerInfo: String?       // e.g. "root  -rw-r--r--"
    @State private var writableProbe: Bool = true

    private var isDirty: Bool { text != originalText }

    /// Authoritative writability check: uses access(W_OK) for existing files
    /// and the parent directory for missing files.
    private var isWritable: Bool { writableProbe }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            TextEditor(text: $text)
                .font(.system(.body, design: .monospaced))
                .disableAutocorrection(true)
                .autocorrectionDisabled(true)
                .padding(8)
                .disabled(!isWritable)
                .opacity(isWritable ? 1.0 : 0.6)
                .overlay(alignment: .topTrailing) {
                    if !isWritable {
                        Label("Read-only", systemImage: "lock.fill")
                            .font(.caption)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(.thinMaterial, in: Capsule())
                            .padding(8)
                    }
                }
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
            fileExists ? "Save changes to \(url.lastPathComponent)?" : "Create \(url.lastPathComponent)?",
            isPresented: $showSaveConfirm,
            titleVisibility: .visible
        ) {
            Button(fileExists ? "Save" : "Create", role: .destructive) {
                Task { await save() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(fileExists
                 ? "A timestamped backup will be created next to the original."
                 : "The file does not exist yet and will be created.")
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(url.lastPathComponent).font(.headline)
                Text(url.path).font(.caption).foregroundStyle(.secondary)
                    .textSelection(.enabled)
                if let info = ownerInfo {
                    Text(info)
                        .font(.caption.monospaced())
                        .foregroundStyle(isWritable ? Color.secondary : Color.red)
                        .help(isWritable
                              ? "Owned by you and writable."
                              : "File is not writable by the current user. Change ownership/mode in Terminal to edit it (e.g. `sudo chown $USER \(url.path)`).")
                }
            }
            Spacer()
            if !fileExists {
                Label("New file", systemImage: "doc.badge.plus")
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
    }

    private var footer: some View {
        HStack(spacing: 12) {
            if !isWritable {
                Label("Read-only", systemImage: "lock").foregroundStyle(.red)
            }
            if let backup = lastBackup {
                Label("Backup: \(backup.lastPathComponent)", systemImage: "clock.arrow.circlepath")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if isDirty {
                Text("Modified").foregroundStyle(.orange).font(.caption)
            }
            Button("Reload") { Task { await load() } }
            Button("Save…") { showSaveConfirm = true }
                .keyboardShortcut("s", modifiers: .command)
                .disabled(!isDirty || !isWritable)
        }
        .padding(12)
    }

    private func load() async {
        loadError = nil
        let fm = FileManager.default
        fileExists = fm.fileExists(atPath: url.path)
        refreshWritability()
        if !fileExists {
            text = ""
            originalText = ""
            return
        }
        do {
            let s = try String(contentsOf: url, encoding: .utf8)
            text = s
            originalText = s
        } catch {
            loadError = error.localizedDescription
        }
    }

    private func refreshWritability() {
        let path = url.path
        let fm = FileManager.default
        if fm.fileExists(atPath: path) {
            // Use access(2) — the authoritative POSIX check, including ACLs.
            writableProbe = access(path, W_OK) == 0
            ownerInfo = describeFile(at: path)
        } else {
            let parent = url.deletingLastPathComponent().path
            writableProbe = access(parent, W_OK) == 0
            ownerInfo = "(file does not exist)"
        }
    }

    private func describeFile(at path: String) -> String? {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: path) else { return nil }
        let owner = (attrs[.ownerAccountName] as? String) ?? "?"
        let group = (attrs[.groupOwnerAccountName] as? String) ?? "?"
        let perms = (attrs[.posixPermissions] as? NSNumber)?.uint16Value ?? 0
        return "owner: \(owner):\(group)  mode: \(modeString(perms))"
    }

    private func modeString(_ mode: UInt16) -> String {
        let bits: [(UInt16, String)] = [
            (0o400, "r"), (0o200, "w"), (0o100, "x"),
            (0o040, "r"), (0o020, "w"), (0o010, "x"),
            (0o004, "r"), (0o002, "w"), (0o001, "x")
        ]
        return bits.map { (mode & $0.0) != 0 ? $0.1 : "-" }.joined()
    }

    private func save() async {
        do {
            lastBackup = try BackupService.backup(url)
            try text.write(to: url, atomically: true, encoding: .utf8)
            originalText = text
            fileExists = true
            refreshWritability()
        } catch {
            saveError = error.localizedDescription
        }
    }
}
