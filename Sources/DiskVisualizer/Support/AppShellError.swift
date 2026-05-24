import Foundation

struct PresentedAppError: Identifiable {
    let id = UUID()
    let title: String
    let message: String

    init(title: String, message: String) {
        self.title = title
        self.message = message
    }

    init(error: Error) {
        if let localizedError = error as? LocalizedError {
            self.title = localizedError.errorDescription ?? "DiskVisualizer Error"
            self.message = localizedError.recoverySuggestion ?? localizedError.failureReason ?? error.localizedDescription
        } else {
            self.title = "DiskVisualizer Error"
            self.message = error.localizedDescription
        }
    }
}

enum AppShellError: LocalizedError {
    case userCancelled
    case noSelectedRoot
    case missingRoot(String)
    case permissionDenied(URL)
    case bookmarkCreationFailed(URL, Error)
    case bookmarkResolutionFailed(String, Error)
    case finderRevealFailed(URL)

    var errorDescription: String? {
        switch self {
        case .userCancelled:
            "Operation Cancelled"
        case .noSelectedRoot:
            "No Root Selected"
        case .missingRoot:
            "Root Not Found"
        case .permissionDenied:
            "Permission Required"
        case .bookmarkCreationFailed:
            "Could Not Save Folder Permission"
        case .bookmarkResolutionFailed:
            "Could Not Reopen Folder Permission"
        case .finderRevealFailed:
            "Could Not Reveal in Finder"
        }
    }

    var failureReason: String? {
        switch self {
        case .userCancelled:
            nil
        case .noSelectedRoot:
            "There is no selected folder or volume."
        case .missingRoot(let path):
            "The saved root no longer exists at \(path)."
        case .permissionDenied(let url):
            "DiskVisualizer does not currently have permission to access \(url.path)."
        case .bookmarkCreationFailed(let url, let error):
            "The system could not create a security-scoped bookmark for \(url.path): \(error.localizedDescription)"
        case .bookmarkResolutionFailed(let path, let error):
            "The saved permission for \(path) could not be resolved: \(error.localizedDescription)"
        case .finderRevealFailed(let url):
            "Finder could not reveal \(url.path)."
        }
    }

    var recoverySuggestion: String? {
        switch self {
        case .userCancelled:
            nil
        case .noSelectedRoot:
            "Open a folder or volume, then try again."
        case .missingRoot:
            "Reconnect the volume or remove the saved root from recents."
        case .permissionDenied:
            "Open the folder or volume again to renew access."
        case .bookmarkCreationFailed:
            "Choose the folder again. If the app is sandboxed, make sure user-selected file access is enabled."
        case .bookmarkResolutionFailed:
            "Open the folder or volume again to refresh the saved permission."
        case .finderRevealFailed:
            "Open Finder manually and navigate to the saved path."
        }
    }
}
