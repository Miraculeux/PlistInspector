import SwiftUI

struct ContentView: View {
    @StateObject private var library = ConfigLibrary()
    @State private var selection: ConfigItem.ID?

    var body: some View {
        NavigationSplitView {
            SidebarView(library: library, selection: $selection)
                .frame(minWidth: 260)
        } detail: {
            if let id = selection, let item = library.item(for: id) {
                DetailView(item: item)
                    .id(item.id)
            } else {
                ContentUnavailableView(
                    "Select a configuration",
                    systemImage: "doc.text.magnifyingglass",
                    description: Text("Pick an item from the sidebar to view or edit it.")
                )
            }
        }
        .task { await library.reload() }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task { await library.reload() }
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
            }
        }
    }
}

struct DetailView: View {
    let item: ConfigItem

    var body: some View {
        switch item.kind {
        case .plistFile(let url):
            PlistEditorView(url: url)
        case .textFile(let url):
            TextFileEditorView(url: url)
        case .defaultsDomain(let domain):
            DefaultsDomainView(domain: domain)
        }
    }
}
