import CryptoKit
import Foundation

public enum DiskAnalysis {
    public static func largestFiles(in result: ScanResult, limit: Int = 100) -> [DiskItem] {
        Array(result.files.sorted { $0.byteCount > $1.byteCount }.prefix(limit))
    }

    public static func largestFolders(in result: ScanResult, limit: Int = 50) -> [DiskItem] {
        Array(result.directories.sorted { $0.byteCount > $1.byteCount }.prefix(limit))
    }

    public static func recentLargeFiles(in result: ScanResult, limit: Int = 100, minimumBytes: Int64 = 10 * 1_024 * 1_024) -> [DiskItem] {
        Array(
            result.files
                .filter { $0.byteCount >= minimumBytes && $0.modifiedAt != nil }
                .sorted {
                    if $0.modifiedAt == $1.modifiedAt {
                        return $0.byteCount > $1.byteCount
                    }
                    return ($0.modifiedAt ?? .distantPast) > ($1.modifiedAt ?? .distantPast)
                }
                .prefix(limit)
        )
    }

    public static func categoryBreakdown(in result: ScanResult) -> [BreakdownEntry] {
        let grouped = Dictionary(grouping: result.files, by: FileCategory.category(for:))
        return grouped.map { category, items in
            BreakdownEntry(label: category.rawValue, byteCount: items.reduce(0) { $0 + $1.byteCount }, itemCount: items.count)
        }
        .sorted {
            if $0.byteCount == $1.byteCount {
                return $0.label < $1.label
            }
            return $0.byteCount > $1.byteCount
        }
    }

    public static func extensionBreakdown(in result: ScanResult, limit: Int = 40) -> [BreakdownEntry] {
        let grouped = Dictionary(grouping: result.files) { item in
            item.fileExtension.isEmpty ? "No extension" : ".\(item.fileExtension)"
        }
        return Array(grouped.map { label, items in
            BreakdownEntry(label: label, byteCount: items.reduce(0) { $0 + $1.byteCount }, itemCount: items.count)
        }
        .sorted { $0.byteCount > $1.byteCount }
        .prefix(limit))
    }

    public static func filteredFiles(
        in result: ScanResult,
        searchText: String,
        minimumBytes: Int64 = 0,
        category: FileCategory? = nil
    ) -> [DiskItem] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return result.files.filter { item in
            if item.byteCount < minimumBytes {
                return false
            }
            if let category, FileCategory.category(for: item) != category {
                return false
            }
            guard !query.isEmpty else {
                return true
            }
            return item.name.lowercased().contains(query) || item.path.lowercased().contains(query)
        }
    }

    public static func duplicateCandidates(
        in result: ScanResult,
        matchContents: Bool = false,
        maxHashBytes: Int64 = 256 * 1_024 * 1_024
    ) async -> [DuplicateGroup] {
        let plausible = Dictionary(grouping: result.files.filter { $0.byteCount > 0 }) { item in
            "\(item.name.lowercased())::\(item.byteCount)"
        }
        let sameNameAndSize = plausible.values.filter { $0.count > 1 }

        if !matchContents {
            return sameNameAndSize.map { items in
                DuplicateGroup(reason: "Same name and size", byteCount: items[0].byteCount, items: items.sorted { $0.path < $1.path })
            }
            .sorted { $0.totalWastedCandidateBytes > $1.totalWastedCandidateBytes }
        }

        var groups: [DuplicateGroup] = []
        for candidates in sameNameAndSize {
            let hashable = candidates.filter { $0.byteCount <= maxHashBytes }
            let byHash = Dictionary(grouping: hashable) { item -> String in
                sha256(for: item.url) ?? "unreadable-\(item.path)"
            }
            for (hash, items) in byHash where items.count > 1 && !hash.hasPrefix("unreadable-") {
                groups.append(
                    DuplicateGroup(
                        reason: "Same name, size, and SHA-256",
                        byteCount: items[0].byteCount,
                        items: items.sorted { $0.path < $1.path },
                        contentHash: hash
                    )
                )
            }
        }
        return groups.sorted { $0.totalWastedCandidateBytes > $1.totalWastedCandidateBytes }
    }

    private static func sha256(for url: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else {
            return nil
        }
        defer {
            try? handle.close()
        }

        var hasher = SHA256()
        while autoreleasepool(invoking: {
            let data = handle.readData(ofLength: 1_048_576)
            guard !data.isEmpty else {
                return false
            }
            hasher.update(data: data)
            return true
        }) {}

        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
