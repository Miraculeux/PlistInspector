import SwiftUI

struct SidebarView: View {
    @ObservedObject var library: ConfigLibrary
    @Binding var selection: ConfigItem.ID?
    @State private var query = ""
    @State private var expanded: Set<ConfigCategory> = []

    var body: some View {
        List(selection: $selection) {
            ForEach(ConfigCategory.allCases) { category in
                let items = filtered(library.itemsByCategory[category] ?? [])
                categoryRow(category: category, items: items)
            }
        }
        .listStyle(.sidebar)
        .searchable(text: $query, placement: .sidebar, prompt: "Filter")
        .onChange(of: query) { _, newValue in
            // Auto-expand all categories while filtering so matches are visible.
            if !newValue.isEmpty {
                expanded = Set(ConfigCategory.allCases)
            }
        }
        .overlay {
            if library.isLoading && library.itemsByCategory.isEmpty {
                ProgressView().controlSize(.small)
            }
        }
    }

    @ViewBuilder
    private func categoryRow(category: ConfigCategory, items: [ConfigItem]) -> some View {
        let isExpanded = Binding(
            get: { expanded.contains(category) },
            set: { newValue in
                if newValue { expanded.insert(category) }
                else { expanded.remove(category) }
            }
        )
        DisclosureGroup(isExpanded: isExpanded) {
            if items.isEmpty {
                Text(query.isEmpty ? "(none)" : "(no matches)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(items) { item in
                    itemRow(item)
                        .tag(item.id)
                }
            }
        } label: {
            HStack {
                Label(category.rawValue, systemImage: category.systemImage)
                    .font(.headline)
                Spacer()
                Text("\(library.itemsByCategory[category]?.count ?? 0)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(.quaternary, in: Capsule())
            }
        }
    }

    @ViewBuilder
    private func itemRow(_ item: ConfigItem) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(item.name).lineLimit(1)
            if let subtitle = item.subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
    }

    private func filtered(_ items: [ConfigItem]) -> [ConfigItem] {
        guard !query.isEmpty else { return items }
        let q = query.lowercased()
        return items.filter {
            $0.name.lowercased().contains(q) ||
            ($0.subtitle?.lowercased().contains(q) ?? false)
        }
    }
}
