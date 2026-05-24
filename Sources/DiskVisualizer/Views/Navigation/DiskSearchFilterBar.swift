import SwiftUI

struct DiskSearchFilterBar: View {
    @Binding var filters: DiskVisualizationFilters

    var body: some View {
        ViewThatFits(in: .horizontal) {
            horizontalLayout

            VStack(alignment: .leading, spacing: 8) {
                searchField

                ScrollView(.horizontal, showsIndicators: false) {
                    filterControls
                        .padding(.bottom, 1)
                }
            }
        }
    }

    private var horizontalLayout: some View {
        HStack(spacing: 10) {
            searchField
                .frame(minWidth: 220)

            filterControls
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Search files, folders, extensions, or paths", text: $filters.query)
                .textFieldStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(.quaternary.opacity(0.55), in: RoundedRectangle(cornerRadius: 8))
    }

    private var filterControls: some View {
        HStack(spacing: 10) {
            Picker("Size", selection: $filters.minimumSize) {
                ForEach(MinimumFileSize.allCases) { size in
                    Text(size.title).tag(size)
                }
            }
            .labelsHidden()
            .frame(width: 120)

            Picker("Modified", selection: $filters.modifiedWindow) {
                ForEach(ModifiedWindow.allCases) { window in
                    Text(window.title).tag(window)
                }
            }
            .labelsHidden()
            .frame(width: 120)

            Menu {
                ForEach(VisualizationFileCategory.allCases) { category in
                    Toggle(isOn: categoryBinding(category)) {
                        Label(category.title, systemImage: category.systemImage)
                    }
                }

                Divider()

                Button("All Categories") {
                    filters.enabledCategories = Set(VisualizationFileCategory.allCases)
                }

                Button("Clear Categories") {
                    filters.enabledCategories.removeAll()
                }
            } label: {
                Label("Categories", systemImage: "line.3.horizontal.decrease.circle")
            }

            Toggle(isOn: $filters.includePackages) {
                Text("Packages")
            }
            .toggleStyle(.checkbox)
        }
    }

    private func categoryBinding(_ category: VisualizationFileCategory) -> Binding<Bool> {
        Binding(
            get: { filters.enabledCategories.contains(category) },
            set: { isEnabled in
                if isEnabled {
                    filters.enabledCategories.insert(category)
                } else {
                    filters.enabledCategories.remove(category)
                }
            }
        )
    }
}
