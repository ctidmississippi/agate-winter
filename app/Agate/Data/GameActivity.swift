import Foundation
#if canImport(ActivityKit) && os(iOS)
import ActivityKit

/// Shared by the app and the widget extension (tick both targets for this file).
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

/// Starts and updates a lock-screen Live Activity for one game. Without push (free Apple ID) it updates
/// whenever the app refreshes, so it stays current while the app is open and goes stale after.
@MainActor
enum LiveGame {
    static var current: Activity<AgateGameAttributes>?

    static func start(key: String, title: String, league: String, day: String, score: String, detail: String) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        Task {
            for a in Activity<AgateGameAttributes>.activities { await a.end(nil, dismissalPolicy: .immediate) }
        }
        let state = AgateGameAttributes.ContentState(score: score, detail: detail)
        current = try? Activity.request(attributes: AgateGameAttributes(title: title, key: key, league: league, day: day),
                                        content: .init(state: state, staleDate: Date().addingTimeInterval(20 * 60)))
    }

    static var key: String? { current?.attributes.key }

    static func update(score: String, detail: String, finished: Bool) {
        guard let a = current else { return }
        let state = AgateGameAttributes.ContentState(score: score, detail: detail)
        Task {
            if finished {
                await a.end(.init(state: state, staleDate: nil), dismissalPolicy: .after(Date().addingTimeInterval(1800)))
                current = nil
            } else {
                await a.update(.init(state: state, staleDate: Date().addingTimeInterval(20 * 60)))
            }
        }
    }

    /// Called after each scoreboard refresh.
    static func refresh(from groups: [GroupSection]) {
        guard let key = key else { return }
        for g in groups { for b in g.blocks { for r in b.rows where (r.game?.eventID ?? "") == key {
            update(score: r.left, detail: r.right, finished: r.kind != .live)
            return
        } } }
    }
}

/// Starts the lock-screen countdown for an event that begins within the next few hours.
/// A Live Activity lasts at most eight hours, so this only makes sense on the day of the event.
@MainActor
enum LiveCountdown {
    static func start(title: String, detail: String, at start: Date) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled, start > Date() else { return }
        Task {
            for a in Activity<AgateCountdownAttributes>.activities { await a.end(nil, dismissalPolicy: .immediate) }
        }
        let state = AgateCountdownAttributes.ContentState(note: "")
        _ = try? Activity.request(attributes: AgateCountdownAttributes(title: title, detail: detail, start: start),
                                  content: .init(state: state, staleDate: start.addingTimeInterval(3600)))
    }
}
#else
/// Live Activities are iPhone only; these keep the callers compiling on the Mac.
@MainActor
enum LiveGame {
    static func start(key: String, title: String, league: String, day: String, score: String, detail: String) {}
    static func update(score: String, detail: String, finished: Bool) {}
    static func refresh(from groups: [GroupSection]) {}
}

@MainActor
enum LiveCountdown {
    static func start(title: String, detail: String, at start: Date) {}
}
#endif
