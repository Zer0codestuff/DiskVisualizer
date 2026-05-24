import Foundation

public struct DiskScanner: Sendable {
    public init() {}

    public func scan(
        root: URL,
        options: DiskScanOptions = DiskScanOptions(),
        progress: (@Sendable (ScanProgress) async -> Void)? = nil
    ) async throws -> ScanResult {
        let standardizedRoot = root.standardizedFileURL
        let startedAt = Date()

        let scanTask = Task.detached(priority: .userInitiated) {
            let accumulator = ScanAccumulator(rootPath: standardizedRoot.path, startedAt: startedAt)
            let didStartAccess = standardizedRoot.startAccessingSecurityScopedResource()
            defer {
                if didStartAccess {
                    standardizedRoot.stopAccessingSecurityScopedResource()
                }
            }

            do {
                let rootItem = try await Self.scanItem(
                    standardizedRoot,
                    depth: 0,
                    options: options,
                    accumulator: accumulator,
                    progress: progress
                ) ?? DiskItem(url: standardizedRoot, kind: .directory)
                let completedAt = Date()
                await progress?(accumulator.snapshot(currentPath: standardizedRoot.path, state: .completed))
                return ScanResult(
                    root: rootItem,
                    startedAt: startedAt,
                    completedAt: completedAt,
                    options: options,
                    issues: accumulator.issues
                )
            } catch is CancellationError {
                await progress?(accumulator.snapshot(currentPath: standardizedRoot.path, state: .cancelled))
                throw CancellationError()
            } catch {
                await progress?(accumulator.snapshot(currentPath: standardizedRoot.path, state: .failed))
                throw error
            }
        }

        return try await withTaskCancellationHandler {
            try await scanTask.value
        } onCancel: {
            scanTask.cancel()
        }
    }

    private static func scanItem(
        _ url: URL,
        depth: Int,
        options: DiskScanOptions,
        accumulator: ScanAccumulator,
        progress: (@Sendable (ScanProgress) async -> Void)?
    ) async throws -> DiskItem? {
        try Task.checkCancellation()

        let values: URLResourceValues
        do {
            values = try url.resourceValues(forKeys: resourceKeys)
        } catch {
            let issue = accumulator.recordIssue(url: url, code: "metadata", message: error.localizedDescription)
            let item = DiskItem(url: url, kind: .inaccessible, issues: [issue])
            await accumulator.record(item: item, options: options, progress: progress)
            return item
        }

        let isHidden = values.isHidden ?? url.lastPathComponent.hasPrefix(".")
        if depth > 0 && !options.includeHiddenFiles && isHidden {
            return nil
        }

        if values.isSymbolicLink == true {
            if options.followSymlinks {
                let resolved = url.resolvingSymlinksInPath().standardizedFileURL
                if !accumulator.markVisited(resolved, values: values) {
                    let issue = accumulator.recordIssue(url: url, code: "symlink-loop", message: "Symlink target was already visited.")
                    let item = makeLeafItem(url: url, values: values, kind: .symlink, isHidden: isHidden, isPackage: false, issues: [issue])
                    await accumulator.record(item: item, options: options, progress: progress)
                    return item
                }
                return try await scanItem(resolved, depth: depth + 1, options: options, accumulator: accumulator, progress: progress)
            } else {
                let item = makeLeafItem(url: url, values: values, kind: .symlink, isHidden: isHidden, isPackage: false)
                await accumulator.record(item: item, options: options, progress: progress)
                return item
            }
        }

        let isDirectory = values.isDirectory ?? false
        let isPackage = isDirectory && (values.isPackage ?? false)

        guard isDirectory else {
            let item = makeLeafItem(url: url, values: values, kind: .file, isHidden: isHidden, isPackage: false)
            await accumulator.record(item: item, options: options, progress: progress)
            return item
        }

        if !accumulator.markVisited(url, values: values) {
            let issue = accumulator.recordIssue(url: url, code: "directory-loop", message: "Directory was already visited.")
            let item = DiskItem(url: url, kind: isPackage ? .package : .directory, isHidden: isHidden, isPackage: isPackage, issues: [issue])
            await accumulator.record(item: item, options: options, progress: progress)
            return item
        }

        if let maxDepth = options.maxDepth, depth >= maxDepth {
            let item = DiskItem(
                url: url,
                kind: isPackage ? .package : .directory,
                logicalSize: logicalSize(from: values),
                allocatedSize: allocatedSize(from: values),
                modifiedAt: values.contentModificationDate,
                createdAt: values.creationDate,
                typeIdentifier: values.typeIdentifier,
                localizedTypeDescription: values.localizedTypeDescription,
                isHidden: isHidden,
                isPackage: isPackage
            )
            await accumulator.record(item: item, options: options, progress: progress)
            return item
        }

        let fileManager = FileManager.default
        if !fileManager.isReadableFile(atPath: url.path) {
            let issue = accumulator.recordIssue(url: url, code: "permission-denied", message: "Directory is not readable.")
            let item = DiskItem(
                url: url,
                kind: isPackage ? .package : .directory,
                logicalSize: logicalSize(from: values),
                allocatedSize: allocatedSize(from: values),
                modifiedAt: values.contentModificationDate,
                createdAt: values.creationDate,
                typeIdentifier: values.typeIdentifier,
                localizedTypeDescription: values.localizedTypeDescription,
                isHidden: isHidden,
                isPackage: isPackage,
                issues: [issue]
            )
            await accumulator.record(item: item, options: options, progress: progress)
            return item
        }

        let childURLs: [URL]
        do {
            var directoryOptions: FileManager.DirectoryEnumerationOptions = []
            if !options.includeHiddenFiles {
                directoryOptions.insert(.skipsHiddenFiles)
            }
            childURLs = try fileManager.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: Array(resourceKeys),
                options: directoryOptions
            )
        } catch {
            let issue = accumulator.recordIssue(url: url, code: "contents", message: error.localizedDescription)
            let item = DiskItem(
                url: url,
                kind: isPackage ? .package : .directory,
                logicalSize: logicalSize(from: values),
                allocatedSize: allocatedSize(from: values),
                modifiedAt: values.contentModificationDate,
                createdAt: values.creationDate,
                typeIdentifier: values.typeIdentifier,
                localizedTypeDescription: values.localizedTypeDescription,
                isHidden: isHidden,
                isPackage: isPackage,
                issues: [issue]
            )
            await accumulator.record(item: item, options: options, progress: progress)
            return item
        }

        var children: [DiskItem] = []
        children.reserveCapacity(childURLs.count)
        for childURL in childURLs.sorted(by: { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }) {
            guard let child = try await scanItem(
                childURL,
                depth: depth + 1,
                options: options,
                accumulator: accumulator,
                progress: progress
            ) else {
                continue
            }
            children.append(child)
        }

        let childLogicalSize = children.reduce(Int64(0)) { $0 + $1.logicalSize }
        let childAllocatedSize = children.reduce(Int64(0)) { $0 + $1.byteCount }
        let shouldExposeChildren = !isPackage || options.traversePackages
        let item = DiskItem(
            url: url,
            kind: isPackage ? .package : .directory,
            logicalSize: max(logicalSize(from: values), childLogicalSize),
            allocatedSize: max(allocatedSize(from: values), childAllocatedSize),
            modifiedAt: values.contentModificationDate,
            createdAt: values.creationDate,
            typeIdentifier: values.typeIdentifier,
            localizedTypeDescription: values.localizedTypeDescription,
            isHidden: isHidden,
            isPackage: isPackage,
            children: shouldExposeChildren ? children : [],
            issues: children.flatMap(\.issues)
        )
        await accumulator.record(item: item, options: options, progress: progress)
        return item
    }

    private static let resourceKeys: Set<URLResourceKey> = [
        .isDirectoryKey,
        .isRegularFileKey,
        .isSymbolicLinkKey,
        .isHiddenKey,
        .fileSizeKey,
        .fileAllocatedSizeKey,
        .totalFileAllocatedSizeKey,
        .contentModificationDateKey,
        .creationDateKey,
        .typeIdentifierKey,
        .localizedTypeDescriptionKey,
        .isPackageKey,
        .fileResourceIdentifierKey
    ]

    private static func makeLeafItem(
        url: URL,
        values: URLResourceValues,
        kind: DiskItemKind,
        isHidden: Bool,
        isPackage: Bool,
        issues: [ScanIssue] = []
    ) -> DiskItem {
        let logicalSize = kind == .symlink ? 0 : logicalSize(from: values)
        let allocatedSize = kind == .symlink ? 0 : allocatedSize(from: values)

        return DiskItem(
            url: url,
            kind: kind,
            logicalSize: logicalSize,
            allocatedSize: allocatedSize,
            modifiedAt: values.contentModificationDate,
            createdAt: values.creationDate,
            typeIdentifier: values.typeIdentifier,
            localizedTypeDescription: values.localizedTypeDescription,
            isHidden: isHidden,
            isPackage: isPackage,
            issues: issues
        )
    }

    private static func logicalSize(from values: URLResourceValues) -> Int64 {
        Int64(values.fileSize ?? 0)
    }

    private static func allocatedSize(from values: URLResourceValues) -> Int64 {
        Int64(values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? values.fileSize ?? 0)
    }
}

private final class ScanAccumulator: @unchecked Sendable {
    let rootPath: String
    let startedAt: Date
    private(set) var scannedItemCount = 0
    private(set) var scannedFileCount = 0
    private(set) var scannedDirectoryCount = 0
    private(set) var scannedBytes: Int64 = 0
    private(set) var issues: [ScanIssue] = []
    private var visitedResourceIDs = Set<String>()

    init(rootPath: String, startedAt: Date) {
        self.rootPath = rootPath
        self.startedAt = startedAt
    }

    func recordIssue(url: URL, code: String, message: String) -> ScanIssue {
        let issue = ScanIssue(path: url.path, code: code, message: message)
        issues.append(issue)
        return issue
    }

    func markVisited(_ url: URL, values: URLResourceValues) -> Bool {
        let identifier = values.fileResourceIdentifier.map { String(describing: $0) } ?? url.standardizedFileURL.path
        if visitedResourceIDs.contains(identifier) {
            return false
        }
        visitedResourceIDs.insert(identifier)
        return true
    }

    func record(
        item: DiskItem,
        options: DiskScanOptions,
        progress: (@Sendable (ScanProgress) async -> Void)?
    ) async {
        scannedItemCount += 1
        switch item.kind {
        case .file, .package:
            scannedFileCount += 1
        case .directory:
            scannedDirectoryCount += 1
        case .symlink, .inaccessible:
            break
        }
        scannedBytes += item.kind == .directory ? 0 : item.byteCount

        if scannedItemCount == 1 || scannedItemCount % options.progressInterval == 0 {
            await progress?(snapshot(currentPath: item.path, state: .scanning))
        }
    }

    func snapshot(currentPath: String, state: ScanState) -> ScanProgress {
        ScanProgress(
            rootPath: rootPath,
            scannedItemCount: scannedItemCount,
            scannedFileCount: scannedFileCount,
            scannedDirectoryCount: scannedDirectoryCount,
            scannedBytes: scannedBytes,
            currentPath: currentPath,
            issueCount: issues.count,
            startedAt: startedAt,
            state: state
        )
    }
}
