import Foundation

public struct BreakdownEntry: Identifiable, Hashable, Codable, Sendable {
    public var id: String { label }
    public var label: String
    public var byteCount: Int64
    public var itemCount: Int

    public init(label: String, byteCount: Int64, itemCount: Int) {
        self.label = label
        self.byteCount = byteCount
        self.itemCount = itemCount
    }
}

public struct DuplicateGroup: Identifiable, Hashable, Codable, Sendable {
    public var id: String
    public var reason: String
    public var byteCount: Int64
    public var totalWastedCandidateBytes: Int64
    public var items: [DiskItem]
    public var contentHash: String?

    public init(reason: String, byteCount: Int64, items: [DiskItem], contentHash: String? = nil) {
        self.reason = reason
        self.byteCount = byteCount
        self.items = items
        self.contentHash = contentHash
        self.totalWastedCandidateBytes = max(0, Int64(items.count - 1) * byteCount)
        self.id = [reason, String(byteCount), contentHash ?? items.map(\.path).joined(separator: "|")].joined(separator: "::")
    }
}

public struct ScanResult: Codable, Sendable {
    public var root: DiskItem
    public var startedAt: Date
    public var completedAt: Date
    public var options: DiskScanOptions
    public var issues: [ScanIssue]

    public init(root: DiskItem, startedAt: Date, completedAt: Date, options: DiskScanOptions, issues: [ScanIssue]) {
        self.root = root
        self.startedAt = startedAt
        self.completedAt = completedAt
        self.options = options
        self.issues = issues
    }

    public var duration: TimeInterval {
        completedAt.timeIntervalSince(startedAt)
    }

    public var totalBytes: Int64 {
        root.byteCount
    }

    public var allItems: [DiskItem] {
        root.flattened()
    }

    public var files: [DiskItem] {
        root.flattenedFiles()
    }

    public var directories: [DiskItem] {
        root.flattenedDirectories()
    }

    public var fileCount: Int {
        files.count
    }

    public var directoryCount: Int {
        directories.count
    }
}
