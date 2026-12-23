import XCTest
@testable import Marquee

final class HolidaySoundTests: XCTestCase {
    func testDirectAudioAndRadioLinksAreAccepted() {
        XCTAssertNil(HolidaySound.linkProblem("https://example.com/carols.mp3"))
        XCTAssertNil(HolidaySound.linkProblem("  http://radio.example.org:8000/stream  "))
    }

    func testEmptyAndNonWebLinksAreRefused() {
        XCTAssertNotNil(HolidaySound.linkProblem(""))
        XCTAssertNotNil(HolidaySound.linkProblem("carols.mp3"))
        XCTAssertNotNil(HolidaySound.linkProblem("file:///Users/me/carols.mp3"))
    }

    func testMusicAndVideoSitesAreRefused() {
        XCTAssertNotNil(HolidaySound.linkProblem("https://www.youtube.com/watch?v=abc"))
        XCTAssertNotNil(HolidaySound.linkProblem("https://youtu.be/abc"))
        XCTAssertNotNil(HolidaySound.linkProblem("https://music.youtube.com/watch?v=abc"))
        XCTAssertNotNil(HolidaySound.linkProblem("https://open.spotify.com/track/abc"))
    }
}
