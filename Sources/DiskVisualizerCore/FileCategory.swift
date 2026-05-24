import Foundation

public enum FileCategory: String, CaseIterable, Codable, Sendable {
    case applications = "Applications"
    case archives = "Archives"
    case audio = "Audio"
    case code = "Code"
    case documents = "Documents"
    case images = "Images"
    case packages = "Packages"
    case system = "System"
    case video = "Video"
    case other = "Other"

    public var sortOrder: Int {
        switch self {
        case .applications: return 0
        case .documents: return 1
        case .images: return 2
        case .video: return 3
        case .audio: return 4
        case .archives: return 5
        case .code: return 6
        case .packages: return 7
        case .system: return 8
        case .other: return 9
        }
    }

    public static func category(for item: DiskItem) -> FileCategory {
        if item.kind == .package {
            return .packages
        }

        let ext = item.fileExtension
        if ext == "app" {
            return .applications
        }
        if ["zip", "rar", "7z", "tar", "gz", "bz2", "xz", "dmg", "pkg", "iso"].contains(ext) {
            return .archives
        }
        if ["mp3", "m4a", "aac", "wav", "aiff", "flac", "ogg", "opus"].contains(ext) {
            return .audio
        }
        if ["swift", "m", "mm", "h", "hpp", "c", "cc", "cpp", "js", "ts", "tsx", "jsx", "py", "rb", "go", "rs", "java", "kt", "html", "css", "scss", "json", "yaml", "yml", "toml", "xml", "sh"].contains(ext) {
            return .code
        }
        if ["pdf", "doc", "docx", "rtf", "txt", "md", "pages", "key", "numbers", "xls", "xlsx", "ppt", "pptx", "csv"].contains(ext) {
            return .documents
        }
        if ["jpg", "jpeg", "png", "gif", "heic", "heif", "webp", "tiff", "bmp", "raw", "psd", "ai", "sketch"].contains(ext) {
            return .images
        }
        if ["mov", "mp4", "m4v", "avi", "mkv", "webm", "wmv", "flv", "mpeg", "mpg"].contains(ext) {
            return .video
        }
        if ["plist", "framework", "kext", "bundle", "dylib", "so", "a", "o", "lock", "db", "sqlite", "sqlite3"].contains(ext) {
            return .system
        }
        return .other
    }
}
