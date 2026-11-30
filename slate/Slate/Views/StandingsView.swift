import SwiftUI

struct StandingsView: View {
    @Environment(\.textScale) private var s
    @AppStorage("favorites") private var favoritesRaw = "Ole Miss, Titans, Grizzlies, Predators"
    @State private var leagueID = "cfb-fbs"
    @State private var tables: [TableData] = []
    @State private var loading = false
    @State private var failed = false
    @State private var savedAt: Date?
    @State private var updatedAt: Date?

    private var league: League { Catalog.withStandings.first { $0.id == leagueID } ?? Catalog.withStandings[0] }

    var body: some View {
        NavigationStack {
            PageScroll {
                Masthead(title: "Standings", motto: "“Where everyone stands, in small type.”")
                Rule(height: 1)
                HStack {
                    Picker("League", selection: $leagueID) {
                        ForEach(Catalog.withStandings) { Text($0.title).tag($0.id) }
                    }
                    .pickerStyle(.menu)
                    .tint(Theme.accent)
                    Spacer()
                    if loading { ProgressView().controlSize(.small) }
                }
                .padding(.vertical, 6)
                DoubleRule()
                ForEach(tables) { AgateTable(table: $0, favorites: parseFavorites(favoritesRaw)) }
                if failed && tables.isEmpty { StatusLine(text: "Couldn't load standings. Pull down to retry.") }
                else if failed, let saved = savedAt {
                    StatusLine(text: "Can't reach the feed. Showing the saved copy from \(Fmt.ago(saved)). Pull down to retry.")
                }
                else if tables.isEmpty && !loading { StatusLine(text: "No standings available.") }
                if tables.contains(where: { $0.rows.contains { r in r.count > 1 && ["(x)", "(y)", "(z)", "(e)", "(*)"].contains { r[1].hasSuffix($0) } } }) {
                    StatusLine(text: "(x) clinched a playoff spot · (y) clinched the division · (z) top seed · (e) eliminated. L10 is the last ten games.")
                }
                StatusLine(text: (league.id == "f1" ? "Via Jolpica (Ergast)" : "Via ESPN")
                           + (updatedAt.map { " · updated \(Fmt.ago($0))" } ?? ""))
            }
            .refreshable { await load() }
            .task(id: leagueID) { await load() }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private func load() async {
        loading = true
        failed = false
        let key = "standings-\(league.id)"
        // Show the saved copy first so a bad connection still gives a table.
        if let c = DiskCache.load(key: key), let saved = try? JSONDecoder().decode([SavedTable].self, from: c.data) {
            tables = saved.map { TableData(caption: $0.caption, headers: $0.headers, rows: $0.rows) }
            savedAt = c.saved
            updatedAt = c.saved
        } else {
            tables = []
            savedAt = nil
            updatedAt = nil
        }
        defer { loading = false }
        do {
            let fresh: [TableData]
            if league.id == "f1" {
                fresh = try await F1Client.tables()
            } else {
                let root = try await ESPNClient.standings(league)
                fresh = StandingsBuilder.tables(root: root, league: league)
            }
            if Task.isCancelled { return }
            tables = fresh
            updatedAt = Date()
            savedAt = nil
            let toSave = fresh.map { SavedTable(caption: $0.caption, headers: $0.headers, rows: $0.rows) }
            if !toSave.isEmpty, let data = try? JSONEncoder().encode(toSave) { DiskCache.save(data, key: key) }
        } catch {
            if Task.isCancelled { return }
            failed = true
        }
    }
}

enum StandingsBuilder {
    /// Column spec: header and the ESPN stat `type` it reads.
    private static func columns(for league: League) -> [(String, String)] {
        switch league.sport {
        case "hockey":
            return [("GP", "gamesplayed"), ("W", "wins"), ("L", "losses"), ("OTL", "otlosses"), ("PTS", "points"), ("L10", "lasttengames")]
        case "soccer":
            return [("GP", "gamesplayed"), ("W", "wins"), ("D", "ties"), ("L", "losses"), ("GD", "pointdifferential"), ("PTS", "points")]
        case "baseball":
            return [("W-L", "total"), ("PCT", "winpercent"), ("GB", "gamesbehind"), ("L10", "lasttengames"), ("MAGIC", "magicnumberdivision")]
        default:
            if league.id == "nfl" {
                return [("W-L", "total"), ("DIV", "vsdiv"), ("CONF", "vsconf"), ("PF", "pointsfor"), ("PA", "pointsagainst"), ("STRK", "streak")]
            }
            if league.id.hasPrefix("cfb") || league.id.hasPrefix("cbb") {
                return [("REC", "total"), ("CONF", "vsconf"), ("STRK", "streak")]
            }
            return [("W-L", "total"), ("PCT", "winpercent"), ("L10", "lasttengames"), ("STRK", "streak")]
        }
    }

    private static func stat(_ entry: StandingsEntry, _ type: String) -> String {
        let v = entry.stats?.first { $0.type == type }?.displayValue ?? "—"
        switch type {
        case "lasttengames":
            // "8-1-1, 0 PTS" becomes "8-1-1".
            return v.split(separator: ",").first.map { String($0) } ?? v
        case "magicnumberdivision":
            // Only a live magic number counts: 0 or below means it is settled or not in play.
            if let n = Int(v), n > 0 { return String(n) }
            return "—"
        default:
            return v
        }
    }

    /// ESPN's one-letter clinch codes: x playoff berth, y division, z top seed, e eliminated.
    private static func clinch(_ entry: StandingsEntry) -> String {
        guard let c = entry.stats?.first(where: { $0.type == "clincher" })?.displayValue,
              ["x", "y", "z", "e", "*"].contains(c) else { return "" }
        return " (\(c))"
    }

    private static func sortKey(_ entry: StandingsEntry) -> Double? {
        for type in ["playoffseed", "rank"] {
            if let v = entry.stats?.first(where: { $0.type == type })?.displayValue, let d = Double(v), d > 0 { return d }
        }
        return nil
    }

    private static func flatten(_ node: StandingsNode, path: [String], lastOnly: Bool = false) -> [(String, [StandingsEntry])] {
        let here = path + [node.name].compactMap { $0 }
        var out: [(String, [StandingsEntry])] = []
        if let entries = node.standings?.entries, !entries.isEmpty {
            let title = lastOnly ? (here.last ?? "") : here.dropFirst().suffix(2).joined(separator: " · ")
            out.append((title.isEmpty ? (here.first ?? "Standings") : title, entries))
        }
        for child in node.children ?? [] { out += flatten(child, path: here, lastOnly: lastOnly) }
        return out
    }

    static func tables(root: StandingsNode, league: League) -> [TableData] {
        let cols = columns(for: league)
        return flatten(root, path: [], lastOnly: league.standingsQuery?.contains("level=3") == true).map { title, entries in
            var sorted = entries
            if sorted.allSatisfy({ sortKey($0) != nil }) {
                sorted.sort { (sortKey($0) ?? 0) < (sortKey($1) ?? 0) }
            }
            let rows = sorted.enumerated().map { i, e -> [String] in
                [String(i + 1), (e.team?.label(for: league) ?? "?") + clinch(e)] + cols.map { stat(e, $0.1) }
            }
            return TableData(caption: title, headers: ["", "TEAM"] + cols.map { $0.0 }, rows: rows)
        }
    }
}

private struct SavedTable: Codable {
    var caption: String
    var headers: [String]
    var rows: [[String]]
}
