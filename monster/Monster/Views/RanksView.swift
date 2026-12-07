import SwiftUI

struct RanksView: View {
    @Environment(\.park) private var park
    @StateObject private var power = RatingsStore()
    @State private var mode = "polls"
    @State private var leagueID = "cfb-fbs"
    @State private var tables: [TableData] = []
    @State private var loading = false
    @State private var failed = false

    private var league: League { Catalog.withRankings.first { $0.id == leagueID } ?? Catalog.withRankings[0] }

    var body: some View {
        PageScaffold(minColumn: 460) {
            modePicker.padding(.top, 16)
            if mode == "polls" {
                HStack {
                    LeagueMenu(title: league.title, leagues: Catalog.withRankings, selection: $leagueID)
                    Spacer()
                    if loading { ProgressView().controlSize(.small).tint(park.paint) }
                }
                .padding(.top, 12)
                Masonry(items: tables, weight: { $0.rows.count + 3 }) { BoardTable(table: $0, rankPlates: true) }
                if failed { StatusText(text: "Couldn't load polls. Pull down to retry.") }
                else if tables.isEmpty && !loading { StatusText(text: "No polls are out for this sport right now.") }
                StatusText(text: "Via ESPN")
            } else {
                StatusText(text: "ESPN's FPI (football) and BPI (basketball) update daily.")
                Masonry(items: power.tables, weight: { $0.rows.count + 3 }) { BoardTable(table: $0, rankPlates: true) }
                if power.loading && power.tables.isEmpty { ProgressView().tint(park.paint).frame(maxWidth: .infinity).padding() }
                if power.failed { StatusText(text: "Couldn't load the power indexes. Pull down to try again.") }
            }
        }
        .refreshable {
            if mode == "polls" { await loadPolls() } else { await power.load(force: true) }
        }
        .task(id: leagueID) { await loadPolls() }
        .task(id: mode) { if mode == "power" { await power.load() } }
        .toolbarBackground(park.wallDeep, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .toolbarColorScheme(.dark, for: .tabBar)
    }

    private var modePicker: some View {
        HStack(spacing: 0) {
            ForEach([("polls", "Polls"), ("power", "Power indexes")], id: \.0) { item in
                Button { mode = item.0 } label: {
                    Text(item.1.uppercased())
                        .font(.plate(13, 600))
                        .tracking(1.5)
                        .foregroundColor(mode == item.0 ? park.wallDeep : park.paint)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(mode == item.0 ? park.paint : Color.clear)
                }
                .buttonStyle(.plain)
            }
        }
        .overlay(RoundedRectangle(cornerRadius: 3).stroke(park.paint, lineWidth: 2))
        .clipShape(RoundedRectangle(cornerRadius: 3))
    }

    private func loadPolls() async {
        loading = true
        failed = false
        defer { loading = false }
        do {
            let polls = try await ESPNClient.rankings(league)
            if Task.isCancelled { return }
            tables = polls.compactMap { Self.table(from: $0) }
        } catch {
            if Task.isCancelled { return }
            tables = []
            failed = true
        }
    }

    private static func table(from poll: Poll) -> TableData? {
        guard let ranks = poll.ranks, !ranks.isEmpty else { return nil }
        let hasPoints = ranks.contains { ($0.points ?? 0) > 0 }
        var headers = ["", "TEAM", "REC"]
        if hasPoints { headers.append("PTS") }
        headers.append("PRV")
        let rows = ranks.map { r -> [String] in
            var cells = [
                r.current.map(String.init) ?? "",
                r.team?.location ?? r.team?.shortDisplayName ?? r.team?.displayName ?? "?",
                r.recordSummary ?? "",
            ]
            if hasPoints { cells.append(points(r.points)) }
            cells.append((r.previous ?? 0) > 0 ? String(r.previous ?? 0) : "—")
            return cells
        }
        return TableData(caption: poll.name ?? poll.headline ?? "Poll", headers: headers, rows: rows)
    }

    private static func points(_ p: Double?) -> String {
        guard let p, p > 0 else { return "" }
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.maximumFractionDigits = 0
        return f.string(from: NSNumber(value: p)) ?? String(Int(p))
    }
}

// MARK: - Live power indexes from ESPN

private struct PowerIndex: Decodable {
    struct Ref: Decodable { let ref: String; enum CodingKeys: String, CodingKey { case ref = "$ref" } }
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

private struct TeamList: Decodable {
    struct T: Decodable { let id: String; let shortDisplayName: String?; let displayName: String? }
    struct W: Decodable { let team: T }
    struct L: Decodable { let teams: [W] }
    struct S: Decodable { let leagues: [L] }
    let sports: [S]
}

@MainActor
final class RatingsStore: ObservableObject {
    @Published var tables: [TableData] = []
    @Published var loading = false
    @Published var failed = false
    private var loaded = false

    func load(force: Bool = false) async {
        if loaded && !force { return }
        loading = true
        defer { loading = false }
        async let fpi = build(sport: "football", slug: "college-football", season: Self.footballSeason(),
                              caption: "College football · FPI (ESPN)",
                              headers: ["#", "TEAM", "FPI", "PROJ W", "CONF %", "CFP %"],
                              cells: { d in [d["fpirank"].map(Self.num) ?? "", d["fpi"] ?? "", d["projectedw"].map { $0 } ?? "",
                                             d["probwinconf"] ?? "", d["probmakeplayoffs"] ?? ""] })
        async let bpi = build(sport: "basketball", slug: "mens-college-basketball", season: Self.basketballSeason(),
                              caption: "Men's basketball · BPI (ESPN)",
                              headers: ["#", "TEAM", "BPI", "OFF", "DEF", "REC"],
                              cells: { d in [d["bpirank"].map(Self.num) ?? "", d["bpi"] ?? "", d["bpioffense"] ?? "", d["bpidefense"] ?? "",
                                             "\(d["wins"] ?? "0")-\(d["losses"] ?? "0")"] })
        let result = await [fpi, bpi].compactMap { $0 }
        tables = result
        failed = result.isEmpty
        loaded = !result.isEmpty
    }

    private static func num(_ s: String) -> String { s.filter(\.isNumber) }

    private static func footballSeason() -> Int {
        let c = Calendar.current.dateComponents([.year, .month], from: Date())
        return (c.month ?? 1) <= 2 ? (c.year ?? 2026) - 1 : (c.year ?? 2026)
    }
    private static func basketballSeason() -> Int {
        let c = Calendar.current.dateComponents([.year, .month], from: Date())
        return (c.month ?? 1) >= 10 ? (c.year ?? 2026) + 1 : (c.year ?? 2026)
    }

    private func build(sport: String, slug: String, season: Int, caption: String, headers: [String],
                       cells: @escaping ([String: String]) -> [String]) async -> TableData? {
        guard let pu = URL(string: "https://sports.core.api.espn.com/v2/sports/\(sport)/leagues/\(slug)/seasons/\(season)/powerindex?limit=200"),
              let tu = URL(string: "https://site.api.espn.com/apis/site/v2/sports/\(sport)/\(slug)/teams?limit=500"),
              let index = try? await ESPNClient.get(pu, as: PowerIndex.self),
              let list = try? await ESPNClient.get(tu, as: TeamList.self)
        else { return nil }
        var names: [String: String] = [:]
        for t in list.sports.first?.leagues.first?.teams ?? [] {
            names[t.team.id] = t.team.shortDisplayName ?? t.team.displayName ?? t.team.id
        }
        let rows: [(Int, [String])] = index.items.compactMap { item in
            let d = item.all
            let c = cells(d)
            guard let rank = Int(c.first ?? "") else { return nil }
            return (rank, [c[0], names[item.teamID] ?? item.teamID] + Array(c.dropFirst()))
        }
        let top = rows.sorted { $0.0 < $1.0 }.prefix(50).map { $0.1 }
        guard !top.isEmpty else { return nil }
        return TableData(caption: caption, headers: headers, rows: Array(top))
    }
}

