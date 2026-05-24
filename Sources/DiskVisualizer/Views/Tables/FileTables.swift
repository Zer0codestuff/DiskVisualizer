import SwiftUI

struct LargestFilesTable: View {
    var files: [FileItem]
    @Binding var selection: DiskVisualizationSelection
    var title: String

    @State private var sortOrder = [KeyPathComparator(\FileItem.sizeBytes, order: .reverse)]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(title, systemImage: "list.bullet.rectangle")
                    .font(.headline)
                Spacer()
                Text("\(files.count.formatted()) files")
                    .foregroundStyle(.secondary)
            }

            if files.isEmpty {
                DiskInlineEmptyView(
                    title: "No Matching Files",
                    message: "Try relaxing the size, date, category, or search filters.",
                    systemImage: "magnifyingglass"
                )
                .frame(height: 180)
            } else {
                Table(sortedFiles, selection: fileSelection, sortOrder: $sortOrder) {
                    TableColumn("Name", value: \.name) { file in
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(file.name)
                                    .lineLimit(1)
                                Text(file.folderPath)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                        } icon: {
                            Image(systemName: file.category.systemImage)
                                .foregroundStyle(file.category.tint)
                        }
                    }

                    TableColumn("Size", value: \.sizeBytes) { file in
                        Text(DiskSizeFormatter.string(from: file.sizeBytes))
                            .monospacedDigit()
                    }
                    .width(min: 90, ideal: 110)

                    TableColumn("Type", value: \.categoryTitle) { file in
                        Text(file.category.title)
                            .foregroundStyle(.secondary)
                    }
                    .width(min: 90, ideal: 110)

                    TableColumn("Modified", value: \.modifiedSortValue) { file in
                        Text(file.modifiedAt?.formatted(date: .abbreviated, time: .omitted) ?? "Unknown")
                            .foregroundStyle(.secondary)
                    }
                    .width(min: 90, ideal: 120)
                }
                .frame(minHeight: 260)
            }
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(.separator.opacity(0.35))
        }
    }

    private var sortedFiles: [FileItem] {
        files.sorted(using: sortOrder)
    }

    private var fileSelection: Binding<FileItem.ID?> {
        Binding(
            get: {
                if case let .file(fileID) = selection {
                    return fileID
                }
                return nil
            },
            set: { newValue in
                if let newValue {
                    selection = .file(newValue)
                }
            }
        )
    }
}

struct RecentlyModifiedLargeFilesView: View {
    var files: [FileItem]
    @Binding var selection: DiskVisualizationSelection

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Recently Modified Large Files", systemImage: "clock")
                .font(.headline)

            if files.isEmpty {
                DiskInlineEmptyView(
                    title: "Nothing Recent",
                    message: "No large files match the current filters.",
                    systemImage: "clock.badge.questionmark"
                )
                .frame(height: 260)
            } else {
                VStack(spacing: 0) {
                    ForEach(files.prefix(8)) { file in
                        Button {
                            selection = .file(file.id)
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: file.category.systemImage)
                                    .foregroundStyle(file.category.tint)
                                    .frame(width: 18)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(file.name)
                                        .lineLimit(1)
                                    Text(file.modifiedAt?.formatted(date: .abbreviated, time: .shortened) ?? "Unknown date")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                Text(DiskSizeFormatter.string(from: file.sizeBytes))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 8)
                        }
                        .buttonStyle(.plain)

                        if file.id != files.prefix(8).last?.id {
                            Divider()
                        }
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(.separator.opacity(0.35))
        }
    }
}

struct DuplicateCandidatesView: View {
    var groups: [DuplicateCandidateGroup]
    @Binding var selection: DiskVisualizationSelection

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Duplicate Candidates", systemImage: "doc.on.doc")
                    .font(.headline)
                Spacer()
                Text(DiskSizeFormatter.string(from: groups.reduce(0) { $0 + $1.reclaimableBytes }))
                    .foregroundStyle(.secondary)
            }

            if groups.isEmpty {
                DiskInlineEmptyView(
                    title: "No Candidates",
                    message: "Duplicate analysis has not found matching file groups.",
                    systemImage: "checkmark.seal"
                )
                .frame(height: 260)
            } else {
                VStack(spacing: 8) {
                    ForEach(groups.prefix(6)) { group in
                        Button {
                            selection = .duplicates(group.id)
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(group.representativeName)
                                        .font(.callout.weight(.semibold))
                                        .lineLimit(1)
                                    Spacer()
                                    Text(DiskSizeFormatter.string(from: group.reclaimableBytes))
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }

                                HStack {
                                    Label("\(group.files.count) copies", systemImage: "number")
                                    Label(DiskSizeFormatter.string(from: group.sizePerFile), systemImage: "externaldrive")
                                    Spacer()
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)

                                Text(group.files.map(\.folderPath).prefix(2).joined(separator: " / "))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            .padding(10)
                            .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 7))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(.separator.opacity(0.35))
        }
    }
}
