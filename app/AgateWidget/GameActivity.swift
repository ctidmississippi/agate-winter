import Foundation
#if canImport(ActivityKit) && !targetEnvironment(macCatalyst)
import ActivityKit

/// Copy of the attributes type in Agate/Data/GameActivity.swift. Keep the two identical.
struct AgateGameAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var score: String
        var detail: String
    }
    var title: String
    var key: String
    /// League id and day (yyyyMMdd), so a tap on the activity can open this game's box score.
    var league: String = ""
    var day: String = ""
}

/// A lock-screen countdown to the start of an event. Also copied in AgateWidget/GameActivity.swift. Keep identical.
struct AgateCountdownAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var note: String
    }
    var title: String
    var detail: String
    var start: Date
}
#endif
