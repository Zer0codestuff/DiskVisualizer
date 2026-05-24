import Foundation
import DiskVisualizerCore

struct AppScanSummary: Codable, Hashable {
    var summary: String
    var isPlaceholder: Bool
}

struct AppScanOutput {
    var summary: AppScanSummary
    var snapshot: DiskVisualizationSnapshot
}

enum ScanPhase: Equatable {
    case idle
    case preparing(String)
    case scanning(String)
    case completed(String)
    case cancelled(String)
    case failed(String)

    var isBusy: Bool {
        switch self {
        case .preparing, .scanning:
            true
        case .idle, .completed, .cancelled, .failed:
            false
        }
    }

    var isFailure: Bool {
        if case .failed = self {
            return true
        }

        return false
    }

    var message: String {
        switch self {
        case .idle:
            "Ready"
        case .preparing(let name):
            "Preparing access for \(name)..."
        case .scanning(let name):
            "Scanning \(name)..."
        case .completed(let summary):
            summary
        case .cancelled(let summary):
            summary
        case .failed(let summary):
            summary
        }
    }

    var systemImage: String {
        switch self {
        case .idle:
            "checkmark.circle"
        case .preparing:
            "lock.open"
        case .scanning:
            "progress.indicator"
        case .completed:
            "checkmark.circle.fill"
        case .cancelled:
            "stop.circle"
        case .failed:
            "exclamationmark.triangle.fill"
        }
    }

}

struct CoreScannerBridge {
    func scan(
        rootURL: URL,
        options: DiskScanOptions = DiskScanOptions(),
        progress: (@Sendable (ScanProgress) async -> Void)? = nil
    ) async throws -> AppScanOutput {
        let result = try await DiskScanner().scan(root: rootURL, options: options, progress: progress)
        let duplicateGroups = await DuplicateDetector.candidates(in: result)
        let volumeInfo = volumeInfo(for: rootURL)
        let summary = AppScanSummary(summary: summary(for: result), isPlaceholder: false)

        return AppScanOutput(
            summary: summary,
            snapshot: DiskVisualizationSnapshot(
                result: result,
                duplicateGroups: duplicateGroups,
                volumeName: volumeInfo.name,
                capacityBytes: volumeInfo.capacityBytes,
                freeBytes: volumeInfo.freeBytes
            )
        )
    }

    private func summary(for result: DiskVisualizerCore.ScanResult) -> String {
        let byteCount = ByteCountFormatter.string(fromByteCount: result.totalBytes, countStyle: .file)
        let duration = result.duration.formatted(.number.precision(.fractionLength(1)))

        return String(
            format: "%@ scanned across %d files and %d folders in %@s.",
            byteCount,
            result.fileCount,
            result.directoryCount,
            duration
        )
    }

    private func volumeInfo(for url: URL) -> (name: String?, capacityBytes: Int64?, freeBytes: Int64?) {
        let keys: Set<URLResourceKey> = [
            .volumeNameKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey
        ]
        guard let values = try? url.resourceValues(forKeys: keys) else {
            return (nil, nil, nil)
        }

        let capacityBytes = values.volumeTotalCapacity.map(Int64.init)
        return (values.volumeName, capacityBytes, values.volumeAvailableCapacityForImportantUsage)
    }
}
