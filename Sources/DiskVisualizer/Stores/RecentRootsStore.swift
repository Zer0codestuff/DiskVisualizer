import Foundation
import Observation

struct RootRecord: Identifiable, Codable, Hashable {
    let id: UUID
    var displayName: String
    var path: String
    var bookmarkData: Data
    var bookmarkIsStale: Bool
    var addedAt: Date
    var lastOpenedAt: Date
    var scanHistory: [ScanHistoryEntry]
}

struct ScanHistoryEntry: Identifiable, Codable, Hashable {
    let id: UUID
    var finishedAt: Date
    var status: ScanHistoryStatus
    var summary: String
}

enum ScanHistoryStatus: String, Codable, Hashable {
    case completed = "Completed"
    case cancelled = "Cancelled"
    case failed = "Failed"
}

@MainActor
@Observable
final class RecentRootsStore {
    private static let storageKey = "DiskVisualizer.recentRoots.v1"
    private static let historyLimit = 50

    private let userDefaults: UserDefaults
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    private(set) var roots: [RootRecord] = []

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        load()
    }

    func root(id: RootRecord.ID) -> RootRecord? {
        roots.first { $0.id == id }
    }

    @discardableResult
    func upsert(access: RootAccess) throws -> RootRecord {
        let now = Date()

        if let existingIndex = roots.firstIndex(where: { $0.path == access.path }) {
            roots[existingIndex].displayName = access.displayName
            roots[existingIndex].path = access.path
            roots[existingIndex].bookmarkData = access.bookmarkData
            roots[existingIndex].bookmarkIsStale = access.bookmarkIsStale
            roots[existingIndex].lastOpenedAt = now
            moveRootToFront(at: existingIndex)
            save()
            return roots[0]
        }

        let root = RootRecord(
            id: UUID(),
            displayName: access.displayName,
            path: access.path,
            bookmarkData: access.bookmarkData,
            bookmarkIsStale: access.bookmarkIsStale,
            addedAt: now,
            lastOpenedAt: now,
            scanHistory: []
        )

        roots.insert(root, at: 0)
        save()
        return root
    }

    @discardableResult
    func recordScan(rootID: RootRecord.ID, result: AppScanSummary, status: ScanHistoryStatus) -> ScanHistoryEntry {
        let entry = ScanHistoryEntry(
            id: UUID(),
            finishedAt: Date(),
            status: status,
            summary: result.summary
        )

        guard let index = roots.firstIndex(where: { $0.id == rootID }) else {
            return entry
        }

        roots[index].scanHistory.insert(entry, at: 0)

        if roots[index].scanHistory.count > Self.historyLimit {
            roots[index].scanHistory.removeLast(roots[index].scanHistory.count - Self.historyLimit)
        }

        roots[index].lastOpenedAt = entry.finishedAt
        moveRootToFront(at: index)
        save()

        return entry
    }

    func markBookmarkStale(rootID: RootRecord.ID) {
        guard let index = roots.firstIndex(where: { $0.id == rootID }) else {
            return
        }

        roots[index].bookmarkIsStale = true
        save()
    }

    func remove(rootID: RootRecord.ID) {
        roots.removeAll { $0.id == rootID }
        save()
    }

    func clear() {
        roots.removeAll()
        save()
    }

    private func load() {
        guard let data = userDefaults.data(forKey: Self.storageKey) else {
            return
        }

        do {
            roots = try decoder.decode([RootRecord].self, from: data)
                .sorted { $0.lastOpenedAt > $1.lastOpenedAt }
        } catch {
            roots = []
        }
    }

    private func save() {
        do {
            let data = try encoder.encode(roots)
            userDefaults.set(data, forKey: Self.storageKey)
        } catch {
            userDefaults.removeObject(forKey: Self.storageKey)
        }
    }

    private func moveRootToFront(at index: Int) {
        guard roots.indices.contains(index), index != 0 else {
            return
        }

        let root = roots.remove(at: index)
        roots.insert(root, at: 0)
    }
}
