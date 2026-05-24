import Foundation

public enum DiskItemKind: String, Codable, Sendable {
    case file
    case directory
    case package
    case symlink
    case inaccessible
}

public struct ScanIssue: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var path: String
    public var code: String
    public var message: String

    public init(id: UUID = UUID(), path: String, code: String, message: String) {
        self.id = id
        self.path = path
        self.code = code
        self.message = message
    }
}

public struct DiskItem: Identifiable, Hashable, Codable, Sendable {
    public var id: UUID
    public var url: URL
    public var name: String
    public var path: String
    public var kind: DiskItemKind
    public var logicalSize: Int64
    public var allocatedSize: Int64
    public var modifiedAt: Date?
    public var createdAt: Date?
    public var typeIdentifier: String?
    public var localizedTypeDescription: String?
    public var isHidden: Bool
    public var isPackage: Bool
    public var children: [DiskItem]
    public var issues: [ScanIssue]

    public init(
        id: UUID = UUID(),
        url: URL,
        name: String? = nil,
        kind: DiskItemKind,
        logicalSize: Int64 = 0,
        allocatedSize: Int64 = 0,
        modifiedAt: Date? = nil,
        createdAt: Date? = nil,
        typeIdentifier: String? = nil,
        localizedTypeDescription: String? = nil,
        isHidden: Bool = false,
        isPackage: Bool = false,
        children: [DiskItem] = [],
        issues: [ScanIssue] = []
    ) {
        self.id = id
        self.url = url
        self.name = name ?? DiskItem.displayName(for: url)
        self.path = url.path
        self.kind = kind
        self.logicalSize = max(0, logicalSize)
        self.allocatedSize = max(0, allocatedSize)
        self.modifiedAt = modifiedAt
        self.createdAt = createdAt
        self.typeIdentifier = typeIdentifier
        self.localizedTypeDescription = localizedTypeDescription
        self.isHidden = isHidden
        self.isPackage = isPackage
        self.children = children
        self.issues = issues
    }

    public var byteCount: Int64 {
        logicalSize
    }

    public var fileExtension: String {
        url.pathExtension.lowercased()
    }

    public var isContainer: Bool {
        kind == .directory || kind == .package
    }

    public var isFileLike: Bool {
        kind == .file || kind == .package
    }

    public var descendantIssueCount: Int {
        issues.count + children.reduce(0) { $0 + $1.descendantIssueCount }
    }

    public func flattened() -> [DiskItem] {
        [self] + children.flatMap { $0.flattened() }
    }

    public func flattenedFiles(includePackages: Bool = true) -> [DiskItem] {
        flattened().filter { item in
            item.kind == .file || (includePackages && item.kind == .package)
        }
    }

    public func flattenedDirectories(includePackages: Bool = true) -> [DiskItem] {
        flattened().filter { item in
            item.kind == .directory || (includePackages && item.kind == .package)
        }
    }

    public func item(withID id: UUID) -> DiskItem? {
        if self.id == id {
            return self
        }
        for child in children {
            if let match = child.item(withID: id) {
                return match
            }
        }
        return nil
    }

    private static func displayName(for url: URL) -> String {
        let last = url.lastPathComponent
        return last.isEmpty ? url.path : last
    }
}
