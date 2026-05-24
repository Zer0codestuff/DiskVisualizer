import DiskVisualizerCore
import Foundation
import Observation

@MainActor
@Observable
final class DiskVisualizerAppStore {
    let recentRoots: RecentRootsStore

    var selectedRootID: RootRecord.ID?
    var scanPhase: ScanPhase = .idle
    var scanProgress: ScanProgress?
    var presentedError: PresentedAppError?
    private(set) var snapshotsByRootID: [RootRecord.ID: DiskVisualizationSnapshot] = [:]

    private let folderAccess: FolderAccessCoordinator
    private let finderRevealService: FinderRevealService
    private let scanBridge: CoreScannerBridge
    private var activeScanTask: Task<Void, Never>?

    convenience init() {
        self.init(
            recentRoots: RecentRootsStore(),
            folderAccess: FolderAccessCoordinator(),
            finderRevealService: FinderRevealService(),
            scanBridge: CoreScannerBridge()
        )
    }

    init(
        recentRoots: RecentRootsStore,
        folderAccess: FolderAccessCoordinator,
        finderRevealService: FinderRevealService,
        scanBridge: CoreScannerBridge
    ) {
        self.recentRoots = recentRoots
        self.folderAccess = folderAccess
        self.finderRevealService = finderRevealService
        self.scanBridge = scanBridge
        self.selectedRootID = recentRoots.roots.first?.id
    }

    var selectedRoot: RootRecord? {
        guard let selectedRootID else {
            return nil
        }

        return recentRoots.root(id: selectedRootID)
    }

    var canStartScan: Bool {
        selectedRoot != nil && !scanPhase.isBusy
    }

    var canCancelScan: Bool {
        activeScanTask != nil && scanPhase.isBusy
    }

    var visualizationLoadState: DiskVisualizationLoadState {
        switch scanPhase {
        case .idle:
            if let selectedRootID, let snapshot = snapshotsByRootID[selectedRootID] {
                return .loaded(snapshot)
            }
            return selectedRoot == nil ? .idle : .empty(.noScan)
        case .preparing(let name):
            return .loading("Preparing access for \(name)...")
        case .scanning(let name):
            if let scanProgress {
                let scannedSize = DiskSizeFormatter.string(from: scanProgress.scannedBytes)
                return .loading("Scanning \(name): \(scannedSize), \(scanProgress.scannedItemCount.formatted()) items. Current: \(scanProgress.currentPath)")
            }
            return .loading("Scanning \(name)...")
        case .completed:
            if let selectedRootID, let snapshot = snapshotsByRootID[selectedRootID] {
                return .loaded(snapshot)
            }
            return .empty(.noScan)
        case .cancelled(let summary):
            return .failed(DiskVisualizerViewError(title: "Scan Cancelled", message: summary, recoverySuggestion: "Start another scan when you are ready."))
        case .failed(let summary):
            return .failed(DiskVisualizerViewError(title: "Scan Failed", message: summary, recoverySuggestion: "Open the folder again or grant Full Disk Access if macOS blocked protected locations."))
        }
    }

    func chooseRoot() {
        do {
            let access = try folderAccess.chooseFolderOrVolume()
            let root = try recentRoots.upsert(access: access)
            selectedRootID = root.id
            scanPhase = .idle
            scanProgress = nil
        } catch AppShellError.userCancelled {
            return
        } catch {
            present(error)
        }
    }

    func startScanSelectedRoot() {
        guard let selectedRoot else {
            present(AppShellError.noSelectedRoot)
            return
        }
        guard !scanPhase.isBusy else {
            return
        }

        activeScanTask = Task { [selectedRoot] in
            await performScan(root: selectedRoot)
        }
    }

    func cancelScan() {
        activeScanTask?.cancel()
    }

    private func performScan(root selectedRoot: RootRecord) async {
        defer {
            activeScanTask = nil
        }

        scanPhase = .preparing(selectedRoot.displayName)
        scanProgress = nil

        do {
            let scopedAccess = try folderAccess.resolve(root: selectedRoot)
            defer {
                scopedAccess.stopAccessing()
            }

            scanPhase = .scanning(selectedRoot.displayName)
            let store = self
            let output = try await scanBridge.scan(rootURL: scopedAccess.url) { progress in
                await store.updateScanProgress(progress)
            }
            try Task.checkCancellation()
            snapshotsByRootID[selectedRoot.id] = output.snapshot
            let entry = recentRoots.recordScan(
                rootID: selectedRoot.id,
                result: output.summary,
                status: .completed
            )
            scanPhase = .completed(entry.summary)

            if scopedAccess.bookmarkIsStale {
                recentRoots.markBookmarkStale(rootID: selectedRoot.id)
            }
        } catch is CancellationError {
            let summary = "Scan cancelled before completion."
            _ = recentRoots.recordScan(
                rootID: selectedRoot.id,
                result: AppScanSummary(summary: summary, isPlaceholder: false),
                status: .cancelled
            )
            scanPhase = .cancelled(summary)
        } catch {
            let entry = recentRoots.recordScan(
                rootID: selectedRoot.id,
                result: AppScanSummary(summary: error.localizedDescription, isPlaceholder: true),
                status: .failed
            )
            scanPhase = .failed(entry.summary)
            present(error)
        }
    }

    func revealSelectedRootInFinder() {
        guard let selectedRoot else {
            present(AppShellError.noSelectedRoot)
            return
        }

        revealRootInFinder(selectedRoot)
    }

    func revealRootInFinder(_ root: RootRecord) {
        do {
            let scopedAccess = try folderAccess.resolve(root: root)
            defer {
                scopedAccess.stopAccessing()
            }

            try finderRevealService.reveal(scopedAccess.url)

            if scopedAccess.bookmarkIsStale {
                recentRoots.markBookmarkStale(rootID: root.id)
            }
        } catch {
            present(error)
        }
    }

    func revealPathInFinder(_ path: String) {
        guard let selectedRoot else {
            present(AppShellError.noSelectedRoot)
            return
        }

        do {
            let scopedAccess = try folderAccess.resolve(root: selectedRoot)
            defer {
                scopedAccess.stopAccessing()
            }

            try finderRevealService.reveal(URL(fileURLWithPath: path))
        } catch {
            present(error)
        }
    }

    func removeSelectedRoot() {
        guard let selectedRoot else {
            return
        }

        removeRoot(selectedRoot)
    }

    func removeRoot(_ root: RootRecord) {
        recentRoots.remove(rootID: root.id)

        if selectedRootID == root.id {
            selectedRootID = recentRoots.roots.first?.id
        }

        if recentRoots.roots.isEmpty {
            scanPhase = .idle
            scanProgress = nil
        }
    }

    func clearRecentRoots() {
        recentRoots.clear()
        selectedRootID = nil
        scanPhase = .idle
        scanProgress = nil
        snapshotsByRootID.removeAll()
    }

    private func present(_ error: Error) {
        presentedError = PresentedAppError(error: error)
    }

    private func updateScanProgress(_ progress: ScanProgress) {
        scanProgress = progress
    }
}
