import AppKit
import Foundation

struct FinderRevealService {
    func reveal(_ url: URL) throws {
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw AppShellError.missingRoot(url.path)
        }

        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}
