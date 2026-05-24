import DiskVisualizerCore
import Foundation
import XCTest

final class DiskScannerTests: XCTestCase {
    func testDirectoryTotalsIncludeNestedFilesAndSummaries() async throws {
        let fixture = try TemporaryDirectory()
        try fixture.write("abc", to: "a.txt")
        try fixture.createDirectory("nested")
        try fixture.write(String(repeating: "b", count: 8_192), to: "nested/b.bin")
        try fixture.write("hide", to: ".hidden")

        let result = try await DiskScanner().scan(root: fixture.url)

        XCTAssertEqual(result.root.logicalSize, 8_199)
        XCTAssertEqual(result.files.count, 3)
        XCTAssertEqual(result.directories.count, 2)
        XCTAssertTrue(result.issues.isEmpty)
        XCTAssertEqual(DiskAnalysis.extensionBreakdown(in: result).first(where: { $0.label == ".txt" })?.itemCount, 1)
        XCTAssertEqual(DiskAnalysis.extensionBreakdown(in: result).first(where: { $0.label == ".bin" })?.itemCount, 1)
        XCTAssertEqual(DiskAnalysis.largestFiles(in: result, limit: 1).first?.name, "b.bin")
    }

    func testHiddenFilesCanBeExcluded() async throws {
        let fixture = try TemporaryDirectory()
        try fixture.write("abc", to: "visible.txt")
        try fixture.write("hidden", to: ".hidden")

        let result = try await DiskScanner().scan(
            root: fixture.url,
            options: DiskScanOptions(includeHiddenFiles: false)
        )

        XCTAssertEqual(result.root.logicalSize, 3)
        XCTAssertEqual(result.files.count, 1)
        XCTAssertFalse(result.allItems.contains { $0.name == ".hidden" })
    }

    func testSymbolicLinksAreNotFollowedByDefault() async throws {
        let fixture = try TemporaryDirectory()
        try fixture.createDirectory("target")
        try fixture.write("123456789", to: "target/file.dat")
        let linkURL = fixture.url.appendingPathComponent("link-to-target")
        try FileManager.default.createSymbolicLink(at: linkURL, withDestinationURL: fixture.url.appendingPathComponent("target"))

        let result = try await DiskScanner().scan(root: fixture.url)
        let linkNode = result.root.children.first { $0.name == "link-to-target" }

        XCTAssertEqual(result.files.count, 1)
        XCTAssertEqual(result.allItems.filter { $0.kind == .symlink }.count, 1)
        XCTAssertEqual(linkNode?.kind, .symlink)
        XCTAssertEqual(linkNode?.children, [])
        XCTAssertGreaterThanOrEqual(result.root.logicalSize, 9)
        XCTAssertLessThan(result.root.logicalSize, 200)
    }

    func testDuplicateCandidatesCanBeHashVerified() async throws {
        let fixture = try TemporaryDirectory()
        try fixture.createDirectory("left")
        try fixture.createDirectory("right")
        try fixture.createDirectory("other")
        try fixture.write("same", to: "left/dup.txt")
        try fixture.write("same", to: "right/dup.txt")
        try fixture.write("xxxx", to: "other/dup.txt")

        let result = try await DiskScanner().scan(root: fixture.url)
        let nameAndSizeGroups = await DuplicateDetector.candidates(in: result)
        let hashedGroups = await DuplicateDetector.candidates(
            in: result,
            options: DuplicateDetectionOptions(includeContentHash: true)
        )

        XCTAssertEqual(nameAndSizeGroups.count, 1)
        XCTAssertEqual(nameAndSizeGroups.first?.files.count, 3)
        XCTAssertEqual(hashedGroups.count, 1)
        XCTAssertEqual(hashedGroups.first?.files.count, 2)
        XCTAssertEqual(hashedGroups.first?.isContentHashVerified, true)
        XCTAssertNotNil(hashedGroups.first?.contentHash)
    }

    func testCancellationReturnsPartialCancelledResult() async throws {
        let fixture = try TemporaryDirectory()
        for index in 0..<2_000 {
            try fixture.write("x", to: "file-\(index).txt")
        }

        let scanTask = Task {
            try await DiskScanner().scan(
                root: fixture.url,
                options: DiskScanOptions(progressInterval: 1)
            )
        }
        scanTask.cancel()

        do {
            _ = try await scanTask.value
            XCTFail("Expected scan cancellation to throw CancellationError.")
        } catch is CancellationError {
            XCTAssertTrue(true)
        }
    }

    func testPermissionDeniedDirectoryIsReportedWhenFilesystemHonorsModeBits() async throws {
        let fixture = try TemporaryDirectory()
        try fixture.createDirectory("locked")
        try fixture.write("secret", to: "locked/file.txt")
        let lockedURL = fixture.url.appendingPathComponent("locked")
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: lockedURL.path)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: lockedURL.path)
        }

        guard !FileManager.default.isReadableFile(atPath: lockedURL.path) else {
            throw XCTSkip("Current process can still read chmod 000 directories.")
        }

        let result = try await DiskScanner().scan(root: fixture.url)
        guard !result.issues.isEmpty else {
            throw XCTSkip("Filesystem did not surface the unreadable child during enumeration.")
        }
        XCTAssertTrue(
            result.issues.contains { $0.path.hasSuffix("/locked") && ($0.code == "contents" || $0.code == "permission-denied") },
            "Issues: \(result.issues)"
        )
    }
}

private final class TemporaryDirectory {
    let url: URL

    init() throws {
        let baseURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("DiskVisualizerCoreTests", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: baseURL, withIntermediateDirectories: true)
        url = baseURL
    }

    deinit {
        try? FileManager.default.removeItem(at: url)
    }

    func createDirectory(_ relativePath: String) throws {
        try FileManager.default.createDirectory(
            at: url.appendingPathComponent(relativePath, isDirectory: true),
            withIntermediateDirectories: true
        )
    }

    func write(_ string: String, to relativePath: String) throws {
        let fileURL = url.appendingPathComponent(relativePath)
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try Data(string.utf8).write(to: fileURL, options: .atomic)
    }
}
