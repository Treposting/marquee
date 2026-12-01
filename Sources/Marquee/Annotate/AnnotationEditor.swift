import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// The annotation editor's window, for a capture or for an image file (`source`). For a file,
/// the window is titled with its name, Save suggests an edited copy beside it, and closing
/// with marks that weren't saved asks first.
@MainActor
final class AnnotationWindowController: NSObject, NSWindowDelegate {
    private let document: AnnotationDocument
    private let source: URL?
    private let onDone: (NSImage) -> Void
    private var window: NSWindow?
    /// The marks as last saved (or as opened), to tell whether closing loses work.
    private var savedAnnotations: [Annotation] = []
    var onClose: (() -> Void)?

    init(image: NSImage, source: URL? = nil, onDone: @escaping (NSImage) -> Void) {
        self.document = AnnotationDocument(image: image)
        self.source = source
        self.onDone = onDone
        super.init()
    }

    private var hasUnsavedMarks: Bool {
        source != nil && document.annotations != savedAnnotations
    }

    func present() {
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        // Never narrower than the toolbar, however small the image is.
        let minWidth = AnnotationEditorView.minWidth
        let width = max(min(max(document.size.width + 80, minWidth), screen.width * 0.88), minWidth)
        let height = min(max(document.size.height + 180, 560), screen.height * 0.88)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: width, height: height),
            styleMask: [.titled, .closable, .resizable, .miniaturizable, .fullSizeContentView],
            backing: .buffered, defer: false
        )
        window.title = source?.lastPathComponent ?? "Annotate"
        window.representedURL = source
        // The floating glass toolbar takes the place of a title bar.
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.minSize = NSSize(width: AnnotationEditorView.minWidth, height: 520)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentViewController = NSHostingController(rootView: AnnotationEditorView(
            document: document,
            onCopy: { [weak self] in self?.copy() },
            onSave: { [weak self] in self?.saveAs() },
            onDone: { [weak self] in self?.finish() }
        ))
        window.setContentSize(NSSize(width: width, height: height))
        window.centerOnActiveScreen()
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func copy() {
        let image = document.render()
        image.copyToPasteboard()
        onDone(image)
        Sounds.play(.copy)
        Toast.show("Copied to clipboard")
    }

    /// Saves a PNG where you choose; for a file, an edited copy beside the original is
    /// suggested. `then` runs after a successful save (closing the window, say).
    private func saveAs(then: (@MainActor () -> Void)? = nil) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        if let source {
            panel.nameFieldStringValue = ImageFileEditor.editedName(for: source)
            panel.directoryURL = source.deletingLastPathComponent()
        } else {
            panel.nameFieldStringValue = Capture.fileName(for: Date())
            panel.directoryURL = Preferences.saveFolder
        }
        guard let window else { return }
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK else { return }
            Task { @MainActor in
                guard let self, let url = panel.url else { return }
                let image = self.document.render()
                do {
                    guard let data = image.pngData else { throw CocoaError(.fileWriteUnknown) }
                    try data.write(to: url, options: .atomic)
                } catch {
                    Toast.show("Couldn't save: \(error.localizedDescription)")
                    return
                }
                self.savedAnnotations = self.document.annotations
                self.onDone(image)
                Toast.show("Saved \(url.lastPathComponent)")
                then?()
            }
        }
    }

    private func finish() {
        onDone(document.render())
        // performClose, so a file with unsaved marks asks before closing.
        if source != nil { window?.performClose(nil) } else { window?.close() }
    }

    /// For an image file with unsaved marks: Save…, Don't Save or Cancel, like any Mac document.
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard hasUnsavedMarks, let source else { return true }
        let alert = NSAlert()
        alert.messageText = "Save your changes to “\(source.lastPathComponent)”?"
        alert.informativeText = "Your marks are lost if you don't save them. The original image isn't changed either way."
        alert.addButton(withTitle: "Save…")
        alert.addButton(withTitle: "Don't Save")
        alert.addButton(withTitle: "Cancel")
        alert.beginSheetModal(for: sender) { [weak self] response in
            Task { @MainActor in
                guard let self else { return }
                switch response {
                case .alertFirstButtonReturn:
                    self.saveAs { sender.close() }
                case .alertSecondButtonReturn:
                    self.savedAnnotations = self.document.annotations
                    sender.close()
                default:
                    break
                }
            }
        }
        return false
    }

    func windowWillClose(_ notification: Notification) {
        onClose?()
    }
}

@MainActor
struct AnnotationEditorView: View {
    @ObservedObject var document: AnnotationDocument
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var onCopy: () -> Void
    var onSave: () -> Void
    var onDone: () -> Void

    private struct Swatch: Identifiable {
        let name: String
        let color: Color
        var id: String { name }
    }

    private static let swatches: [Swatch] = [
        Swatch(name: "Red", color: .red), Swatch(name: "Orange", color: .orange),
        Swatch(name: "Yellow", color: .yellow), Swatch(name: "Green", color: .green),
        Swatch(name: "Blue", color: .blue), Swatch(name: "Purple", color: .purple),
        Swatch(name: "Black", color: .black), Swatch(name: "White", color: .white),
    ]

    /// Stroke sizes offered as three dots.
    private static let widths: [CGFloat] = [3, 6, 11]

    /// Wide enough for the full toolbar plus room for the window buttons.
    static let minWidth: CGFloat = 1130

    /// The Background inspector's width, beside the canvas.
    static let inspectorWidth: CGFloat = 248

    /// Room above and below the canvas for the floating bars.
    private static let topClearance: CGFloat = 72
    private static let bottomClearance: CGFloat = 64

    var body: some View {
        // The canvas fills the window; the controls float over it on glass, as in macOS 26/27.
        // Tools sit on top, and the size and Copy / Save / Done along the bottom, so every
        // control fits however small the image is.
        ZStack {
            GeometryReader { geo in
                // The cropped part (or, while cropping, the whole image).
                let size = document.displayRect.size
                let backdrop = document.backdrop
                // With a background on, the whole framed picture has to fit, beside the inspector.
                let shown = backdrop.enabled ? backdrop.layout(for: size).canvas : size
                let side = backdrop.enabled ? Self.inspectorWidth + 24 : 0
                let available = CGSize(width: geo.size.width - 64 - side,
                                       height: geo.size.height - Self.topClearance - Self.bottomClearance - 8)
                let scale = max(min(1, available.width / shown.width, available.height / shown.height), 0.05)
                Group {
                    if backdrop.enabled {
                        BackdropFrame(style: backdrop, imageSize: size, scale: scale, wallpaper: document.wallpaper) {
                            canvas(scale: scale)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .shadow(color: .black.opacity(0.18), radius: 14, y: 4)
                    } else {
                        canvas(scale: scale)
                            .frame(width: size.width * scale, height: size.height * scale)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(.black.opacity(0.12)))
                            .shadow(color: .black.opacity(0.22), radius: 18, y: 6)
                    }
                }
                    .position(x: (geo.size.width - side) / 2,
                              y: Self.topClearance + (geo.size.height - Self.topClearance - Self.bottomClearance) / 2)
                    .overlay(alignment: .bottom) {
                        HStack(spacing: 12) {
                            Text("\(Int(shown.width)) × \(Int(shown.height))  ·  \(Int((scale * 100).rounded()))%")
                                .font(.system(size: 11, weight: .medium).monospacedDigit())
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 12)
                                .frame(height: 28)
                                .glassSurface(Capsule())
                                .accessibilityLabel("Image \(Int(shown.width)) by \(Int(shown.height)), shown at \(Int((scale * 100).rounded())) percent")
                            backgroundToggle
                            Spacer(minLength: 8)
                            actions
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 14)
                    }
                    .overlay(alignment: .topTrailing) {
                        if backdrop.enabled {
                            BackdropInspector(document: document)
                                .frame(width: Self.inspectorWidth)
                                .padding(.top, Self.topClearance)
                                .padding(.trailing, 16)
                                .transition(.move(edge: .trailing).combined(with: .opacity))
                        }
                    }
            }
            .background(
                LinearGradient(colors: [Color(nsColor: .underPageBackgroundColor), Color(nsColor: .windowBackgroundColor)],
                               startPoint: .top, endPoint: .bottom)
            )

            VStack {
                HStack(spacing: 12) {
                    // Room for the window's close, minimize and zoom buttons.
                    Color.clear.frame(width: 64, height: 1)
                    Spacer(minLength: 0)
                    tools
                    Spacer(minLength: 0)
                    Color.clear.frame(width: 64, height: 1)
                }
                .padding(.top, 12)
                .padding(.horizontal, 14)
                Spacer()
            }

            // ⌫ removes the selected shape.
            Button("Delete") { document.deleteSelected() }
                .keyboardShortcut(.delete, modifiers: [])
                .disabled(document.selectedID == nil)
                .opacity(0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .frame(minWidth: Self.minWidth, minHeight: 520)
    }

    /// Tools, then what applies to the current tool, then undo, on one glass capsule.
    private var tools: some View {
        HStack(spacing: 10) {
            HStack(spacing: 2) {
                ForEach(AnnotationTool.allCases) { tool in
                    ToolButton(tool: tool, selected: document.tool == tool) { document.tool = tool }
                }
            }
            divider
            switch document.tool {
            case .pixelate:
                redactStyles
            case .select:
                selectOptions
            case .crop:
                cropOptions
            case .spotlight:
                hint("Drag over what to keep in focus; the rest is dimmed")
            case .magnify:
                hint("Drag a circle to zoom in on that spot")
            case .text:
                colorsAndSizes
                divider
                textOptions
            default:
                colorsAndSizes
            }
            divider
            HStack(spacing: 2) {
                IconButton(symbol: "arrow.uturn.backward", help: "Undo (⌘Z)") { document.undo() }
                    .keyboardShortcut("z", modifiers: .command)
                    .disabled(!document.canUndo)
                IconButton(symbol: "arrow.uturn.forward", help: "Redo (⇧⌘Z)") { document.redo() }
                    .keyboardShortcut("z", modifiers: [.command, .shift])
                    .disabled(!document.canRedo)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 46)
        .glassSurface(Capsule())
        .animation(.easeOut(duration: 0.15), value: document.tool)
    }

    @ViewBuilder
    private var colorsAndSizes: some View {
        HStack(spacing: 5) {
            ForEach(Self.swatches) { swatch in
                Button { document.color = swatch.color } label: {
                    Circle()
                        .fill(swatch.color)
                        .frame(width: 16, height: 16)
                        .overlay(Circle().strokeBorder(.black.opacity(0.18), lineWidth: 0.5))
                        .padding(3)
                        .overlay(Circle().strokeBorder(Color.accentColor, lineWidth: document.color == swatch.color ? 2 : 0))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help(swatch.name)
                .accessibilityLabel(swatch.name)
                .accessibilityAddTraits(document.color == swatch.color ? .isSelected : [])
            }
            ColorPicker("Custom color", selection: $document.color)
                .labelsHidden()
                .frame(width: 26)
                .help("Custom color")
        }
        divider
        HStack(spacing: 2) {
            ForEach(Self.widths, id: \.self) { width in
                let selected = abs(document.lineWidth - width) < 0.5
                Button { document.lineWidth = width } label: {
                    Circle()
                        .fill(Color.primary.opacity(selected ? 0.9 : 0.45))
                        .frame(width: 4 + width * 0.9, height: 4 + width * 0.9)
                        .frame(width: 26, height: 30)
                        .background(Circle().fill(Color.accentColor.opacity(selected ? 0.2 : 0)).frame(width: 26, height: 26))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(width < 4 ? "Thin" : width < 8 ? "Medium" : "Thick")
                .accessibilityLabel(width < 4 ? "Thin" : width < 8 ? "Medium" : "Thick")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    /// Pixelate, smooth blur or a solid block. Changing it restyles the selected redaction.
    private var redactStyles: some View {
        HStack(spacing: 4) {
            ForEach(RedactStyle.allCases) { style in
                let on = document.redactStyle == style
                Button { document.redactStyle = style } label: {
                    Label(style.title, systemImage: style.symbol)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(on ? Color.white : Color.primary)
                        .padding(.horizontal, 10)
                        .frame(height: 30)
                        .background(Capsule().fill(on ? Color.accentColor : Color.primary.opacity(0.06)))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .help(style.help)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .fixedSize()
    }

    private func hint(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .fixedSize()
    }

    /// Crop: drag the area to keep; Reset shows the whole image again.
    private var cropOptions: some View {
        HStack(spacing: 8) {
            hint(document.crop.map { "\(Int($0.width)) × \(Int($0.height)) kept · drag again to change" }
                 ?? "Drag over the area to keep")
            Button("Reset") { document.resetCrop() }
                .controlSize(.small)
                .disabled(document.crop == nil)
                .help("Keep the whole image again")
        }
    }

    /// Plain text, or text on a rounded box of its color.
    private var textOptions: some View {
        Toggle(isOn: $document.textBoxed) {
            Label("Box", systemImage: "character.textbox")
                .font(.system(size: 12, weight: .semibold))
        }
        .toggleStyle(.button)
        .controlSize(.small)
        .help("Put new text on a box of its color, so it reads on any background")
    }

    private var selectOptions: some View {
        HStack(spacing: 8) {
            Text(document.selectedID == nil ? "Click a shape to move it" : "Drag to move, corners to resize")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize()
            IconButton(symbol: "trash", help: "Delete the selected shape (⌫)") { document.deleteSelected() }
                .disabled(document.selectedID == nil)
        }
    }

    /// Sets the screenshot on a background (padding, a fill, corners and a shadow), or takes it off.
    private var backgroundToggle: some View {
        let on = document.backdrop.enabled
        return Button {
            withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.86)) {
                document.backdrop.enabled.toggle()
            }
        } label: {
            Label("Background", systemImage: "photo.artframe")
                .font(.system(size: 12, weight: .semibold))
        }
        .glassButtonStyle()
        .tint(on ? .accentColor : nil)
        .controlSize(.large)
        .keyboardShortcut("b", modifiers: [])
        .help(on ? "Remove the background (B)" : "Set the screenshot on a background (B)")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// Copy, Save… and Done.
    private var actions: some View {
        GlassGroup(spacing: 8) {
            HStack(spacing: 8) {
                Button(action: onCopy) { Label("Copy", systemImage: "doc.on.doc") }
                    .keyboardShortcut("c", modifiers: .command)
                    .glassButtonStyle()
                    .help("Copy the annotated image (⌘C)")
                Button(action: onSave) { Label("Save…", systemImage: "square.and.arrow.down") }
                    .keyboardShortcut("s", modifiers: .command)
                    .glassButtonStyle()
                    .help("Save as PNG (⌘S)")
                Button("Done", action: onDone)
                    .keyboardShortcut(.return, modifiers: .command)
                    .glassButtonStyle(prominent: true)
                    .help("Keep the changes and close (⌘↩)")
            }
            .labelStyle(.iconOnly)
            .controlSize(.large)
        }
    }

    private var divider: some View {
        Rectangle().fill(Color.primary.opacity(0.14)).frame(width: 1, height: 22)
    }

    private func canvas(scale: CGFloat) -> some View {
        let size = document.size
        let shown = document.displayRect
        let base = Image(nsImage: document.baseImage)
        let hidden = document.hidden
        let annotations = document.visibleAnnotations
        let selected = document.selected
        let cropping = document.tool == .crop ? document.crop : nil
        return Canvas { ctx, _ in
            ctx.scaleBy(x: scale, y: scale)
            ctx.translateBy(x: -shown.minX, y: -shown.minY)
            ctx.draw(base, in: CGRect(origin: .zero, size: size))
            AnnotationRenderer.draw(annotations, in: ctx, imageSize: size, hidden: hidden)
            // While cropping: dim what's cut off and outline what's kept. Editor only.
            if let cropping {
                var outside = Path(CGRect(origin: .zero, size: size))
                outside.addRect(cropping)
                ctx.fill(outside, with: .color(.black.opacity(0.5)), style: FillStyle(eoFill: true))
                ctx.stroke(Path(cropping), with: .color(.white), style: StrokeStyle(lineWidth: 1.5 / scale, dash: [6 / scale, 4 / scale]))
            }
            // The selected shape's outline and corner handles. Editor only, never exported.
            if let selected {
                let box = selected.bounds.insetBy(dx: -4 / scale, dy: -4 / scale)
                ctx.stroke(Path(box), with: .color(.accentColor),
                           style: StrokeStyle(lineWidth: 1.5 / scale, dash: [5 / scale, 3 / scale]))
                if selected.isBoxShaped {
                    let r = selected.rect
                    let handle = 9 / scale
                    for corner in [CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY),
                                   CGPoint(x: r.minX, y: r.maxY), CGPoint(x: r.maxX, y: r.maxY)] {
                        let dot = CGRect(x: corner.x - handle / 2, y: corner.y - handle / 2, width: handle, height: handle)
                        ctx.fill(Path(ellipseIn: dot), with: .color(.white))
                        ctx.stroke(Path(ellipseIn: dot), with: .color(.accentColor), lineWidth: 1.5 / scale)
                    }
                }
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    document.dragChanged(from: value.startLocation.scaled(1 / scale).offset(by: shown.origin),
                                         to: value.location.scaled(1 / scale).offset(by: shown.origin))
                }
                .onEnded { value in
                    document.dragEnded(at: value.location.scaled(1 / scale).offset(by: shown.origin))
                }
        )
    }
}

private extension CGPoint {
    func scaled(_ s: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }
    func offset(by o: CGPoint) -> CGPoint { CGPoint(x: x + o.x, y: y + o.y) }
}

extension AnnotationTool {
    /// Single-key shortcut while the editor is open.
    var key: Character {
        switch self {
        case .select: return "v"
        case .crop: return "c"
        case .spotlight: return "s"
        case .magnify: return "m"
        case .arrow: return "a"
        case .rectangle: return "r"
        case .ellipse: return "o"
        case .pen: return "p"
        case .highlight: return "h"
        case .text: return "t"
        case .counter: return "n"
        case .pixelate: return "x"
        }
    }
}

/// One tool in the annotation toolbar; the selected tool is filled with the accent color.
private struct ToolButton: View {
    let tool: AnnotationTool
    let selected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: tool.symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(selected ? Color.white : Color.primary)
                .frame(width: 32, height: 32)
                .background(Circle().fill(selected ? Color.accentColor : Color.primary.opacity(hovering ? 0.1 : 0)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .keyboardShortcut(KeyEquivalent(tool.key), modifiers: [])
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
        .animation(.easeOut(duration: 0.15), value: selected)
        .help("\(tool.title) (\(String(tool.key).uppercased()))")
        .accessibilityLabel(tool.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A small round icon button for the toolbar.
private struct IconButton: View {
    let symbol: String
    let help: String
    let action: () -> Void
    @State private var hovering = false
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .frame(width: 30, height: 30)
                .background(Circle().fill(Color.primary.opacity(hovering && isEnabled ? 0.1 : 0)))
                .opacity(isEnabled ? 1 : 0.35)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(help)
        .accessibilityLabel(help)
    }
}
