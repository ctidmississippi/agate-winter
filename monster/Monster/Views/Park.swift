import SwiftUI
import CoreText

/// The two scoreboards the app can wear. Everything else in the app is shared.
enum Park: String, CaseIterable, Identifiable {
    case fenway, wrigley

    var id: String { rawValue }
    var title: String { self == .fenway ? "Fenway" : "Wrigley" }
    var name: String { self == .fenway ? "Green Monster" : "Center Field Board" }
    var place: String { self == .fenway ? "Fenway Park · Boston" : "Wrigley Field · Chicago" }

    /// The painted wall.
    var wall: Color { Color(hex: self == .fenway ? 0x1d4b31 : 0x244f2b) }
    var wallDeep: Color { Color(hex: self == .fenway ? 0x0f2e1d : 0x13301a) }
    /// White paint for letters, rules and the winning plate.
    var paint: Color { Color(hex: self == .fenway ? 0xf2efe3 : 0xf4f0dd) }
    var plate: Color { Color(hex: 0x0c0f0d) }
    /// Fenway's yellow foul pole; Wrigley's pole is white.
    var pole: Color { Color(hex: self == .fenway ? 0xf4c20d : 0xf4f0dd) }
    /// Brick under the Wrigley ivy.
    var accent: Color { Color(hex: self == .fenway ? 0xffb81f : 0xc4472f) }
    var lamp: Color { Color(hex: 0xffb81f) }
    var live: Color { Color(hex: 0xe5352b) }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xff) / 255,
                  green: Double((hex >> 8) & 0xff) / 255,
                  blue: Double(hex & 0xff) / 255)
    }
}

private struct ParkKey: EnvironmentKey { static let defaultValue: Park = .fenway }
extension EnvironmentValues {
    var park: Park {
        get { self[ParkKey.self] }
        set { self[ParkKey.self] = newValue }
    }
}

// Static font instances in Resources/Fonts: Oswald (plates, names) and Barlow Condensed (small text).
// Both are SIL Open Font License; PostScript names were set when the files were made.
extension Font {
    private static func plateName(_ weight: Int) -> String {
        weight >= 700 ? "MonsterPlate-Bold" : (weight >= 600 ? "MonsterPlate-SemiBold" : "MonsterPlate-Medium")
    }
    /// Scales with Dynamic Type.
    static func plate(_ size: CGFloat, _ weight: Int = 600) -> Font {
        .custom(plateName(weight), size: size * UI.s, relativeTo: .body)
    }
    /// Fixed size, for numbers that sit on a plate of fixed size.
    static func fixedPlate(_ size: CGFloat, _ weight: Int = 600) -> Font {
        .custom(plateName(weight), fixedSize: size * UI.s)
    }
    static func line(_ size: CGFloat, semi: Bool = false) -> Font {
        .custom(semi ? "MonsterLine-SemiBold" : "MonsterLine-Medium", size: size * UI.s, relativeTo: .body)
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
