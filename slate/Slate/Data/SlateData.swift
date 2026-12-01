import SwiftUI

// MARK: - Display model for team games

struct SSide {
    var name: String
    var abbr: String
    var score: String
    var color: Color
    var darkText: Bool
    var logo: URL?
    var rank: Int?
    var record: String
    var winner: Bool
    var teamID: String
}

struct SGame: Identifiable {
    enum State { case pre, live, post }
    var id: String
    var leagueID: String
    var away: SSide
    var home: SSide
    var state: State
    var detail: String
    var start: Date?
    var tv: String
    var neutral: Bool
    var headline: String?
}

struct Rate {
    var value: Double
    var rank: Int
}

struct Proj {
    var favorite: String
    var margin: Double
    var awayRank: Int?
    var homeRank: Int?
    var label: String
}

struct WireItem: Identifiable {
    let id = UUID()
    var tag: String
    var text: String
}

enum TeamTint {
    /// The team color, and whether it is light enough that dark text should sit on it.
    static func make(_ hex: String?) -> (Color, Bool) {
        guard let h = hex, h.count == 6, let v = UInt32(h, radix: 16) else { return (Slt.navy, false) }
        let r = Double((v >> 16) & 0xff)
        let g = Double((v >> 8) & 0xff)
        let b = Double(v & 0xff)
        let lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255
        return (Color(uiColor: UIColor(hex: v)), lum > 0.68)
    }
}

extension Catalog {
    static func league(_ id: String) -> League? { all.first { $0.id == id } }
}

// MARK: - ESPN power index (BPI / FPI)

struct SPowerIndex: Decodable {
    struct Ref: Decodable {
        let ref: String
        enum CodingKeys: String, CodingKey { case ref = "$ref" }
    }
    struct Stat: Decodable { let name: String; let displayValue: String? }
    struct Item: Decodable {
        let team: Ref
        let predictives: [Stat]?
        let stats: [Stat]?
        var all: [String: String] {
            var d: [String: String] = [:]
            for s in (predictives ?? []) + (stats ?? []) { d[s.name] = s.displayValue ?? "" }
            return d
        }
        var teamID: String {
            guard let r = team.ref.range(of: "/teams/") else { return "" }
            return String(team.ref[r.upperBound...].prefix { $0.isNumber })
        }
    }
    let items: [Item]
}

// MARK: - Shared store

@MainActor
final class SlateData: ObservableObject {
    static let shared = SlateData()

    @Published var today: [String: [SGame]] = [:]
    @Published var blocks: [String: [Block]] = [:]
    @Published var nextDay: [String: Date] = [:]
    @Published var ratings: [String: [String: Rate]] = [:]
    @Published var confs: [String: [String: String]] = [:]
    @Published var standings: [String: StandingsNode] = [:]
    @Published var wire: [WireItem] = []
    @Published var loading = false
    @Published var updated: Date?

    private var dayLoaded = ""

    var liveIDs: Set<String> {
        Set(today.filter { $0.value.contains { $0.state == .live } }.keys)
    }

    // MARK: Loading scoreboards

    func loadToday(force: Bool = false) async {
        let day = ESPNClient.ymd(Date())
        if !force && dayLoaded == day && !today.isEmpty { return }
        loading = true
        defer { loading = false }
        await fetch(Catalog.all)
        dayLoaded = day
    }

    func reload(ids: Set<String>) async {
        let leagues = Catalog.all.filter { ids.contains($0.id) }
        if leagues.isEmpty { return }
        await fetch(leagues)
    }

    private func fetch(_ leagues: [League]) async {
        var results: [(String, [SGame]?, [Block]?)] = []
        await withTaskGroup(of: (String, [SGame]?, [Block]?).self) { group in
            for l in leagues {
                group.addTask {
                    // Fetch and convert off the main thread so the UI never waits on it.
                    guard let events = try? await ESPNClient.scoreboard(l, date: Date()) else { return (l.id, nil, nil) }
                    if l.kind == .team { return (l.id, SlateData.games(l, events), nil) }
                    return (l.id, nil, BlockBuilder.blocks(for: l, events: events, day: Date()))
                }
            }
            for await r in group { results.append(r) }
        }
        if Task.isCancelled { return }
        var any = false
        for (id, g, b) in results {
            if let g { today[id] = g; any = true }
            if let b { blocks[id] = b; any = true }
        }
        if any {
            updated = Date()
            rebuildWire()
        }
    }

    /// Games for any day (used by the date arrows on the scoreboard).
    func games(for league: League, date: Date) async -> [SGame]? {
        if Calendar.current.isDateInToday(date), let t = today[league.id] { return t }
        guard let events = try? await ESPNClient.scoreboard(league, date: date) else { return nil }
        return Self.games(league, events)
    }

    nonisolated static func games(_ league: League, _ events: [ESPNEvent]) -> [SGame] {
        var out: [SGame] = []
        for e in events {
            guard let comp = e.competitions?.first, let cs = comp.competitors, cs.count >= 2 else { continue }
            let st = comp.status ?? e.status
            let raw = st?.type?.state ?? "pre"
            let state: SGame.State = raw == "in" ? .live : (raw == "post" ? .post : .pre)
            let home = cs.first { $0.homeAway == "home" } ?? cs[1]
            let away = cs.first { $0.homeAway == "away" } ?? cs[0]
            let start = Fmt.parse(comp.date ?? e.date)
            var detail: String
            switch state {
            case .pre:
                detail = Fmt.time(start)
                let name = st?.type?.name ?? ""
                if name.contains("POSTPONED") || name.contains("CANCELED") || name.contains("DELAYED") {
                    detail = st?.type?.description ?? detail
                }
            case .live:
                detail = st?.type?.shortDetail ?? st?.type?.detail ?? "Live"
            case .post:
                detail = st?.type?.shortDetail ?? "Final"
            }
            out.append(SGame(id: e.id, leagueID: league.id, away: side(away), home: side(home), state: state,
                             detail: detail, start: start, tv: comp.broadcasts?.first?.names?.first ?? "",
                             neutral: comp.neutralSite ?? false, headline: comp.headlines?.first?.shortLinkText))
        }
        return out.sorted { ($0.start ?? .distantFuture) < ($1.start ?? .distantFuture) }
    }

    nonisolated private static func side(_ c: Competitor) -> SSide {
        let t = c.team
        let tint = TeamTint.make(t?.color)
        var rank: Int? = nil
        if let r = c.curatedRank?.current, r > 0, r <= 25 { rank = r }
        let rec = c.records?.first(where: { $0.type == "total" })?.summary ?? c.records?.first?.summary ?? ""
        let name = (t?.shortDisplayName ?? t?.displayName ?? t?.location ?? c.athlete?.label ?? "?").uppercased()
        return SSide(name: name, abbr: t?.abbreviation ?? String(name.prefix(3)), score: c.score?.value ?? "",
                     color: tint.0, darkText: tint.1, logo: t?.logo.flatMap { URL(string: $0) },
                     rank: rank, record: rec, winner: c.winner ?? false, teamID: t?.id ?? "")
    }

    // MARK: Counts for the hub

    func count(_ ids: [String]) -> Int {
        var n = 0
        for id in ids {
            n += today[id]?.count ?? 0
            guard let league = Catalog.league(id), league.kind != .team else { continue }
            let bs = blocks[id] ?? []
            if league.kind == .tennis {
                for b in bs { n += b.rows.filter { $0.kind == .line || $0.kind == .live }.count }
            } else {
                n += bs.count
            }
        }
        return n
    }

    func nextLabel(_ ids: [String]) -> String? {
        let dates = ids.compactMap { nextDay[$0] }
        guard let d = dates.min() else { return nil }
        let f = DateFormatter()
        f.dateFormat = "EEE"
        return f.string(from: d).uppercased()
    }

    /// For panels with nothing today: look a week ahead, one request per league.
    func loadNext(_ ids: [String]) async {
        let cal = Calendar.current
        guard let from = cal.date(byAdding: .day, value: 1, to: Date()),
              let to = cal.date(byAdding: .day, value: 7, to: Date()) else { return }
        for id in ids {
            guard nextDay[id] == nil, count([id]) == 0, let league = Catalog.league(id) else { continue }
            guard let events = try? await ESPNClient.scoreboardRange(league, from: from, to: to) else { continue }
            let dates = events.compactMap { Fmt.parse($0.date) }.filter { $0 > Date() }
            if let d = dates.min() { nextDay[id] = d }
        }
    }

    // MARK: Wire

    private func rebuildWire() {
        var items: [WireItem] = []
        for id in ["nfl", "nba", "nhl", "cbb-m", "cbb-w", "cfb-fbs", "mlb", "epl"] {
            guard let league = Catalog.league(id) else { continue }
            let tag = league.title.leagueTag.uppercased() + " · FINAL"
            var made = 0
            for g in today[id] ?? [] where g.state == .post && made < 4 {
                let homeWon = g.home.winner
                let w = homeWon ? g.home : g.away
                let l = homeWon ? g.away : g.home
                let text = g.headline ?? "\(w.abbr) \(w.score), \(l.abbr) \(l.score)"
                items.append(WireItem(tag: tag, text: text))
                made += 1
            }
        }
        wire = items
    }

    // MARK: Ratings (BPI and FPI stand in for the site's own ratings)

    nonisolated static func powerSpec(_ league: League) -> (sport: String, slug: String, key: String, season: Int, hca: Double)? {
        let c = Calendar.current.dateComponents([.year, .month], from: Date())
        let y = c.year ?? 2026
        let m = c.month ?? 1
        let football = m <= 2 ? y - 1 : y
        let hoops = m >= 10 ? y + 1 : y
        switch league.id {
        case "cfb-fbs": return ("football", "college-football", "fpi", football, 2.5)
        case "nfl": return ("football", "nfl", "fpi", football, 2.0)
        case "cbb-m": return ("basketball", "mens-college-basketball", "bpi", hoops, 3.5)
        case "cbb-w": return ("basketball", "womens-college-basketball", "bpi", hoops, 3.5)
        case "nba": return ("basketball", "nba", "bpi", hoops, 2.5)
        default: return nil
        }
    }

    func ensureRatings(_ league: League) async {
        guard ratings[league.id] == nil, let spec = Self.powerSpec(league) else { return }
        let s = "https://sports.core.api.espn.com/v2/sports/\(spec.sport)/leagues/\(spec.slug)/seasons/\(spec.season)/powerindex?limit=500"
        guard let url = URL(string: s), let index = try? await ESPNClient.get(url, as: SPowerIndex.self) else { return }
        var map: [String: Rate] = [:]
        for item in index.items {
            let d = item.all
            guard let v = d[spec.key].flatMap({ Double($0) }) else { continue }
            let rank = Int((d[spec.key + "rank"] ?? "").filter(\.isNumber)) ?? 999
            map[item.teamID] = Rate(value: v, rank: rank)
        }
        if !map.isEmpty { ratings[league.id] = map }
    }

    func rate(_ leagueID: String, _ teamID: String) -> Rate? { ratings[leagueID]?[teamID] }

    /// Model margin from the rating gap plus home court. A prediction, not a betting line.
    func projection(_ g: SGame) -> Proj? {
        guard let league = Catalog.league(g.leagueID), let spec = Self.powerSpec(league),
              let ra = rate(g.leagueID, g.away.teamID), let rh = rate(g.leagueID, g.home.teamID) else { return nil }
        let m = rh.value - ra.value + (g.neutral ? 0 : spec.hca)
        let fav = m >= 0 ? g.home.abbr : g.away.abbr
        let label = String(format: "%@ %@ -%.1f", spec.key.uppercased(), fav, abs(m))
        return Proj(favorite: fav, margin: abs(m), awayRank: ra.rank, homeRank: rh.rank, label: label)
    }

    // MARK: Standings and conferences

    func loadStandings(_ league: League) async -> StandingsNode? {
        if let n = standings[league.id] { return n }
        guard league.hasStandings, let n = try? await ESPNClient.standings(league) else { return nil }
        standings[league.id] = n
        var m: [String: String] = [:]
        func walk(_ node: StandingsNode) {
            for e in node.standings?.entries ?? [] {
                if let id = e.team?.id, let name = node.name { m[id] = name }
            }
            for c in node.children ?? [] { walk(c) }
        }
        walk(n)
        confs[league.id] = m
        return n
    }
}
