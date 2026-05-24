import SwiftUI

struct DiskSidebarView: View {
    var snapshot: DiskVisualizationSnapshot
    @Binding var selectedFolderID: FolderNode.ID?
    @Binding var selection: DiskVisualizationSelection

    var body: some View {
        List(selection: folderSelection) {
            Section {
                Button {
                    selection = .overview
                    selectedFolderID = snapshot.root.id
                } label: {
                    Label("Overview", systemImage: "chart.pie")
                }
                .buttonStyle(.plain)
            }

            Section("Storage") {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(snapshot.volumeName)
                            .font(.headline)
                        Spacer()
                        Text(DiskSizeFormatter.string(from: snapshot.usedBytes))
                            .foregroundStyle(.secondary)
                    }

                    ProgressView(value: usedStorageRatio)

                    HStack {
                        Text("Used \(DiskSizeFormatter.string(from: snapshot.usedBytes))")
                        Spacer()
                        if let freeBytes = snapshot.freeBytes {
                            Text("Free \(DiskSizeFormatter.string(from: freeBytes))")
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
            }

            Section("Folders") {
                FolderTreeView(
                    root: snapshot.root,
                    selectedFolderID: $selectedFolderID,
                    selection: $selection
                )
            }
        }
        .listStyle(.sidebar)
        .frame(minWidth: 240)
        .onAppear {
            if selectedFolderID == nil {
                selectedFolderID = snapshot.root.id
            }
        }
    }

    private var folderSelection: Binding<String?> {
        Binding(
            get: { selectedFolderID },
            set: { newValue in
                selectedFolderID = newValue
                if let newValue {
                    selection = .folder(newValue)
                }
            }
        )
    }

    private var usedStorageRatio: Double {
        guard let capacity = snapshot.capacityBytes, capacity > 0 else { return 0 }
        return min(Double(snapshot.usedBytes) / Double(capacity), 1)
    }
}

struct FolderTreeView: View {
    var root: FolderNode
    @Binding var selectedFolderID: FolderNode.ID?
    @Binding var selection: DiskVisualizationSelection

    var body: some View {
        DisclosureGroup {
            ForEach(root.sortedChildren) { child in
                FolderTreeRow(
                    folder: child,
                    level: 0,
                    selectedFolderID: $selectedFolderID,
                    selection: $selection
                )
            }
        } label: {
            folderButton(root, level: 0)
        }
        .disclosureGroupStyle(.automatic)
    }

    private func folderButton(_ folder: FolderNode, level: Int) -> some View {
        Button {
            selectedFolderID = folder.id
            selection = .folder(folder.id)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: folder.id == root.id ? "internaldrive" : "folder")
                    .foregroundStyle(.secondary)
                    .frame(width: 16)

                VStack(alignment: .leading, spacing: 1) {
                    Text(folder.displayName)
                        .lineLimit(1)
                    Text("\(DiskSizeFormatter.string(from: folder.sizeBytes)) - \(folder.fileCount.formatted()) files")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.leading, CGFloat(level) * 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct FolderTreeRow: View {
    var folder: FolderNode
    var level: Int
    @Binding var selectedFolderID: FolderNode.ID?
    @Binding var selection: DiskVisualizationSelection

    var body: some View {
        if folder.children.isEmpty {
            folderButton
        } else {
            DisclosureGroup {
                ForEach(folder.sortedChildren) { child in
                    FolderTreeRow(
                        folder: child,
                        level: level + 1,
                        selectedFolderID: $selectedFolderID,
                        selection: $selection
                    )
                }
            } label: {
                folderButton
            }
        }
    }

    private var folderButton: some View {
        Button {
            selectedFolderID = folder.id
            selection = .folder(folder.id)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "folder")
                    .foregroundStyle(.secondary)
                    .frame(width: 16)

                VStack(alignment: .leading, spacing: 1) {
                    Text(folder.displayName)
                        .lineLimit(1)
                    Text("\(DiskSizeFormatter.string(from: folder.sizeBytes)) - \(folder.fileCount.formatted()) files")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.leading, CGFloat(level) * 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

