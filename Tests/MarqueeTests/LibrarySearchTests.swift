import XCTest
@testable import Marquee

final class LibrarySearchTests: XCTestCase {
    private func item(_ text: String?) -> Marquee.LibraryItem {
        Marquee.LibraryItem(id: UUID(), fileName: "a.png", isVideo: false, date: Date(), text: text)
    }

    func testMatchesIgnoringCaseAndAccents() {
        XCTAssertTrue(LibrarySearch.matches(item("Résumé draft\nDeploy failed: exit 1"), "deploy FAILED"))
        XCTAssertTrue(LibrarySearch.matches(item("Résumé draft"), "resume"))
        XCTAssertFalse(LibrarySearch.matches(item("Invoice"), "receipt"))
        XCTAssertFalse(LibrarySearch.matches(item(nil), "anything"), "not read yet")
        XCTAssertTrue(LibrarySearch.matches(item(nil), "  "), "an empty search shows everything")
    }

    func testSnippetShowsTheMatchingLine() {
        let text = "Header\nError: the build failed at step 3\nFooter"
        XCTAssertEqual(LibrarySearch.snippet(in: text, for: "build"), "Error: the build failed at step 3")
        XCTAssertNil(LibrarySearch.snippet(in: text, for: "missing"))
        let long = String(repeating: "a", count: 100) + " needle " + String(repeating: "b", count: 100)
        let snippet = LibrarySearch.snippet(in: long, for: "needle", length: 40)
        XCTAssertEqual(snippet?.hasPrefix("…"), true)
        XCTAssertEqual(snippet?.hasSuffix("…"), true)
        XCTAssertTrue(snippet?.contains("needle") ?? false)
    }

    func testOldLibrariesStillLoad() throws {
        let json = #"[{"id":"5D2D5E3C-0A0B-4C3A-9F5E-1D2C3B4A5F60","fileName":"a.png","isVideo":false,"date":0}]"#
        let items = try JSONDecoder().decode([Marquee.LibraryItem].self, from: Data(json.utf8))
        XCTAssertNil(items.first?.text)
    }
}
