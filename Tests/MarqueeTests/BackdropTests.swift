import XCTest
@testable import Marquee

final class BackdropTests: XCTestCase {
    func testPaddingAroundTheScreenshot() {
        let style = Backdrop(enabled: true, padding: 0.1)
        let (canvas, image) = style.layout(for: CGSize(width: 800, height: 400))
        XCTAssertEqual(canvas, CGSize(width: 960, height: 560))
        XCTAssertEqual(image, CGRect(x: 80, y: 80, width: 800, height: 400))
    }

    func testFixedShapesGrowTheShorterSide() {
        var style = Backdrop(enabled: true, padding: 0)
        style.ratio = .square
        let square = style.layout(for: CGSize(width: 800, height: 400))
        XCTAssertEqual(square.canvas, CGSize(width: 800, height: 800))
        XCTAssertEqual(square.image.origin, CGPoint(x: 0, y: 200))

        style.ratio = .wide
        let wide = style.layout(for: CGSize(width: 300, height: 600))
        XCTAssertEqual(wide.canvas.height, 600)
        XCTAssertEqual(wide.canvas.width, 1067)
        XCTAssertEqual(wide.image.minX, 384)
    }

    func testStyleRoundTripsAndStartsOff() throws {
        var style = Backdrop(enabled: true, fill: .solid(2), padding: 0.05, corners: 0.02, shadow: 0.3, ratio: .standard)
        let decoded = try JSONDecoder().decode(Backdrop.self, from: JSONEncoder().encode(style))
        XCTAssertEqual(decoded, style)
        style.enabled = false
        XCTAssertNotEqual(decoded, style)
    }
}
