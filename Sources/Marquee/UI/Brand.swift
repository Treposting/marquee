import AppKit
import SwiftUI

/// Marquee's brand colors, the same as on the website: coral for selections and the main
/// action, plum for text on coral, and bulb gold for highlights on dark surfaces (where coral
/// would read as the red record dot).
enum Brand {
    static let coralNS = NSColor(srgbRed: 1, green: 0x5A / 255, blue: 0x4E / 255, alpha: 1)
    static let plumNS = NSColor(srgbRed: 0x2B / 255, green: 0x16 / 255, blue: 0x30 / 255, alpha: 1)
    static let bulbNS = NSColor(srgbRed: 1, green: 0xC8 / 255, blue: 0x57 / 255, alpha: 1)

    static let coral = Color(nsColor: coralNS)
    static let plum = Color(nsColor: plumNS)
    static let bulb = Color(nsColor: bulbNS)
}
