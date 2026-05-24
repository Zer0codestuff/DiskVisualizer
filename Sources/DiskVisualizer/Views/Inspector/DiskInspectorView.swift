import SwiftUI

struct DiskInspectorView: View {
    var snapshot: DiskVisualizationSnapshot
    var selection: DiskVisualizationSelection
    var revealPathAction: ((String) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Label("Inspector", systemImage: "info.circle")
                    .font(.headline)
                Spacer()
            }
            .padding(14)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    content
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(.thinMaterial)
    }

    @ViewBuilder
    private var content: some View {
        switch selection {
        case .overview:
            SnapshotInspectorSection(snapshot: snapshot)
        case .folder(let folderID):
            if let folder = snapshot.root.folder(withID: folderID) {
                FolderInspectorSection(folder: folder, revealPathAction: revealPathAction)
            } else {
                InspectorPlaceholder(title: "Folder Not Found", systemImage: "folder.badge.questionmark")
            }
        case .file(let fileID):
            if let file = snapshot.root.file(withID: fileID) {
                FileInspectorSection(file: file, revealPathAction: revealPathAction)
            } else {
                InspectorPlaceholder(title: "File Not Found", systemImage: "doc.badge.questionmark")
            }
        case .category(let category):
            CategoryInspectorSection(
                category: category,
                files: snapshot.root.flattenedFiles.filter { $0.category == category }
            )
        case .fileExtension(let fileExtension):
            ExtensionInspectorSection(
                fileExtension: fileExtension,
                files: snapshot.root.flattenedFiles.filter { $0.fileExtension == fileExtension }
            )
        case .duplicates:
            if let group = snapshot.duplicateGroup(for: selection) {
                DuplicateInspectorSection(group: group)
            } else {
                InspectorPlaceholder(title: "Group Not Found", systemImage: "doc.on.doc")
            }
        }
    }
}

private struct SnapshotInspectorSection: View {
    var snapshot: DiskVisualizationSnapshot

    var body: some View {
        InspectorHeader(systemImage: "internaldrive", title: snapshot.volumeName, subtitle: "Scan overview")

        InspectorMetricGrid(metrics: [
            ("Used", DiskSizeFormatter.string(from: snapshot.usedBytes)),
            ("Files", snapshot.fileCount.formatted()),
            ("Folders", snapshot.folderCount.formatted()),
            ("Duplicates", DiskSizeFormatter.string(from: snapshot.reclaimableDuplicateBytes))
        ])

        InspectorField(title: "Scanned", value: snapshot.scannedAt.formatted(date: .complete, time: .shortened))
        if let capacityBytes = snapshot.capacityBytes {
            InspectorField(title: "Capacity", value: DiskSizeFormatter.string(from: capacityBytes))
        }
        if let freeBytes = snapshot.freeBytes {
            InspectorField(title: "Free", value: DiskSizeFormatter.string(from: freeBytes))
        }
    }
}

private struct FolderInspectorSection: View {
    var folder: FolderNode
    var revealPathAction: ((String) -> Void)?

    var body: some View {
        InspectorHeader(systemImage: "folder.fill", title: folder.displayName, subtitle: folder.path)
        RevealButton(path: folder.path, revealPathAction: revealPathAction)
        InspectorMetricGrid(metrics: [
            ("Size", DiskSizeFormatter.string(from: folder.sizeBytes)),
            ("Files", folder.fileCount.formatted()),
            ("Folders", folder.folderCount.formatted()),
            ("Children", folder.children.count.formatted())
        ])
        InspectorField(title: "Path", value: folder.path)
        InspectorField(title: "Modified", value: folder.modifiedAt?.formatted(date: .abbreviated, time: .shortened) ?? "Unknown")
    }
}

private struct FileInspectorSection: View {
    var file: FileItem
    var revealPathAction: ((String) -> Void)?

    var body: some View {
        InspectorHeader(systemImage: file.category.systemImage, title: file.name, subtitle: file.kindDescription)
        RevealButton(path: file.path, revealPathAction: revealPathAction)
        InspectorMetricGrid(metrics: [
            ("Size", DiskSizeFormatter.string(from: file.sizeBytes)),
            ("Category", file.category.title),
            ("Extension", file.fileExtension.map { ".\($0)" } ?? "None"),
            ("Modified", file.modifiedAt?.formatted(date: .abbreviated, time: .omitted) ?? "Unknown")
        ])
        InspectorField(title: "Path", value: file.path)
        InspectorField(title: "Folder", value: file.folderPath)
    }
}

private struct CategoryInspectorSection: View {
    var category: VisualizationFileCategory
    var files: [FileItem]

    var body: some View {
        InspectorHeader(systemImage: category.systemImage, title: category.title, subtitle: "File category")
        InspectorMetricGrid(metrics: [
            ("Files", files.count.formatted()),
            ("Total", DiskSizeFormatter.string(from: files.reduce(0) { $0 + $1.sizeBytes })),
            ("Largest", DiskSizeFormatter.string(from: files.map(\.sizeBytes).max() ?? 0)),
            ("Extensions", Set(files.compactMap(\.fileExtension)).count.formatted())
        ])
    }
}

private struct ExtensionInspectorSection: View {
    var fileExtension: String
    var files: [FileItem]

    var body: some View {
        InspectorHeader(systemImage: "doc", title: ".\(fileExtension)", subtitle: "File extension")
        InspectorMetricGrid(metrics: [
            ("Files", files.count.formatted()),
            ("Total", DiskSizeFormatter.string(from: files.reduce(0) { $0 + $1.sizeBytes })),
            ("Largest", DiskSizeFormatter.string(from: files.map(\.sizeBytes).max() ?? 0)),
            ("Kinds", Set(files.map(\.kindDescription)).count.formatted())
        ])
    }
}

private struct DuplicateInspectorSection: View {
    var group: DuplicateCandidateGroup

    var body: some View {
        InspectorHeader(systemImage: "doc.on.doc", title: group.representativeName, subtitle: "Duplicate candidate")
        InspectorMetricGrid(metrics: [
            ("Copies", group.files.count.formatted()),
            ("Each", DiskSizeFormatter.string(from: group.sizePerFile)),
            ("Total", DiskSizeFormatter.string(from: group.totalBytes)),
            ("Reclaimable", DiskSizeFormatter.string(from: group.reclaimableBytes))
        ])

        VStack(alignment: .leading, spacing: 8) {
            Text("Locations")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            ForEach(group.files) { file in
                Text(file.path)
                    .font(.caption)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 6))
            }
        }
    }
}

private struct InspectorHeader: View {
    var systemImage: String
    var title: String
    var subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: systemImage)
                .font(.title)
                .foregroundStyle(Color.accentColor)
            Text(title)
                .font(.title3.weight(.semibold))
                .lineLimit(2)
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(3)
                .truncationMode(.middle)
        }
    }
}

private struct RevealButton: View {
    var path: String
    var revealPathAction: ((String) -> Void)?

    var body: some View {
        Button {
            revealPathAction?(path)
        } label: {
            Label("Reveal in Finder", systemImage: "arrow.up.forward.square")
        }
        .disabled(revealPathAction == nil)
    }
}

private struct InspectorMetricGrid: View {
    var metrics: [(String, String)]

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 8) {
            ForEach(metrics, id: \.0) { metric in
                VStack(alignment: .leading, spacing: 3) {
                    Text(metric.0)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(metric.1)
                        .font(.callout.weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 6))
            }
        }
    }
}

private struct InspectorField: View {
    var title: String
    var value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.callout)
                .textSelection(.enabled)
                .lineLimit(4)
                .truncationMode(.middle)
        }
    }
}

private struct InspectorPlaceholder: View {
    var title: String
    var systemImage: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text(title)
                .font(.headline)
        }
        .frame(maxWidth: .infinity, minHeight: 220)
    }
}
