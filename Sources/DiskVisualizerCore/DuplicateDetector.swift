import CryptoKit
import Foundation

public struct DuplicateDetectionOptions: Hashable, Codable, Sendable {
    public let includeContentHash: Bool
    public let maximumHashableFileSize: Int64
    public let hashChunkSize: Int

    public init(
        includeContentHash: Bool = false,
        maximumHashableFileSize: Int64 = 50 * 1024 * 1024,
        hashChunkSize: Int = 1024 * 1024
    ) {
        self.includeContentHash = includeContentHash
        self.maximumHashableFileSize = maximumHashableFileSize
        self.hashChunkSize = max(64 * 1024, hashChunkSize)
    }
}

public struct DuplicateCandidateGroup: Identifiable, Hashable, Codable, Sendable {
    public var id: String {
        [
            name,
            String(size),
            contentHash ?? "unhashed",
            isContentHashVerified ? "verified" : "candidate"
        ].joined(separator: "|")
    }

    public let name: String
    public let size: Int64
    public let files: [DiskItem]
    public let contentHash: String?
    public let isContentHashVerified: Bool

    public init(name: String, size: Int64, files: [DiskItem], contentHash: String?, isContentHashVerified: Bool) {
        self.name = name
        self.size = size
        self.files = files
        self.contentHash = contentHash
        self.isContentHashVerified = isContentHashVerified
    }
}

public enum DuplicateDetector {
    public static func candidates(
        in result: ScanResult,
        options: DuplicateDetectionOptions = DuplicateDetectionOptions()
    ) async -> [DuplicateCandidateGroup] {
        let baseGroups = Dictionary(grouping: result.root.flattenedFiles(includePackages: false).filter { $0.kind == .file }) {
            DuplicateIdentity(name: $0.name.lowercased(), displayName: $0.name, size: $0.byteCount)
        }
        .filter { $0.key.size > 0 && $0.value.count > 1 }

        let sortedBaseGroups = baseGroups.sorted {
            if $0.key.size == $1.key.size {
                return $0.key.name.localizedStandardCompare($1.key.name) == .orderedAscending
            }
            return $0.key.size > $1.key.size
        }

        if !options.includeContentHash {
            return sortedBaseGroups.map { identity, files in
                DuplicateCandidateGroup(
                    name: identity.displayName,
                    size: identity.size,
                    files: files.sortedByPath(),
                    contentHash: nil,
                    isContentHashVerified: false
                )
            }
        }

        var verifiedGroups: [DuplicateCandidateGroup] = []

        for (identity, files) in sortedBaseGroups {
            if identity.size > options.maximumHashableFileSize {
                verifiedGroups.append(
                    DuplicateCandidateGroup(
                        name: identity.displayName,
                        size: identity.size,
                        files: files.sortedByPath(),
                        contentHash: nil,
                        isContentHashVerified: false
                    )
                )
                continue
            }

            var filesByHash: [String: [DiskItem]] = [:]
            for file in files.sortedByPath() {
                if Task.isCancelled { return verifiedGroups }

                guard let hash = try? SHA256FileHasher.hash(url: file.url, chunkSize: options.hashChunkSize) else {
                    continue
                }
                filesByHash[hash, default: []].append(file)
            }

            let hashGroups = filesByHash
                .filter { $0.value.count > 1 }
                .map { hash, hashedFiles in
                    DuplicateCandidateGroup(
                        name: identity.displayName,
                        size: identity.size,
                        files: hashedFiles.sortedByPath(),
                        contentHash: hash,
                        isContentHashVerified: true
                    )
                }
                .sorted {
                    if $0.files.count == $1.files.count {
                        return ($0.contentHash ?? "") < ($1.contentHash ?? "")
                    }
                    return $0.files.count > $1.files.count
                }

            verifiedGroups.append(contentsOf: hashGroups)
        }

        return verifiedGroups
    }
}

private struct DuplicateIdentity: Hashable {
    let name: String
    let displayName: String
    let size: Int64
}

private enum SHA256FileHasher {
    static func hash(url: URL, chunkSize: Int) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer {
            try? handle.close()
        }

        var hasher = SHA256()

        while true {
            let data = try handle.read(upToCount: chunkSize) ?? Data()
            if data.isEmpty { break }
            hasher.update(data: data)
        }

        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}

private extension Array where Element == DiskItem {
    func sortedByPath() -> [DiskItem] {
        sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }
}
