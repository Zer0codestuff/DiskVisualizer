import SwiftUI

struct DiskBreadcrumbBar: View {
    var root: FolderNode
    var selectedFolderID: FolderNode.ID
    @Binding var selectedFolderIDBinding: FolderNode.ID?
    @Binding var selection: DiskVisualizationSelection

    private var breadcrumbs: [FolderNode] {
        root.ancestry(forFolderID: selectedFolderID) ?? [root]
    }

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(breadcrumbs.enumerated()), id: \.element.id) { index, folder in
                Button {
                    selectedFolderIDBinding = folder.id
                    selection = .folder(folder.id)
                } label: {
                    Label(folder.displayName, systemImage: index == 0 ? "internaldrive" : "folder")
                        .labelStyle(.titleAndIcon)
                }
                .buttonStyle(.borderless)

                if index < breadcrumbs.count - 1 {
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }

            Spacer()
        }
        .font(.callout)
    }
}
