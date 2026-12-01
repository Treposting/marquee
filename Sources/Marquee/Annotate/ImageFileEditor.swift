import AppKit
import UniformTypeIdentifiers

/// Opens image files in the annotation editor: from Finder's Open With, the "Annotate with
/// Marquee" service, a drop on the Dock icon, or Annotate Image… in the menus. The original is
/// never changed: Save suggests an edited copy next to it.
@MainActor
enum ImageFileEditor {
    private static var editors: [AnnotationWindowController] = []

    /// Whether a file is an image Marquee can open, judged by its type rather than its name.
    static func isImage(_ url: URL) -> Bool {
        let type = (try? url.resourceValues(forKeys: [.contentTypeKey]).contentType)
            ?? UTType(filenameExtension: url.pathExtension)
        return url.isFileURL && (type?.conforms(to: .image) ?? false)
    }

    /// "Diagram.jpg" → "Diagram (edited).png": the name Save suggests, beside the original.
    static func editedName(for url: URL) -> String {
        "\(url.deletingPathExtension().lastPathComponent) (edited).png"
    }

    /// Opens each image in its own editor window and says if some files weren't images.
    static func open(_ urls: [URL]) {
        let images = urls.filter(isImage)
        for url in images { open(url) }
        if images.count < urls.count {
            Toast.show(images.isEmpty ? "Marquee can only annotate images" : "Skipped files that aren't images")
        }
    }

    static func open(_ url: URL) {
        guard let image = NSImage(contentsOf: url), image.isValid else {
            Toast.show("Couldn't open \(url.lastPathComponent)")
            return
        }
        let editor = AnnotationWindowController(image: image, source: url) { _ in }
        editor.onClose = { [weak editor] in
            editors.removeAll { $0 === editor }
        }
        editors.append(editor)
        editor.present()
    }

    /// Annotate Image…: choose one or more images, then open them.
    static func chooseAndOpen() {
        let panel = NSOpenPanel()
        panel.title = "Annotate Image"
        panel.prompt = "Annotate"
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK else { return }
        open(panel.urls)
    }
}
