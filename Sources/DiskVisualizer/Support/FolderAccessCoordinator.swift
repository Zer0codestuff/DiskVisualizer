import AppKit
import Foundation

struct RootAccess {
    var url: URL
    var displayName: String
    var path: String
    var bookmarkData: Data
    var bookmarkIsStale: Bool
}

final class ScopedURLAccess {
    let url: URL
    let bookmarkIsStale: Bool

    private var isAccessingSecurityScopedResource: Bool

    init(url: URL, bookmarkIsStale: Bool, isAccessingSecurityScopedResource: Bool) {
        self.url = url
        self.bookmarkIsStale = bookmarkIsStale
        self.isAccessingSecurityScopedResource = isAccessingSecurityScopedResource
    }

    func stopAccessing() {
        guard isAccessingSecurityScopedResource else {
            return
        }

        url.stopAccessingSecurityScopedResource()
        isAccessingSecurityScopedResource = false
    }

    deinit {
        stopAccessing()
    }
}

@MainActor
struct FolderAccessCoordinator {
    func chooseFolderOrVolume() throws -> RootAccess {
        let panel = NSOpenPanel()
        panel.title = "Open Folder or Volume"
        panel.message = "Choose a folder or mounted volume to visualize."
        panel.prompt = "Open"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.resolvesAliases = true

        guard panel.runModal() == .OK else {
            throw AppShellError.userCancelled
        }

        guard let url = panel.url else {
            throw AppShellError.userCancelled
        }

        return try makeAccess(for: url)
    }

    func resolve(root: RootRecord) throws -> ScopedURLAccess {
        var bookmarkIsStale = false

        do {
            let url = try URL(
                resolvingBookmarkData: root.bookmarkData,
                options: [.withSecurityScope],
                relativeTo: nil,
                bookmarkDataIsStale: &bookmarkIsStale
            )

            guard FileManager.default.fileExists(atPath: url.path) else {
                throw AppShellError.missingRoot(root.path)
            }

            let didStartAccess = url.startAccessingSecurityScopedResource()

            guard didStartAccess || FileManager.default.isReadableFile(atPath: url.path) else {
                throw AppShellError.permissionDenied(url)
            }

            return ScopedURLAccess(
                url: url,
                bookmarkIsStale: bookmarkIsStale,
                isAccessingSecurityScopedResource: didStartAccess
            )
        } catch let shellError as AppShellError {
            throw shellError
        } catch {
            let fallbackURL = URL(fileURLWithPath: root.path)
            if FileManager.default.fileExists(atPath: fallbackURL.path),
               FileManager.default.isReadableFile(atPath: fallbackURL.path) {
                return ScopedURLAccess(
                    url: fallbackURL,
                    bookmarkIsStale: true,
                    isAccessingSecurityScopedResource: false
                )
            }

            throw AppShellError.bookmarkResolutionFailed(root.path, error)
        }
    }

    private func makeAccess(for url: URL) throws -> RootAccess {
        do {
            let bookmarkData = try url.bookmarkData(
                options: [.withSecurityScope],
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )

            return RootAccess(
                url: url,
                displayName: displayName(for: url),
                path: url.path,
                bookmarkData: bookmarkData,
                bookmarkIsStale: false
            )
        } catch {
            throw AppShellError.bookmarkCreationFailed(url, error)
        }
    }

    private func displayName(for url: URL) -> String {
        FileManager.default.displayName(atPath: url.path)
    }
}
