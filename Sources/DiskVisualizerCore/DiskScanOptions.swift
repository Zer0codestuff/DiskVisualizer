import Foundation

public struct DiskScanOptions: Hashable, Codable, Sendable {
    public var includeHiddenFiles: Bool
    public var traversePackages: Bool
    public var followSymlinks: Bool
    public var maxDepth: Int?
    public var progressInterval: Int

    public init(
        includeHiddenFiles: Bool = true,
        traversePackages: Bool = false,
        followSymlinks: Bool = false,
        maxDepth: Int? = nil,
        progressInterval: Int = 200
    ) {
        self.includeHiddenFiles = includeHiddenFiles
        self.traversePackages = traversePackages
        self.followSymlinks = followSymlinks
        self.maxDepth = maxDepth
        self.progressInterval = max(1, progressInterval)
    }
}

public enum ScanState: String, Codable, Sendable {
    case idle
    case scanning
    case completed
    case cancelled
    case failed
}

public struct ScanProgress: Hashable, Codable, Sendable {
    public var rootPath: String
    public var scannedItemCount: Int
    public var scannedFileCount: Int
    public var scannedDirectoryCount: Int
    public var scannedBytes: Int64
    public var currentPath: String
    public var issueCount: Int
    public var startedAt: Date
    public var state: ScanState

    public init(
        rootPath: String,
        scannedItemCount: Int,
        scannedFileCount: Int,
        scannedDirectoryCount: Int,
        scannedBytes: Int64,
        currentPath: String,
        issueCount: Int,
        startedAt: Date,
        state: ScanState
    ) {
        self.rootPath = rootPath
        self.scannedItemCount = scannedItemCount
        self.scannedFileCount = scannedFileCount
        self.scannedDirectoryCount = scannedDirectoryCount
        self.scannedBytes = scannedBytes
        self.currentPath = currentPath
        self.issueCount = issueCount
        self.startedAt = startedAt
        self.state = state
    }
}
