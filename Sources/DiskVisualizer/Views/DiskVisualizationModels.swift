import DiskVisualizerCore
import Foundation
import SwiftUI

/// Integration contract for Store/Core owners:
/// Convert scanner results into `DiskVisualizationSnapshot`, then pass the load
/// state into `ContentView(loadState:)`. Views intentionally depend only on the
/// value types below until DiskVisualizerCore APIs stabilize.
enum DiskVisualizationLoadState: Equatable {
    case idle
    case loading(String = "Scanning disk...")
    case loaded(DiskVisualizationSnapshot)
    case empty(DiskEmptyState)
    case failed(DiskVisualizerViewError)
}

struct DiskVisualizerViewError: Error, Identifiable, Equatable {
    let id = UUID()
    var title: String
    var message: String
    var recoverySuggestion: String?

    static func permissionDenied(path: String) -> DiskVisualizerViewError {
        DiskVisualizerViewError(
            title: "Access Needed",
            message: "DiskVisualizer could not read \(path).",
            recoverySuggestion: "Grant Full Disk Access in System Settings, then scan again."
        )
    }
}

struct DiskEmptyState: Equatable {
    var title: String
    var message: String
    var systemImage: String

    static let noScan = DiskEmptyState(
        title: "No Scan Yet",
        message: "Choose a folder or volume to inspect disk usage.",
        systemImage: "internaldrive"
    )
}

struct DiskVisualizationSnapshot: Identifiable, Equatable {
    var id: String { root.id }
    var volumeName: String
    var scannedAt: Date
    var capacityBytes: Int64?
    var usedBytes: Int64
    var freeBytes: Int64?
    var root: FolderNode
    var largestFiles: [FileItem]
    var recentlyModifiedLargeFiles: [FileItem]
    var duplicateGroups: [DuplicateCandidateGroup]
    var categoryBreakdown: [UsageBreakdownSegment]
    var extensionBreakdown: [ExtensionBreakdownSegment]

    var fileCount: Int {
        root.fileCount
    }

    var folderCount: Int {
        root.folderCount
    }

    var reclaimableDuplicateBytes: Int64 {
        duplicateGroups.reduce(0) { $0 + $1.reclaimableBytes }
    }
}

struct FolderNode: Identifiable, Hashable {
    var id: String { path }
    var name: String
    var path: String
    var sizeBytes: Int64
    var fileCount: Int
    var folderCount: Int
    var modifiedAt: Date?
    var children: [FolderNode]
    var files: [FileItem]

    var displayName: String {
        name.isEmpty ? path : name
    }

    var sortedChildren: [FolderNode] {
        children.sorted { lhs, rhs in
            if lhs.sizeBytes == rhs.sizeBytes {
                return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
            }
            return lhs.sizeBytes > rhs.sizeBytes
        }
    }

    var flattenedFiles: [FileItem] {
        files + children.flatMap(\.flattenedFiles)
    }

    func folder(withID id: String) -> FolderNode? {
        if self.id == id { return self }

        for child in children {
            if let match = child.folder(withID: id) {
                return match
            }
        }

        return nil
    }

    func file(withID id: String) -> FileItem? {
        if let directMatch = files.first(where: { $0.id == id }) {
            return directMatch
        }

        for child in children {
            if let match = child.file(withID: id) {
                return match
            }
        }

        return nil
    }

    func ancestry(forFolderID id: String) -> [FolderNode]? {
        if self.id == id { return [self] }

        for child in children {
            if let childPath = child.ancestry(forFolderID: id) {
                return [self] + childPath
            }
        }

        return nil
    }
}

struct FileItem: Identifiable, Hashable {
    var id: String { path }
    var name: String
    var path: String
    var folderPath: String
    var sizeBytes: Int64
    var modifiedAt: Date?
    var category: VisualizationFileCategory
    var fileExtension: String?
    var kindDescription: String

    var categoryTitle: String {
        category.title
    }

    var modifiedSortValue: Date {
        modifiedAt ?? .distantPast
    }
}

enum VisualizationFileCategory: String, CaseIterable, Identifiable, Hashable {
    case applications
    case documents
    case media
    case archives
    case developer
    case system
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .applications: "Applications"
        case .documents: "Documents"
        case .media: "Media"
        case .archives: "Archives"
        case .developer: "Developer"
        case .system: "System"
        case .other: "Other"
        }
    }

    var systemImage: String {
        switch self {
        case .applications: "app.dashed"
        case .documents: "doc.text"
        case .media: "photo.on.rectangle"
        case .archives: "archivebox"
        case .developer: "curlybraces"
        case .system: "gearshape.2"
        case .other: "questionmark.folder"
        }
    }

    var tint: Color {
        switch self {
        case .applications: .blue
        case .documents: .indigo
        case .media: .pink
        case .archives: .orange
        case .developer: .green
        case .system: .gray
        case .other: .secondary
        }
    }
}

struct UsageBreakdownSegment: Identifiable, Hashable {
    var id: VisualizationFileCategory { category }
    var category: VisualizationFileCategory
    var sizeBytes: Int64
    var fileCount: Int
}

struct ExtensionBreakdownSegment: Identifiable, Hashable {
    var id: String { fileExtension }
    var fileExtension: String
    var sizeBytes: Int64
    var fileCount: Int
    var category: VisualizationFileCategory
}

struct DuplicateCandidateGroup: Identifiable, Hashable {
    var id = UUID()
    var fingerprint: String
    var files: [FileItem]

    var representativeName: String {
        files.first?.name ?? "Duplicate group"
    }

    var sizePerFile: Int64 {
        files.first?.sizeBytes ?? 0
    }

    var totalBytes: Int64 {
        files.reduce(0) { $0 + $1.sizeBytes }
    }

    var reclaimableBytes: Int64 {
        guard files.count > 1 else { return 0 }
        return Int64(files.count - 1) * sizePerFile
    }
}

struct DiskVisualizationFilters: Equatable {
    var query = ""
    var enabledCategories = Set(VisualizationFileCategory.allCases)
    var minimumSize = MinimumFileSize.all
    var modifiedWindow = ModifiedWindow.any
    var includePackages = true

    func matches(_ file: FileItem) -> Bool {
        guard enabledCategories.contains(file.category) else { return false }
        guard file.sizeBytes >= minimumSize.thresholdBytes else { return false }

        if let since = modifiedWindow.sinceDate, let modifiedAt = file.modifiedAt, modifiedAt < since {
            return false
        }

        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuery.isEmpty else { return true }

        return file.name.localizedCaseInsensitiveContains(trimmedQuery)
            || file.path.localizedCaseInsensitiveContains(trimmedQuery)
            || (file.fileExtension?.localizedCaseInsensitiveContains(trimmedQuery) ?? false)
            || file.kindDescription.localizedCaseInsensitiveContains(trimmedQuery)
    }
}

enum MinimumFileSize: String, CaseIterable, Identifiable {
    case all
    case over100MB
    case over1GB
    case over10GB

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: "All Sizes"
        case .over100MB: "> 100 MB"
        case .over1GB: "> 1 GB"
        case .over10GB: "> 10 GB"
        }
    }

    var thresholdBytes: Int64 {
        switch self {
        case .all: 0
        case .over100MB: 100 * 1_000_000
        case .over1GB: 1_000_000_000
        case .over10GB: 10 * 1_000_000_000
        }
    }
}

enum ModifiedWindow: String, CaseIterable, Identifiable {
    case any
    case last24Hours
    case last7Days
    case last30Days
    case lastYear

    var id: String { rawValue }

    var title: String {
        switch self {
        case .any: "Any Time"
        case .last24Hours: "24 Hours"
        case .last7Days: "7 Days"
        case .last30Days: "30 Days"
        case .lastYear: "1 Year"
        }
    }

    var sinceDate: Date? {
        let now = Date()
        switch self {
        case .any:
            return nil
        case .last24Hours:
            return Calendar.current.date(byAdding: .day, value: -1, to: now)
        case .last7Days:
            return Calendar.current.date(byAdding: .day, value: -7, to: now)
        case .last30Days:
            return Calendar.current.date(byAdding: .day, value: -30, to: now)
        case .lastYear:
            return Calendar.current.date(byAdding: .year, value: -1, to: now)
        }
    }
}

enum DiskVisualizationSelection: Hashable {
    case overview
    case folder(String)
    case file(String)
    case category(VisualizationFileCategory)
    case fileExtension(String)
    case duplicates(UUID)
}

extension DiskVisualizationSnapshot {
    func folder(for selection: DiskVisualizationSelection?) -> FolderNode {
        if case let .folder(folderID) = selection, let folder = root.folder(withID: folderID) {
            return folder
        }

        return root
    }

    func selectedFile(for selection: DiskVisualizationSelection?) -> FileItem? {
        if case let .file(fileID) = selection {
            return root.file(withID: fileID)
        }

        return nil
    }

    func duplicateGroup(for selection: DiskVisualizationSelection?) -> DuplicateCandidateGroup? {
        if case let .duplicates(groupID) = selection {
            return duplicateGroups.first(where: { $0.id == groupID })
        }

        return nil
    }

    func filteredFiles(using filters: DiskVisualizationFilters, in folder: FolderNode? = nil) -> [FileItem] {
        (folder ?? root).flattenedFiles.filter(filters.matches)
    }
}

enum DiskSizeFormatter {
    private static let formatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB, .useTB]
        formatter.countStyle = .file
        formatter.includesActualByteCount = false
        return formatter
    }()

    static func string(from bytes: Int64) -> String {
        formatter.string(fromByteCount: bytes)
    }

    static func percentage(_ value: Int64, of total: Int64) -> String {
        guard total > 0 else { return "0%" }
        return value.formatted(.percent.precision(.fractionLength(0...1)).scale(1.0 / Double(total)))
    }
}

extension DiskVisualizationSnapshot {
    init(
        result: DiskVisualizerCore.ScanResult,
        duplicateGroups coreDuplicateGroups: [DiskVisualizerCore.DuplicateCandidateGroup],
        volumeName: String?,
        capacityBytes: Int64?,
        freeBytes: Int64?
    ) {
        let rootFolder = FolderNode(item: result.root)
        let allFiles = rootFolder.flattenedFiles
        let categoryBreakdown = Dictionary(grouping: allFiles, by: \.category)
            .map { category, files in
                UsageBreakdownSegment(
                    category: category,
                    sizeBytes: files.reduce(0) { $0 + $1.sizeBytes },
                    fileCount: files.count
                )
            }
            .sorted {
                if $0.sizeBytes == $1.sizeBytes {
                    return $0.category.title < $1.category.title
                }
                return $0.sizeBytes > $1.sizeBytes
            }
        let extensionBreakdown = Dictionary(grouping: allFiles) { file in
            file.fileExtension?.isEmpty == false ? file.fileExtension! : "none"
        }
        .map { fileExtension, files in
            ExtensionBreakdownSegment(
                fileExtension: fileExtension,
                sizeBytes: files.reduce(0) { $0 + $1.sizeBytes },
                fileCount: files.count,
                category: files.first?.category ?? .other
            )
        }
        .sorted {
            if $0.sizeBytes == $1.sizeBytes {
                return $0.fileExtension < $1.fileExtension
            }
            return $0.sizeBytes > $1.sizeBytes
        }

        self.init(
            volumeName: volumeName ?? result.root.name,
            scannedAt: result.completedAt,
            capacityBytes: capacityBytes,
            usedBytes: result.totalBytes,
            freeBytes: freeBytes,
            root: rootFolder,
            largestFiles: Array(allFiles.sorted { $0.sizeBytes > $1.sizeBytes }.prefix(100)),
            recentlyModifiedLargeFiles: Array(
                allFiles
                    .filter { $0.modifiedAt != nil }
                    .sorted {
                        if $0.modifiedSortValue == $1.modifiedSortValue {
                            return $0.sizeBytes > $1.sizeBytes
                        }
                        return $0.modifiedSortValue > $1.modifiedSortValue
                    }
                    .prefix(100)
            ),
            duplicateGroups: coreDuplicateGroups.map(DuplicateCandidateGroup.init(coreGroup:)),
            categoryBreakdown: categoryBreakdown,
            extensionBreakdown: Array(extensionBreakdown.prefix(40))
        )
    }
}

private extension FolderNode {
    init(item: DiskVisualizerCore.DiskItem) {
        let childFolders = item.children
            .filter { $0.kind == .directory || $0.kind == .package }
            .map(FolderNode.init(item:))
        let directFiles = item.children
            .filter { $0.kind == .file || $0.kind == .symlink || $0.kind == .inaccessible }
            .map(FileItem.init(item:))
        let flattened = item.flattened()

        self.init(
            name: item.name,
            path: item.path,
            sizeBytes: item.byteCount,
            fileCount: item.flattenedFiles(includePackages: false).count,
            folderCount: max(0, flattened.filter { $0.kind == .directory || $0.kind == .package }.count - 1),
            modifiedAt: item.modifiedAt,
            children: childFolders,
            files: directFiles
        )
    }
}

private extension FileItem {
    init(item: DiskVisualizerCore.DiskItem) {
        self.init(
            name: item.name,
            path: item.path,
            folderPath: item.url.deletingLastPathComponent().path,
            sizeBytes: item.byteCount,
            modifiedAt: item.modifiedAt,
            category: VisualizationFileCategory(coreCategory: DiskVisualizerCore.FileCategory.category(for: item)),
            fileExtension: item.fileExtension.isEmpty ? nil : item.fileExtension,
            kindDescription: item.localizedTypeDescription ?? item.kind.displayName
        )
    }
}

private extension DuplicateCandidateGroup {
    init(coreGroup: DiskVisualizerCore.DuplicateCandidateGroup) {
        self.init(
            fingerprint: coreGroup.id,
            files: coreGroup.files.map(FileItem.init(item:))
        )
    }
}

private extension VisualizationFileCategory {
    init(coreCategory: DiskVisualizerCore.FileCategory) {
        switch coreCategory {
        case .applications:
            self = .applications
        case .archives:
            self = .archives
        case .audio, .images, .video:
            self = .media
        case .code:
            self = .developer
        case .documents:
            self = .documents
        case .packages, .system:
            self = .system
        case .other:
            self = .other
        }
    }
}

private extension DiskVisualizerCore.DiskItemKind {
    var displayName: String {
        switch self {
        case .file:
            return "File"
        case .directory:
            return "Folder"
        case .package:
            return "Package"
        case .symlink:
            return "Symbolic Link"
        case .inaccessible:
            return "Inaccessible"
        }
    }
}

extension DiskVisualizationSnapshot {
    static var preview: DiskVisualizationSnapshot {
        let now = Date()

        let xcodeCache = FileItem(
            name: "DerivedData-index.noindex",
            path: "/Users/gabriele/Library/Developer/Xcode/DerivedData-index.noindex",
            folderPath: "/Users/gabriele/Library/Developer/Xcode",
            sizeBytes: 14_200_000_000,
            modifiedAt: Calendar.current.date(byAdding: .hour, value: -4, to: now),
            category: .developer,
            fileExtension: "noindex",
            kindDescription: "Xcode cache"
        )
        let video = FileItem(
            name: "Client Demo Final.mov",
            path: "/Users/gabriele/Movies/Client Demo Final.mov",
            folderPath: "/Users/gabriele/Movies",
            sizeBytes: 8_600_000_000,
            modifiedAt: Calendar.current.date(byAdding: .day, value: -2, to: now),
            category: .media,
            fileExtension: "mov",
            kindDescription: "QuickTime movie"
        )
        let archive = FileItem(
            name: "project-backup.zip",
            path: "/Users/gabriele/Downloads/project-backup.zip",
            folderPath: "/Users/gabriele/Downloads",
            sizeBytes: 4_100_000_000,
            modifiedAt: Calendar.current.date(byAdding: .day, value: -11, to: now),
            category: .archives,
            fileExtension: "zip",
            kindDescription: "Archive"
        )
        let app = FileItem(
            name: "Design Suite.app",
            path: "/Applications/Design Suite.app",
            folderPath: "/Applications",
            sizeBytes: 12_500_000_000,
            modifiedAt: Calendar.current.date(byAdding: .month, value: -3, to: now),
            category: .applications,
            fileExtension: "app",
            kindDescription: "Application bundle"
        )
        let pdf = FileItem(
            name: "Research Notes.pdf",
            path: "/Users/gabriele/Documents/Research Notes.pdf",
            folderPath: "/Users/gabriele/Documents",
            sizeBytes: 780_000_000,
            modifiedAt: Calendar.current.date(byAdding: .day, value: -6, to: now),
            category: .documents,
            fileExtension: "pdf",
            kindDescription: "PDF document"
        )
        let duplicateA = FileItem(
            name: "dataset-copy.parquet",
            path: "/Users/gabriele/Documents/Data/dataset-copy.parquet",
            folderPath: "/Users/gabriele/Documents/Data",
            sizeBytes: 2_400_000_000,
            modifiedAt: Calendar.current.date(byAdding: .day, value: -20, to: now),
            category: .developer,
            fileExtension: "parquet",
            kindDescription: "Parquet data"
        )
        let duplicateB = FileItem(
            name: "dataset-copy.parquet",
            path: "/Users/gabriele/Downloads/dataset-copy.parquet",
            folderPath: "/Users/gabriele/Downloads",
            sizeBytes: 2_400_000_000,
            modifiedAt: Calendar.current.date(byAdding: .day, value: -18, to: now),
            category: .developer,
            fileExtension: "parquet",
            kindDescription: "Parquet data"
        )

        let applications = FolderNode(
            name: "Applications",
            path: "/Applications",
            sizeBytes: 26_000_000_000,
            fileCount: 48,
            folderCount: 18,
            modifiedAt: Calendar.current.date(byAdding: .month, value: -1, to: now),
            children: [],
            files: [app]
        )
        let developer = FolderNode(
            name: "Developer",
            path: "/Users/gabriele/Library/Developer",
            sizeBytes: 31_000_000_000,
            fileCount: 62_000,
            folderCount: 980,
            modifiedAt: Calendar.current.date(byAdding: .hour, value: -3, to: now),
            children: [
                FolderNode(
                    name: "Xcode",
                    path: "/Users/gabriele/Library/Developer/Xcode",
                    sizeBytes: 17_000_000_000,
                    fileCount: 28_000,
                    folderCount: 420,
                    modifiedAt: Calendar.current.date(byAdding: .hour, value: -4, to: now),
                    children: [],
                    files: [xcodeCache]
                )
            ],
            files: [duplicateA]
        )
        let user = FolderNode(
            name: "gabriele",
            path: "/Users/gabriele",
            sizeBytes: 71_000_000_000,
            fileCount: 126_000,
            folderCount: 5_400,
            modifiedAt: now,
            children: [
                FolderNode(
                    name: "Movies",
                    path: "/Users/gabriele/Movies",
                    sizeBytes: 18_000_000_000,
                    fileCount: 320,
                    folderCount: 22,
                    modifiedAt: Calendar.current.date(byAdding: .day, value: -2, to: now),
                    children: [],
                    files: [video]
                ),
                FolderNode(
                    name: "Documents",
                    path: "/Users/gabriele/Documents",
                    sizeBytes: 15_000_000_000,
                    fileCount: 22_300,
                    folderCount: 680,
                    modifiedAt: Calendar.current.date(byAdding: .day, value: -1, to: now),
                    children: [],
                    files: [pdf, duplicateA]
                ),
                FolderNode(
                    name: "Downloads",
                    path: "/Users/gabriele/Downloads",
                    sizeBytes: 11_000_000_000,
                    fileCount: 5_400,
                    folderCount: 260,
                    modifiedAt: Calendar.current.date(byAdding: .hour, value: -9, to: now),
                    children: [],
                    files: [archive, duplicateB]
                )
            ],
            files: []
        )
        let root = FolderNode(
            name: "Macintosh HD",
            path: "/",
            sizeBytes: 128_000_000_000,
            fileCount: 236_000,
            folderCount: 9_800,
            modifiedAt: now,
            children: [user, developer, applications],
            files: []
        )
        let largestFiles = [xcodeCache, app, video, archive, duplicateA, duplicateB, pdf]
        let categoryBreakdown = Dictionary(grouping: largestFiles, by: \.category)
            .map { category, files in
                UsageBreakdownSegment(
                    category: category,
                    sizeBytes: files.reduce(0) { $0 + $1.sizeBytes },
                    fileCount: files.count
                )
            }
            .sorted { $0.sizeBytes > $1.sizeBytes }
        let extensionBreakdown = Dictionary(grouping: largestFiles, by: { $0.fileExtension ?? "none" })
            .map { fileExtension, files in
                ExtensionBreakdownSegment(
                    fileExtension: fileExtension,
                    sizeBytes: files.reduce(0) { $0 + $1.sizeBytes },
                    fileCount: files.count,
                    category: files.first?.category ?? .other
                )
            }
            .sorted { $0.sizeBytes > $1.sizeBytes }

        return DiskVisualizationSnapshot(
            volumeName: "Macintosh HD",
            scannedAt: now,
            capacityBytes: 512_000_000_000,
            usedBytes: root.sizeBytes,
            freeBytes: 384_000_000_000,
            root: root,
            largestFiles: largestFiles,
            recentlyModifiedLargeFiles: [xcodeCache, video, pdf],
            duplicateGroups: [
                DuplicateCandidateGroup(fingerprint: "preview-parquet-copy", files: [duplicateA, duplicateB])
            ],
            categoryBreakdown: categoryBreakdown,
            extensionBreakdown: extensionBreakdown
        )
    }
}
