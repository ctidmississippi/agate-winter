import SwiftUI
#if os(iOS)
import UIKit
#endif

/// Light haptics on iPhone. Quiet by design: one soft tap for a toggle, one tick for a selection. No-ops on the Mac.
enum Haptics {
    #if os(iOS)
    static func tap() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func tick() { UISelectionFeedbackGenerator().selectionChanged() }
    static func done() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    #else
    static func tap() {}
    static func tick() {}
    static func done() {}
    #endif
}
