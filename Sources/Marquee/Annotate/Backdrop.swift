import AppKit
import SwiftUI

/// A screenshot set on a background: padding, a gradient, color or your wallpaper behind it,
/// rounded corners and a shadow, at a chosen shape (for posts, docs and slides).
struct Backdrop: Equatable, Codable {
    var enabled = false
    var fill: BackdropFill = .gradient(0)
    /// Space around the screenshot, as a share of its longer side.
    var padding: CGFloat = 0.08
    /// Corner radius, as a share of the screenshot's longer side.
    var corners: CGFloat = 0.012
    /// 0 (none) to 1 (strong).
    var shadow: CGFloat = 0.6
    var ratio: BackdropRatio = .auto

    /// The whole picture's size and where the screenshot sits in it, in image points.
    func layout(for image: CGSize) -> (canvas: CGSize, image: CGRect) {
        let long = max(image.width, image.height)
        let pad = (padding * long).rounded()
        var canvas = CGSize(width: image.width + pad * 2, height: image.height + pad * 2)
        if let target = ratio.value {
            // Grow the shorter side until the picture has the chosen shape.
            if canvas.width / canvas.height < target {
                canvas.width = (canvas.height * target).rounded()
            } else {
                canvas.height = (canvas.width / target).rounded()
            }
        }
        let origin = CGPoint(x: ((canvas.width - image.width) / 2).rounded(),
                             y: ((canvas.height - image.height) / 2).rounded())
        return (canvas, CGRect(origin: origin, size: image))
    }

    func cornerRadius(for image: CGSize) -> CGFloat { corners * max(image.width, image.height) }

    func shadowRadius(for image: CGSize) -> CGFloat { shadow * min(60, 0.03 * max(image.width, image.height)) }

    // MARK: Remembering the last style

    private static let key = "annotateBackdrop"

    /// The style used last time, switched off: a plain screenshot stays plain until you ask.
    static var saved: Backdrop {
        guard let data = UserDefaults.standard.data(forKey: key),
              var style = try? JSONDecoder().decode(Backdrop.self, from: data) else { return Backdrop() }
        style.enabled = false
        return style
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }
}

enum BackdropRatio: String, CaseIterable, Identifiable, Codable {
    case auto, square, standard, wide

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto: return "Auto"
        case .square: return "1:1"
        case .standard: return "4:3"
        case .wide: return "16:9"
        }
    }

    /// Width divided by height, or nil to follow the screenshot.
    var value: CGFloat? {
        switch self {
        case .auto: return nil
        case .square: return 1
        case .standard: return 4.0 / 3.0
        case .wide: return 16.0 / 9.0
        }
    }
}

/// What fills the space behind the screenshot.
enum BackdropFill: Equatable, Codable, Hashable {
    case gradient(Int)
    case solid(Int)
    /// The desktop picture of the main display.
    case wallpaper

    struct Gradient {
        let name: String
        let from: Color
        let to: Color
    }

    static let gradients: [Gradient] = [
        Gradient(name: "Marquee", from: Color(hex: 0xFFCF1A), to: Color(hex: 0xFF8A00)),
        Gradient(name: "Sky", from: Color(hex: 0x4FACFE), to: Color(hex: 0x00F2FE)),
        Gradient(name: "Lavender", from: Color(hex: 0xA18CD1), to: Color(hex: 0xFBC2EB)),
        Gradient(name: "Sunset", from: Color(hex: 0xFA709A), to: Color(hex: 0xFEE140)),
        Gradient(name: "Mint", from: Color(hex: 0x43E97B), to: Color(hex: 0x38F9D7)),
        Gradient(name: "Ocean", from: Color(hex: 0x2E3192), to: Color(hex: 0x1BFFFF)),
        Gradient(name: "Rose", from: Color(hex: 0xF093FB), to: Color(hex: 0xF5576C)),
        Gradient(name: "Graphite", from: Color(hex: 0x232526), to: Color(hex: 0x414345)),
    ]

    static let solids: [(name: String, color: Color)] = [
        ("White", .white),
        ("Light Gray", Color(hex: 0xE9E9EE)),
        ("Black", Color(hex: 0x1C1C1E)),
    ]

    var name: String {
        switch self {
        case .gradient(let i): return Self.gradients.indices.contains(i) ? Self.gradients[i].name : "Gradient"
        case .solid(let i): return Self.solids.indices.contains(i) ? Self.solids[i].name : "Color"
        case .wallpaper: return "Wallpaper"
        }
    }

    /// The fill as a view, sized by its container.
    @ViewBuilder
    func view(wallpaper: NSImage?) -> some View {
        switch self {
        case .gradient(let i):
            let g = Self.gradients[Self.gradients.indices.contains(i) ? i : 0]
            LinearGradient(colors: [g.from, g.to], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .solid(let i):
            Self.solids[Self.solids.indices.contains(i) ? i : 0].color
        case .wallpaper:
            if let wallpaper {
                Image(nsImage: wallpaper).resizable().aspectRatio(contentMode: .fill)
            } else {
                Self.gradients[0].view
            }
        }
    }

    /// The current desktop picture, if macOS will tell us.
    @MainActor
    static func loadWallpaper() -> NSImage? {
        guard let screen = NSScreen.main, let url = NSWorkspace.shared.desktopImageURL(for: screen) else { return nil }
        return NSImage(contentsOf: url)
    }
}

private extension BackdropFill.Gradient {
    var view: LinearGradient {
        LinearGradient(colors: [from, to], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

extension Color {
    /// A color from 0xRRGGBB.
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

/// The screenshot (`content`, image-sized) on its backdrop, drawn at `scale`. The editor uses it
/// with the live canvas inside, and the export with the finished image, so both look the same.
struct BackdropFrame<Content: View>: View {
    let style: Backdrop
    let imageSize: CGSize
    let scale: CGFloat
    let wallpaper: NSImage?
    @ViewBuilder var content: Content

    var body: some View {
        let layout = style.layout(for: imageSize)
        let shape = RoundedRectangle(cornerRadius: style.cornerRadius(for: imageSize) * scale, style: .continuous)
        let radius = style.shadowRadius(for: imageSize) * scale
        ZStack(alignment: .topLeading) {
            style.fill.view(wallpaper: wallpaper)
                .frame(width: layout.canvas.width * scale, height: layout.canvas.height * scale)
                .clipped()
            content
                .frame(width: imageSize.width * scale, height: imageSize.height * scale)
                .clipShape(shape)
                .background(shape.fill(Color.black).shadow(color: .black.opacity(style.shadow > 0 ? 0.35 : 0),
                                                         radius: radius, y: radius * 0.35))
                .offset(x: layout.image.minX * scale, y: layout.image.minY * scale)
        }
        .frame(width: layout.canvas.width * scale, height: layout.canvas.height * scale, alignment: .topLeading)
    }
}

/// The Background inspector beside the editor's canvas: fill, padding, corners, shadow and shape.
struct BackdropInspector: View {
    @ObservedObject var document: AnnotationDocument

    private var fills: [BackdropFill] {
        BackdropFill.gradients.indices.map(BackdropFill.gradient)
            + BackdropFill.solids.indices.map(BackdropFill.solid)
            + [.wallpaper]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Background").font(.headline)
                Spacer()
                Button {
                    document.backdrop.enabled = false
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help("Remove the background (B)")
                .accessibilityLabel("Remove the background")
            }

            LazyVGrid(columns: Array(repeating: GridItem(.fixed(30), spacing: 8), count: 6), alignment: .leading, spacing: 8) {
                ForEach(fills, id: \.self) { fill in
                    swatch(fill)
                }
            }

            slider("Padding", value: $document.backdrop.padding, in: 0...0.25)
            slider("Corners", value: $document.backdrop.corners, in: 0...0.04)
            slider("Shadow", value: $document.backdrop.shadow, in: 0...1)

            VStack(alignment: .leading, spacing: 6) {
                Text("Shape").font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                Picker("Shape", selection: $document.backdrop.ratio) {
                    ForEach(BackdropRatio.allCases) { ratio in
                        Text(ratio.title).tag(ratio)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
        .padding(16)
        .glassSurface(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func swatch(_ fill: BackdropFill) -> some View {
        let selected = document.backdrop.fill == fill
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        return Button {
            document.backdrop.fill = fill
        } label: {
            Group {
                if fill == .wallpaper {
                    ZStack {
                        Color.primary.opacity(0.08)
                        Image(systemName: "photo").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                    }
                } else {
                    fill.view(wallpaper: nil)
                }
            }
            .frame(width: 30, height: 30)
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(0.15)))
            .padding(2)
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.accentColor, lineWidth: selected ? 2 : 0))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(fill.name)
        .accessibilityLabel(fill.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func slider(_ title: String, value: Binding<CGFloat>, in range: ClosedRange<CGFloat>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
            Slider(value: value, in: range)
                .controlSize(.small)
                .accessibilityLabel(title)
        }
    }
}
