import SwiftUI
#if os(macOS)
import AppKit
typealias PlatformImage = NSImage
#else
import UIKit
typealias PlatformImage = UIImage
#endif

extension Color {
    /// An sRGB color from 0xRRGGBB.
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xff) / 255,
                  green: Double((hex >> 8) & 0xff) / 255,
                  blue: Double(hex & 0xff) / 255,
                  opacity: 1)
    }
}

#if os(macOS)
extension NSColor {
    convenience init(hex: UInt32) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xff) / 255,
                  green: CGFloat((hex >> 8) & 0xff) / 255,
                  blue: CGFloat(hex & 0xff) / 255, alpha: 1)
    }
}
#else
extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xff) / 255,
                  green: CGFloat((hex >> 8) & 0xff) / 255,
                  blue: CGFloat(hex & 0xff) / 255, alpha: 1)
    }
}
#endif

extension View {
    /// Address fields: no auto-capitalization and a URL keyboard on iPhone; plain on the Mac.
    @ViewBuilder func urlFieldStyle() -> some View {
        #if os(iOS)
        self.textInputAutocapitalization(.never).keyboardType(.URL)
        #else
        self
        #endif
    }
}

extension View {
    /// Hides the iPhone navigation bar (these screens draw their own header). Nothing to hide on the Mac.
    @ViewBuilder func hideNavigationBar() -> some View {
        #if os(iOS)
        self.toolbar(.hidden, for: .navigationBar)
        #else
        self
        #endif
    }
}

extension Notification.Name {
    /// Posted by the Mac menu commands. The object is the new tab index, the day offset, or nil.
    static let scoreboardTab = Notification.Name("scoreboardTab")
    static let scoreboardRefresh = Notification.Name("scoreboardRefresh")
    static let scoreboardDay = Notification.Name("scoreboardDay")
}
