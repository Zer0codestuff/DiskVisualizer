import SwiftUI

struct DiskOverviewDashboardView: View {
    var snapshot: DiskVisualizationSnapshot
    var selectedFolder: FolderNode
    var filters: DiskVisualizationFilters
    @Binding var selection: DiskVisualizationSelection
    @Binding var selectedFolderID: FolderNode.ID?

    private var filteredFiles: [FileItem] {
        snapshot.filteredFiles(using: filters, in: selectedFolder)
            .sorted { lhs, rhs in
                if lhs.sizeBytes == rhs.sizeBytes {
                    return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
                }
                return lhs.sizeBytes > rhs.sizeBytes
            }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header

            LazyVGrid(columns: summaryColumns, alignment: .leading, spacing: 12) {
                SummaryMetricCard(
                    title: "Selected Folder",
                    value: DiskSizeFormatter.string(from: selectedFolder.sizeBytes),
                    detail: "\(selectedFolder.fileCount.formatted()) files in \(selectedFolder.folderCount.formatted()) folders",
                    systemImage: "folder"
                )

                SummaryMetricCard(
                    title: "Largest File",
                    value: DiskSizeFormatter.string(from: filteredFiles.first?.sizeBytes ?? 0),
                    detail: filteredFiles.first?.name ?? "No matching files",
                    systemImage: "doc"
                )

                SummaryMetricCard(
                    title: "Potential Duplicates",
                    value: DiskSizeFormatter.string(from: snapshot.reclaimableDuplicateBytes),
                    detail: "\(snapshot.duplicateGroups.count.formatted()) candidate groups",
                    systemImage: "doc.on.doc"
                )

                SummaryMetricCard(
                    title: "Last Scan",
                    value: snapshot.scannedAt.formatted(date: .abbreviated, time: .shortened),
                    detail: snapshot.volumeName,
                    systemImage: "clock.arrow.circlepath"
                )
            }

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    treemap
                        .frame(minWidth: 360, minHeight: 360)

                    breakdownCharts
                        .frame(width: 320)
                }

                VStack(alignment: .leading, spacing: 16) {
                    treemap
                        .frame(minHeight: 320)
                    breakdownCharts
                }
            }

            LargestFilesTable(
                files: Array(filteredFiles.prefix(80)),
                selection: $selection,
                title: filters.query.isEmpty ? "Largest Files" : "Matching Large Files"
            )

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    lowerPanels
                }

                VStack(alignment: .leading, spacing: 16) {
                    lowerPanels
                }
            }
        }
    }

    private var treemap: some View {
        DiskTreemapView(
            folder: selectedFolder,
            files: filteredFiles,
            selection: $selection,
            selectedFolderID: $selectedFolderID
        )
    }

    private var breakdownCharts: some View {
        VStack(spacing: 16) {
            CategoryBreakdownChart(
                segments: snapshot.categoryBreakdown,
                totalBytes: max(snapshot.categoryBreakdown.reduce(0) { $0 + $1.sizeBytes }, 1),
                selection: $selection
            )

            ExtensionBreakdownChart(
                segments: snapshot.extensionBreakdown,
                selection: $selection
            )
        }
    }

    @ViewBuilder
    private var lowerPanels: some View {
        RecentlyModifiedLargeFilesView(
            files: snapshot.recentlyModifiedLargeFiles.filter(filters.matches),
            selection: $selection
        )

        DuplicateCandidatesView(
            groups: snapshot.duplicateGroups,
            selection: $selection
        )
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                Text(selectedFolder.displayName)
                    .font(.title.weight(.semibold))
                    .lineLimit(1)

                Text(selectedFolder.path)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer()

            if !filters.query.isEmpty || filters.minimumSize != .all || filters.modifiedWindow != .any {
                Text("\(filteredFiles.count.formatted()) matches")
                    .font(.callout.weight(.medium))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(.quaternary, in: Capsule())
            }
        }
    }

    private var summaryColumns: [GridItem] {
        [
            GridItem(.adaptive(minimum: 160), spacing: 12)
        ]
    }
}

private struct SummaryMetricCard: View {
    var title: String
    var value: String
    var detail: String
    var systemImage: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(title, systemImage: systemImage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
            }

            Text(value)
                .font(.title2.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(.separator.opacity(0.35))
        }
    }
}
