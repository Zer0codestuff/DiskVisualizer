import SwiftUI

struct DiskTreemapView: View {
    var folder: FolderNode
    var files: [FileItem]
    @Binding var selection: DiskVisualizationSelection
    @Binding var selectedFolderID: FolderNode.ID?

    private var items: [TreemapItem] {
        let folderItems = folder.sortedChildren.prefix(16).map {
            TreemapItem(
                id: $0.id,
                title: $0.displayName,
                subtitle: "\($0.fileCount.formatted()) files",
                sizeBytes: $0.sizeBytes,
                category: .other,
                selection: .folder($0.id),
                isFolder: true
            )
        }
        let fileItems = files.prefix(16).map {
            TreemapItem(
                id: $0.id,
                title: $0.name,
                subtitle: $0.fileExtension?.uppercased() ?? $0.kindDescription,
                sizeBytes: $0.sizeBytes,
                category: $0.category,
                selection: .file($0.id),
                isFolder: false
            )
        }

        return Array(folderItems + fileItems)
            .filter { $0.sizeBytes > 0 }
            .sorted { $0.sizeBytes > $1.sizeBytes }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Treemap", systemImage: "square.grid.3x3")
                    .font(.headline)
                Spacer()
                Text(DiskSizeFormatter.string(from: folder.sizeBytes))
                    .foregroundStyle(.secondary)
            }

            GeometryReader { proxy in
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(.quaternary.opacity(0.35))

                    if items.isEmpty {
                        DiskInlineEmptyView(
                            title: "No Files",
                            message: "No matching files or folders in this selection.",
                            systemImage: "folder"
                        )
                    } else {
                        let rects = TreemapLayout.layout(items: items, in: CGRect(origin: .zero, size: proxy.size))
                        ForEach(rects) { rect in
                            TreemapTile(rect: rect) {
                                selection = rect.item.selection
                                if case let .folder(folderID) = rect.item.selection {
                                    selectedFolderID = folderID
                                }
                            }
                        }
                    }
                }
            }
            .frame(minHeight: 320)
        }
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(.separator.opacity(0.35))
        }
    }
}

private struct TreemapTile: View {
    var rect: TreemapRect
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Image(systemName: rect.item.isFolder ? "folder.fill" : rect.item.category.systemImage)
                        .font(.caption)
                    Text(rect.item.title)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                }

                Text(DiskSizeFormatter.string(from: rect.item.sizeBytes))
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)

                if rect.frame.height > 72 {
                    Text(rect.item.subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)
            }
            .padding(8)
            .frame(width: rect.frame.width, height: rect.frame.height, alignment: .topLeading)
            .background(tileColor.opacity(rect.item.isFolder ? 0.28 : 0.36), in: RoundedRectangle(cornerRadius: 6))
            .overlay(alignment: .bottomTrailing) {
                Text(rect.percentLabel)
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .padding(6)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(tileColor.opacity(0.4))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .position(x: rect.frame.midX, y: rect.frame.midY)
    }

    private var tileColor: Color {
        rect.item.isFolder ? .accentColor : rect.item.category.tint
    }
}

private struct TreemapItem: Identifiable {
    var id: String
    var title: String
    var subtitle: String
    var sizeBytes: Int64
    var category: VisualizationFileCategory
    var selection: DiskVisualizationSelection
    var isFolder: Bool
}

private struct TreemapRect: Identifiable {
    var id: String { item.id }
    var item: TreemapItem
    var frame: CGRect
    var percentage: Double

    var percentLabel: String {
        percentage.formatted(.percent.precision(.fractionLength(0)))
    }
}

private enum TreemapLayout {
    static func layout(items: [TreemapItem], in rect: CGRect) -> [TreemapRect] {
        let insetRect = rect.insetBy(dx: 4, dy: 4)
        let total = max(items.reduce(Int64(0)) { $0 + $1.sizeBytes }, 1)

        return slice(items: Array(items.prefix(28)), total: total, rect: insetRect, depth: 0)
    }

    private static func slice(items: [TreemapItem], total: Int64, rect: CGRect, depth: Int) -> [TreemapRect] {
        guard !items.isEmpty, rect.width > 18, rect.height > 18 else { return [] }
        guard items.count > 1 else {
            let item = items[0]
            return [
                TreemapRect(
                    item: item,
                    frame: rect.insetBy(dx: 2, dy: 2),
                    percentage: Double(item.sizeBytes) / Double(total)
                )
            ]
        }

        let sum = max(items.reduce(Int64(0)) { $0 + $1.sizeBytes }, 1)
        let target = sum / 2
        var running: Int64 = 0
        var splitIndex = 0

        for (index, item) in items.enumerated() {
            if running >= target, index > 0 {
                splitIndex = index
                break
            }
            running += item.sizeBytes
            splitIndex = index + 1
        }

        splitIndex = min(max(splitIndex, 1), items.count - 1)

        let first = Array(items[..<splitIndex])
        let second = Array(items[splitIndex...])
        let firstSum = max(first.reduce(Int64(0)) { $0 + $1.sizeBytes }, 1)
        let ratio = Double(firstSum) / Double(sum)
        let isHorizontal = rect.width >= rect.height

        if isHorizontal {
            let firstWidth = rect.width * ratio
            let firstRect = CGRect(x: rect.minX, y: rect.minY, width: firstWidth, height: rect.height)
            let secondRect = CGRect(x: rect.minX + firstWidth, y: rect.minY, width: rect.width - firstWidth, height: rect.height)
            return slice(items: first, total: total, rect: firstRect, depth: depth + 1)
                + slice(items: second, total: total, rect: secondRect, depth: depth + 1)
        } else {
            let firstHeight = rect.height * ratio
            let firstRect = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: firstHeight)
            let secondRect = CGRect(x: rect.minX, y: rect.minY + firstHeight, width: rect.width, height: rect.height - firstHeight)
            return slice(items: first, total: total, rect: firstRect, depth: depth + 1)
                + slice(items: second, total: total, rect: secondRect, depth: depth + 1)
        }
    }
}
