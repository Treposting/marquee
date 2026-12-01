import XCTest
@testable import Marquee

@MainActor
final class ImageFileEditorTests: XCTestCase {
    func testEditedCopyName() {
        XCTAssertEqual(ImageFileEditor.editedName(for: URL(fileURLWithPath: "/Users/me/Diagram.jpg")), "Diagram (edited).png")
        XCTAssertEqual(ImageFileEditor.editedName(for: URL(fileURLWithPath: "/tmp/shot.v2.png")), "shot.v2 (edited).png")
    }

    func testOnlyImageFilesOpen() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let png = dir.appendingPathComponent("photo.png")
        let heic = dir.appendingPathComponent("photo.heic")
        let text = dir.appendingPathComponent("notes.txt")
        for url in [png, heic, text] { try Data([0]).write(to: url) }
        XCTAssertTrue(ImageFileEditor.isImage(png))
        XCTAssertTrue(ImageFileEditor.isImage(heic))
        XCTAssertFalse(ImageFileEditor.isImage(text))
        XCTAssertFalse(ImageFileEditor.isImage(URL(string: "https://example.com/a.png")!))
    }
}
