import SwiftUI
import CoreText

enum Theme {
    static func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
        #if os(macOS)
        return Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(hex: isDark ? dark : light)
        })
        #else
        return Color(uiColor: UIColor { trait in
            UIColor(hex: trait.userInterfaceStyle == .dark ? dark : light)
        })
        #endif
    }
    // Basket-Under-Review-style palette: charcoal + crimson + gold, with a cream "newsprint" light mode.
    static let paper = dyn(0xf4eddc, 0x25262a)
    static let ink = dyn(0x1b1b1e, 0xf6efdf)
    static let ink2 = dyn(0x3d3b38, 0xd9d1bf)
    static let muted = dyn(0x77726a, 0xa39d90)
    static let rule = dyn(0xd8cfba, 0x38373b)
    static let accent = dyn(0xb3202f, 0xea5560)
    static let gold = dyn(0xb7791a, 0xe9b44c)
    static let shade = dyn(0xe8dfc8, 0x27272b)
    static let card = dyn(0xfbf6ea, 0x2d2e33)
    static let cardLine = dyn(0xd8cfba, 0x42434a)
    static let coral = Color(hex: 0xef4b53)
    static let amber = Color(hex: 0xf5b52e)
    static let win = dyn(0x1f8f5f, 0x2fc489)
    static let crimson = Color(hex: 0xa8212f)

    /// Fixed light colors, used for the shareable clipping so it looks the same in either mode.
    enum Light {
        static let paper = Color(hex: 0xf4eddc)
        static let ink = Color(hex: 0x1b1b1e)
        static let muted = Color(hex: 0x77726a)
        static let rule = Color(hex: 0xd8cfba)
        static let accent = Color(hex: 0xb3202f)
    }
}

/// One accent color per sport, used on section rules and block titles.
enum SportAccent {
    static func color(_ key: String) -> Color {
        switch key {
        case "football": return Theme.dyn(0x2e6b34, 0x7fc287)
        case "basketball": return Theme.dyn(0xc2561b, 0xf0955f)
        case "hockey": return Theme.dyn(0x1f5f9e, 0x7fb5e8)
        case "baseball": return Theme.dyn(0xa3262a, 0xe8807f)
        case "soccer": return Theme.dyn(0x1d7a6b, 0x6fd0bf)
        case "volleyball", "field-hockey": return Theme.dyn(0x7a4aa0, 0xc4a0e6)
        case "golf": return Theme.dyn(0x4f7a1f, 0xa8d16e)
        case "tennis": return Theme.dyn(0x9a7b00, 0xe6c84d)
        case "racing": return Theme.dyn(0x555555, 0xbdbdbd)
        case "fighting": return Theme.dyn(0xa0306a, 0xe58bb8)
        default: return Theme.ink
        }
    }
}

extension Color {
    /// ESPN team colors arrive as "8c1d40" with no hash.
    init?(espnHex: String?) {
        guard let s = espnHex, s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        self.init(hex: v)
    }
}

// Static font instances bundled in Resources/Fonts (PostScript names set at build time).
extension Font {
    /// Retro headline face (Fira Sans Extra Condensed Black), used for the masthead.
    static func nameplate(_ size: CGFloat) -> Font { .custom("FiraSansExtraCondensed-Black", size: size) }
    static func head(_ size: CGFloat, black: Bool = false) -> Font {
        .custom(black ? "FiraSansExtraCondensed-Black" : "FiraSansExtraCondensed-Bold", size: size)
    }
    static func line(_ size: CGFloat, bold: Bool = false) -> Font {
        .custom(bold ? "FiraSansCondensed-Bold" : "FiraSansCondensed-Medium", size: size)
    }
    static func sans(_ size: CGFloat, bold: Bool = false) -> Font {
        .custom(bold ? "FiraSansCondensed-Bold" : "FiraSansCondensed-Medium", size: size)
    }
}

private struct TextScaleKey: EnvironmentKey { static let defaultValue: CGFloat = 1 }
extension EnvironmentValues {
    var textScale: CGFloat {
        get { self[TextScaleKey.self] }
        set { self[TextScaleKey.self] = newValue }
    }
}

enum FontLoader {
    /// Registers every .ttf/.otf in the app bundle so no Info.plist font list is needed.
    static func registerBundledFonts() {
        guard let root = Bundle.main.resourceURL,
              let walker = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil) else { return }
        for case let url as URL in walker {
            let ext = url.pathExtension.lowercased()
            if ext == "ttf" || ext == "otf" {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
    }
}

struct Rule: View {
    var height: CGFloat = 1
    var color: Color = Theme.ink
    var body: some View { Rectangle().fill(color).frame(height: height) }
}

/// Crimson bar over a thin gold line, under the dateline.
struct DoubleRule: View {
    var body: some View {
        VStack(spacing: 2) { Rule(height: 3, color: Theme.crimson); Rule(height: 1, color: Theme.gold) }
    }
}

/// Heat-colored stat chip (green = strong, amber = middle, orange/red = weak). `level` runs 0...1.
struct HeatChip: View {
    let text: String
    let level: Double
    var body: some View {
        Text(text)
            .font(.line(12, bold: true))
            .foregroundStyle(Color(hex: 0x16160f))
            .padding(.horizontal, 5).padding(.vertical, 1.5)
            .background(RoundedRectangle(cornerRadius: 3).fill(Self.color(level)))
    }
    static func color(_ t: Double) -> Color {
        let x = min(max(t, 0), 1)
        let stops: [(Double, UInt32)] = [(0, 0xe0703a), (0.5, 0xe8d98a), (1, 0x5f8a58)]
        let (a, b) = x < 0.5 ? (stops[0], stops[1]) : (stops[1], stops[2])
        let f = (x - a.0) / (b.0 - a.0)
        func ch(_ s: Int) -> CGFloat {
            let c1 = Double((a.1 >> UInt32(s)) & 0xff), c2 = Double((b.1 >> UInt32(s)) & 0xff)
            return CGFloat((c1 + (c2 - c1) * f) / 255)
        }
        return Color(.sRGB, red: Double(ch(16)), green: Double(ch(8)), blue: Double(ch(0)), opacity: 1)
    }
}

extension View {
    /// Rounded dark card used for blocks, tables and events.
    func cardStyle(padding: CGFloat = 14) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 20).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Theme.cardLine, lineWidth: 1))
            .padding(.vertical, 5)
    }
    /// Coral capsule for menu pickers and small controls.
    func coralPill() -> some View {
        self.tint(Color.white)
            .font(.head(14))
            .padding(.horizontal, 12).padding(.vertical, 4)
            .background(Capsule().fill(Theme.coral))
    }
}
