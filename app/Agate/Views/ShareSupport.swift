import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

#if os(iOS)
/// The system share sheet for an image. More reliable than ShareLink with a SwiftUI Image.
struct ActivitySheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
#else
/// Mac version: a preview with Share, Copy and Save buttons.
struct ActivitySheet: View {
    let items: [Any]
    @Environment(\.dismiss) private var dismiss

    private var image: NSImage? { items.first as? NSImage }

    var body: some View {
        VStack(spacing: 14) {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 420, maxHeight: 520)
                HStack(spacing: 10) {
                    ShareLink(item: Image(nsImage: image),
                              preview: SharePreview("Scoreboard", image: Image(nsImage: image)))
                    Button("Copy") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.writeObjects([image])
                    }
                    Button("Save…") { save(image) }
                    Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
                }
            } else {
                Text("Nothing to share.")
                Button("Done") { dismiss() }
            }
        }
        .padding(20)
        .frame(minWidth: 380)
    }

    private func save(_ image: NSImage) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Scoreboard.png"
        panel.allowedContentTypes = [.png]
        guard panel.runModal() == .OK, let url = panel.url,
              let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else { return }
        try? png.write(to: url)
    }
}
#endif

/// Shapes for sharing: the card as it is, a square for feeds, or 9:16 for Stories.
enum SharePreset: String, CaseIterable, Identifiable {
    case card = "Card", square = "Square", story = "Story 9:16"
    var id: String { rawValue }
    var ratio: CGFloat? {
        switch self {
        case .card: return nil
        case .square: return 1
        case .story: return 9.0 / 16.0
        }
    }
}

/// Renders a card to a light-mode PNG-ready image at 3x, optionally centered on a paper canvas of a given shape.
@MainActor func renderShareImage<V: View>(_ view: V, preset: SharePreset = .card) -> PlatformImage? {
    let r = ImageRenderer(content: view.environment(\.colorScheme, .light))
    r.scale = 3
    r.isOpaque = true
    #if os(macOS)
    guard let img = r.nsImage else { return nil }
    guard let ratio = preset.ratio else { return img }
    let w = img.size.width, h = img.size.height
    let cw = max(w, h * ratio) + 24
    let ch = cw / ratio
    let out = NSImage(size: NSSize(width: cw, height: ch))
    out.lockFocus()
    NSColor(hex: 0xf4eddc).setFill()
    NSRect(x: 0, y: 0, width: cw, height: ch).fill()
    img.draw(in: NSRect(x: (cw - w) / 2, y: (ch - h) / 2, width: w, height: h))
    out.unlockFocus()
    return out
    #else
    guard let img = r.uiImage else { return nil }
    guard let ratio = preset.ratio else { return img }
    let w = img.size.width, h = img.size.height
    let cw = max(w, h * ratio) + 24
    let ch = cw / ratio
    let format = UIGraphicsImageRendererFormat()
    format.scale = img.scale
    return UIGraphicsImageRenderer(size: CGSize(width: cw, height: ch), format: format).image { _ in
        UIColor(hex: 0xf4eddc).setFill()
        UIRectFill(CGRect(x: 0, y: 0, width: cw, height: ch))
        img.draw(at: CGPoint(x: (cw - w) / 2, y: (ch - h) / 2))
    }
    #endif
}
