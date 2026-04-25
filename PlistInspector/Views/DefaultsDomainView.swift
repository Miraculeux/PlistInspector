import SwiftUI

struct DefaultsDomainView: View {
    let domain: String

    @State private var output: String = ""
    @State private var loadError: String?
    @State private var newKey = ""
    @State private var newType: DefaultsValueType = .string
    @State private var newValue = ""
    @State private var actionError: String?
    @State private var lastInfo: String?

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            ScrollView {
                Text(output.isEmpty ? "(no values)" : output)
                    .font(.system(.body, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
            }
            Divider()
            editor
        }
        .task(id: domain) { await reload() }
        .alert("Read failed", isPresented: .constant(loadError != nil), actions: {
            Button("OK") { loadError = nil }
        }, message: { Text(loadError ?? "") })
        .alert("Action failed", isPresented: .constant(actionError != nil), actions: {
            Button("OK") { actionError = nil }
        }, message: { Text(actionError ?? "") })
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(domain).font(.headline)
                Text("defaults domain").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Reload") { Task { await reload() } }
            if let info = lastInfo {
                Text(info).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(12)
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Write / delete key").font(.subheadline).foregroundStyle(.secondary)
            HStack {
                TextField("Key", text: $newKey)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 220)
                Picker("Type", selection: $newType) {
                    ForEach(DefaultsValueType.allCases) { Text($0.rawValue).tag($0) }
                }
                .frame(width: 140)
                TextField("Value", text: $newValue)
                    .textFieldStyle(.roundedBorder)
            }
            HStack {
                Spacer()
                Button("Delete Key", role: .destructive) {
                    Task { await delete() }
                }
                .disabled(newKey.isEmpty)
                Button("Write") {
                    Task { await write() }
                }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(newKey.isEmpty)
            }
            Text("Tip: writes invoke `/usr/bin/defaults write`. Some system domains require relaunching the owning app.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(12)
    }

    private func reload() async {
        loadError = nil
        do {
            output = try DefaultsService.read(domain: domain)
        } catch {
            output = ""
            loadError = error.localizedDescription
        }
    }

    private func write() async {
        do {
            try DefaultsService.write(domain: domain, key: newKey, type: newType, value: newValue)
            lastInfo = "Wrote \(newKey)"
            await reload()
        } catch {
            actionError = error.localizedDescription
        }
    }

    private func delete() async {
        do {
            try DefaultsService.delete(domain: domain, key: newKey)
            lastInfo = "Deleted \(newKey)"
            await reload()
        } catch {
            actionError = error.localizedDescription
        }
    }
}
