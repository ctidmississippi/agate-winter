import Foundation

// Lenient models for ESPN's public site API. Every field is optional because
// the feeds differ from sport to sport and change without notice.

// MARK: - Scoreboard

struct Scoreboard: Decodable {
    let events: [ESPNEvent]?
    let season: ScoreboardSeason?
}

struct ScoreboardSeason: Decodable {
    let type: Int?
    let year: Int?
}

struct PlayoffSeries: Decodable {
    let type: String?
    let summary: String?
    let completed: Bool?
}

struct ESPNEvent: Decodable, Identifiable {
    let id: String
    let date: String?
    let endDate: String?
    let name: String?
    let shortName: String?
    let status: ESPNStatus?
    let competitions: [Competition]?
    /// Tennis only: a tournament holds groupings (men's singles, doubles, ...).
    let groupings: [Grouping]?
}

struct Grouping: Decodable {
    let grouping: GroupingInfo?
    let competitions: [Competition]?
}

struct GroupingInfo: Decodable {
    let displayName: String?
}

struct ESPNStatus: Decodable {
    let type: StatusType?
    let period: Int?
}

struct StatusType: Decodable {
    let name: String?
    let state: String?          // "pre", "in", "post"
    let completed: Bool?
    let description: String?
    let detail: String?
    let shortDetail: String?
}

struct Competition: Decodable {
    let date: String?
    let status: ESPNStatus?
    let competitors: [Competitor]?
    let venue: Venue?
    let broadcasts: [Broadcast]?
    let notes: [Note]?
    let type: CompetitionType?
    let neutralSite: Bool?
    let round: Round?
    let series: PlayoffSeries?
    let headlines: [CompHeadline]?
    /// Live game state (down and distance, possession, bases, outs). Lenient: never breaks decoding.
    let situation: Lenient<Situation>?
    /// Game leaders (football puts them here, per competition).
    let leaders: Lenient<[LeaderCategory]>?
}

/// Decodes T when it can and gives nil otherwise, so one odd field never sinks a scoreboard.
struct Lenient<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: Decoder) throws { value = try? T(from: decoder) }
}

struct Situation: Decodable {
    var downDistanceText: String?
    var shortDownDistanceText: String?
    var possession: String?
    var isRedZone: Bool?
    var balls: Int?
    var strikes: Int?
    var outs: Int?
    var onFirst: Bool?
    var onSecond: Bool?
    var onThird: Bool?
    var lastPlay: String?

    private enum Keys: String, CodingKey {
        case downDistanceText, shortDownDistanceText, possession, isRedZone
        case balls, strikes, outs, onFirst, onSecond, onThird, lastPlay
    }
    private struct PlayText: Decodable { let text: String? }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        downDistanceText = try? c.decode(String.self, forKey: .downDistanceText)
        shortDownDistanceText = try? c.decode(String.self, forKey: .shortDownDistanceText)
        if let p = try? c.decode(String.self, forKey: .possession) {
            possession = p
        } else if let p = try? c.decode(Int.self, forKey: .possession) {
            possession = String(p)
        }
        isRedZone = try? c.decode(Bool.self, forKey: .isRedZone)
        balls = try? c.decode(Int.self, forKey: .balls)
        strikes = try? c.decode(Int.self, forKey: .strikes)
        outs = try? c.decode(Int.self, forKey: .outs)
        onFirst = try? c.decode(Bool.self, forKey: .onFirst)
        onSecond = try? c.decode(Bool.self, forKey: .onSecond)
        onThird = try? c.decode(Bool.self, forKey: .onThird)
        lastPlay = (try? c.decode(PlayText.self, forKey: .lastPlay))?.text
    }
}

struct LeaderCategory: Decodable {
    let name: String?
    let abbreviation: String?
    let leaders: [LeaderEntry]?
}

struct LeaderEntry: Decodable {
    let displayValue: String?
    let athlete: LeaderAthlete?
}

struct LeaderAthlete: Decodable {
    let shortName: String?
    let displayName: String?
}

/// ESPN's short game recap, delivered inside the scoreboard response (no extra request).
struct CompHeadline: Decodable {
    let description: String?
    let shortLinkText: String?
}

struct CompRecord: Decodable {
    let type: String?
    let summary: String?
}

struct Round: Decodable {
    let displayName: String?
}

struct CompetitionType: Decodable {
    let abbreviation: String?
}

struct Competitor: Decodable {
    let id: String?
    let homeAway: String?
    let winner: Bool?
    let order: Int?
    let score: FlexibleString?
    let team: Team?
    let athlete: Athlete?
    let curatedRank: CuratedRank?
    let linescores: [Linescore]?
    let records: [CompRecord]?
    /// Per-team leaders (basketball puts them here).
    let leaders: Lenient<[LeaderCategory]>?
    /// Tennis doubles pairs.
    let roster: Roster?
}

struct Roster: Decodable {
    let displayName: String?
    let shortDisplayName: String?
}

struct Linescore: Decodable {
    let value: Double?
    let tiebreak: Double?
}

struct Team: Decodable {
    let id: String?
    let location: String?
    let name: String?
    let nickname: String?
    let abbreviation: String?
    let displayName: String?
    let shortDisplayName: String?
    let color: String?
    let alternateColor: String?
    let logo: String?
}

struct Athlete: Decodable {
    let fullName: String?
    let displayName: String?
    let shortName: String?
}

struct CuratedRank: Decodable {
    let current: Int?
}

struct Venue: Decodable {
    let fullName: String?
    let address: Address?
}

struct Address: Decodable {
    let city: String?
    let state: String?
}

struct Broadcast: Decodable {
    let market: String?
    let names: [String]?
}

extension Competition {
    /// True when a national broadcast is listed.
    var hasNationalTV: Bool {
        (broadcasts ?? []).contains { ($0.market ?? "").lowercased() == "national" }
    }

    /// The channel to watch: national broadcasts first, at most two names ("ESPN / ESPN+").
    var tv: String? {
        let all = broadcasts ?? []
        let national = all.filter { ($0.market ?? "").lowercased() == "national" }
        var names: [String] = []
        for b in (national.isEmpty ? all : national) {
            for n in b.names ?? [] where !n.isEmpty && !names.contains(n) { names.append(n) }
        }
        return names.isEmpty ? nil : names.prefix(2).joined(separator: " / ")
    }
}

struct Note: Decodable {
    let headline: String?
}

/// Decodes a value that may arrive as a string, a number, or an object with a
/// `displayValue` (ESPN uses all three for scores).
struct FlexibleString: Decodable {
    let value: String

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let s = try? c.decode(String.self) {
            value = s
        } else if let i = try? c.decode(Int.self) {
            value = String(i)
        } else if let d = try? c.decode(Double.self) {
            value = d.rounded() == d ? String(Int(d)) : String(d)
        } else if let o = try? c.decode(DisplayValueBox.self) {
            value = o.displayValue ?? ""
        } else {
            value = ""
        }
    }

    private struct DisplayValueBox: Decodable { let displayValue: String? }
}

// MARK: - Rankings

struct RankingsResponse: Decodable {
    let rankings: [Poll]?
}

struct Poll: Decodable, Identifiable {
    var id: String { (name ?? "") + (headline ?? "") }
    let name: String?
    let shortName: String?
    let headline: String?
    let ranks: [PollRank]?
}

struct PollRank: Decodable {
    let current: Int?
    let previous: Int?
    let points: Double?
    let firstPlaceVotes: Int?
    let recordSummary: String?
    let team: Team?
}

// MARK: - Standings

struct StandingsNode: Decodable {
    let name: String?
    let abbreviation: String?
    let children: [StandingsNode]?
    let standings: StandingsTable?
}

struct StandingsTable: Decodable {
    let entries: [StandingsEntry]?
}

struct StandingsEntry: Decodable {
    let team: Team?
    let stats: [StandingsStat]?
}

struct StandingsStat: Decodable {
    let name: String?
    let type: String?
    let abbreviation: String?
    let displayValue: String?
}
