import SwiftUI
import UIKit

/// The system share sheet for an image. More reliable than ShareLink with a SwiftUI Image.
struct ActivitySheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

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
@MainActor func renderShareImage<V: View>(_ view: V, preset: SharePreset = .card) -> UIImage? {
    let r = ImageRenderer(content: view.environment(\.colorScheme, .light))
    r.scale = 3
    r.isOpaque = true
    guard let img = r.uiImage else { return nil }
    guard let ratio = preset.ratio else { return img }
    let w = img.size.width, h = img.size.height
    let cw = max(w, h * ratio) + 24
    let ch = cw / ratio
    let format = UIGraphicsImageRendererFormat()
    format.scale = img.scale
    return UIGraphicsImageRenderer(size: CGSize(width: cw, height: ch), format: format).image { _ in
        UIColor(Theme.Light.paper).setFill()
        UIRectFill(CGRect(x: 0, y: 0, width: cw, height: ch))
        img.draw(at: CGPoint(x: (cw - w) / 2, y: (ch - h) / 2))
    }
}
