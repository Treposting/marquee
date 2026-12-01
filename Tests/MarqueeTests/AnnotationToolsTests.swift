import AppKit
import SwiftUI
import XCTest
@testable import Marquee

@MainActor
final class AnnotationToolsTests: XCTestCase {
    private func document() -> AnnotationDocument {
        let image = NSImage(size: NSSize(width: 400, height: 300), flipped: false) { r in
            NSColor.systemTeal.setFill(); r.fill(); return true
        }
        return AnnotationDocument(image: image)
    }

    private func drag(_ doc: AnnotationDocument, _ from: CGPoint, _ to: CGPoint) {
        doc.dragChanged(from: from, to: to)
        doc.dragEnded(at: to)
    }

    func testCropKeepsTheChosenAreaAndUndoes() {
        let doc = document()
        doc.tool = .crop
        drag(doc, CGPoint(x: 50, y: 40), CGPoint(x: 250, y: 140))
        XCTAssertEqual(doc.crop, CGRect(x: 50, y: 40, width: 200, height: 100))
        // While cropping the whole image shows; with another tool only the kept part.
        XCTAssertEqual(doc.displayRect.size, CGSize(width: 400, height: 300))
        doc.tool = .arrow
        XCTAssertEqual(doc.displayRect, CGRect(x: 50, y: 40, width: 200, height: 100))
        XCTAssertEqual(doc.render().size, CGSize(width: 200, height: 100))
        doc.undo()
        XCTAssertNil(doc.crop)
        doc.redo()
        XCTAssertEqual(doc.crop?.width, 200)
    }

    func testCropStaysInsideTheImageAndIgnoresClicks() {
        let doc = document()
        doc.tool = .crop
        drag(doc, CGPoint(x: 300, y: 200), CGPoint(x: 900, y: 900))
        XCTAssertEqual(doc.crop, CGRect(x: 300, y: 200, width: 100, height: 100))
        drag(doc, CGPoint(x: 10, y: 10), CGPoint(x: 12, y: 12))
        XCTAssertEqual(doc.crop, CGRect(x: 300, y: 200, width: 100, height: 100), "a click keeps the crop")
        doc.resetCrop()
        XCTAssertNil(doc.crop)
    }

    func testMagnifierIsRoundAndSpotlightIsABox() {
        let doc = document()
        doc.tool = .magnify
        drag(doc, CGPoint(x: 100, y: 100), CGPoint(x: 160, y: 120))
        let lens = doc.annotations.last
        XCTAssertEqual(lens?.rect.width, 60)
        XCTAssertEqual(lens?.rect.height, 60)
        doc.tool = .spotlight
        drag(doc, CGPoint(x: 10, y: 10), CGPoint(x: 90, y: 50))
        XCTAssertEqual(doc.annotations.last?.tool, .spotlight)
        XCTAssertTrue(doc.annotations.last?.isBoxShaped ?? false)
    }

    func testBoxedTextReadsOnItsColor() {
        XCTAssertEqual(AnnotationRenderer.contrastingText(on: .yellow), Color(red: 0.1, green: 0.1, blue: 0.11))
        XCTAssertEqual(AnnotationRenderer.contrastingText(on: .blue), .white)
        let boxed = Annotation(tool: .text, color: .red, lineWidth: 5, points: [CGPoint(x: 20, y: 20)], text: "Hi", boxed: true)
        let plain = Annotation(tool: .text, color: .red, lineWidth: 5, points: [CGPoint(x: 20, y: 20)], text: "Hi")
        XCTAssertGreaterThan(boxed.bounds.width, plain.bounds.width)
    }
}
