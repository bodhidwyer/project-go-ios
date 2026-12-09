import XCTest
@testable import ProjectGo

final class RecordFileTests: XCTestCase {
    private struct Row: Codable, Equatable {
        var name: String
    }

    func testNoFileYetIsAnEmptyList() throws {
        let file = RecordFile<Row>(url: try temporaryFile("rows.json"))
        XCTAssertEqual(try file.load(), [])
    }

    func testSavedRowsComeBack() throws {
        let file = RecordFile<Row>(url: try temporaryFile("rows.json"))
        try file.save([Row(name: "a"), Row(name: "b")])
        XCTAssertEqual(try file.load(), [Row(name: "a"), Row(name: "b")])
    }

    func testAFileThatNoLongerDecodesIsKeptAsideAndSavingCarriesOn() throws {
        let url = try temporaryFile("rows.json")
        let folder = url.deletingLastPathComponent().path(percentEncoded: false)
        try Data("not json".utf8).write(to: url)
        let file = RecordFile<Row>(url: url)

        XCTAssertEqual(try file.load(), [])
        let kept = try FileManager.default.contentsOfDirectory(atPath: folder)
        XCTAssertEqual(kept.count, 1)
        XCTAssertTrue(kept[0].hasPrefix("rows.unreadable-"), kept[0])

        try file.save([Row(name: "fresh")])
        XCTAssertEqual(try file.load(), [Row(name: "fresh")])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder).count, 2)
    }

    func testInMemoryNeverTouchesDisk() throws {
        let file = RecordFile<Row>.inMemory
        try file.save([Row(name: "a")])
        XCTAssertEqual(try file.load(), [])
    }
}

extension XCTestCase {
    /// A path inside a fresh temporary folder that's deleted when the test ends.
    func temporaryFile(_ name: String) throws -> URL {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "ProjectGoTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return folder.appending(path: name, directoryHint: .notDirectory)
    }
}
