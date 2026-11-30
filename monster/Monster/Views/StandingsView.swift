import SwiftUI

struct TableData: Identifiable {
    let id = UUID()
    var caption: String
    var headers: [String]      // headers[0] is the rank column, headers[1] the team
    var rows: [[String]]
}

struct StandingsView: View {
    @Environment(\.park) private var park
    @State private var leagueID = "nfl"
    @State private var tables: [TableData] = []
    @State private var loading = false
    @State private var failed = false
    @State private var savedAt: Date?
    @State private var updatedAt: Date?

    private var league: League { Catalog.withStandings.first { $0.id == leagueID } ?? Catalog.withStandings[0] }

    var body: some View {
        PageScaffold(minColumn: 500) {
            HStack {
                LeagueMenu(title: league.title, leagues: Catalog.withStandings, selection: $leagueID)
                Spacer()
                if loading { ProgressView().controlSize(.small).tint(park.paint) }
            }
            .padding(.top, 16)
            Masonry(items: tables, weight: { $0.rows.count + 3 }) { BoardTable(table: $0) }
            if failed && tables.isEmpty { StatusText(text: "Couldn't load standings. Pull down to retry.") }
            else if failed, let saved = savedAt {
                StatusText(text: "Can't reach the feed. Showing the saved copy from \(Fmt.ago(saved)). Pull down to retry.")
            }
            else if tables.isEmpty && !loading { StatusText(text: "No standings available.") }
            if tables.contains(where: { $0.rows.contains { r in r.count > 1 && ["(x)", "(y)", "(z)", "(e)", "(*)"].contains { r[1].hasSuffix($0) } } }) {
                StatusText(text: "(x) clinched a playoff spot · (y) clinched the division · (z) top seed · (e) eliminated. L10 is the last ten games.")
            }
            StatusText(text: (league.id == "f1" ? "Via Jolpica (Ergast)" : "Via ESPN")
                       + (updatedAt.map { " · updated \(Fmt.ago($0))" } ?? ""))
        }
        .refreshable { await load() }
        .task(id: leagueID) { await load() }
        .toolbarBackground(park.wallDeep, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .toolbarColorScheme(.dark, for: .tabBar)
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

/// A league picker styled as a painted tab.
struct LeagueMenu: View {
    @Environment(\.park) private var park
    let title: String
    let leagues: [League]
    @Binding var selection: String

    var body: some View {
        Menu {
            ForEach(leagues) { l in
                Button(l.title) { selection = l.id }
            }
        } label: {
            HStack(spacing: 8) {
                Text(title.uppercased()).font(.plate(18, 700)).tracking(1.5)
                Image(systemName: "chevron.down").font(.system(size: ui(13), weight: .bold))
            }
            .foregroundColor(park.wallDeep)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 3).fill(park.paint))
        }
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
    }
}

/// A table on the wall: painted letters, the first stat column on plates when it is short enough.
struct BoardTable: View {
    @Environment(\.park) private var park
    let table: TableData
    /// Draw the rank column as plates (polls, power indexes).
    var rankPlates = false

    private var rankWidth: CGFloat {
        table.rows.allSatisfy { ($0.first ?? "").isEmpty } ? 0 : ui(rankPlates ? 34 : 26)
    }
    private var plateColumn: Int? {
        guard table.headers.count > 2 else { return nil }
        let ok = table.rows.allSatisfy { $0.count > 2 && $0[2].count <= 6 }
        return ok ? 2 : nil
    }

    private func width(_ i: Int) -> CGFloat {
        let longest = max(table.headers.indices.contains(i) ? table.headers[i].count : 0,
                          table.rows.map { $0.indices.contains(i) ? $0[i].count : 0 }.max() ?? 0)
        if i == 1 { return ui(min(190, max(110, CGFloat(longest) * 8.5 + 8))) }
        return ui(max(44, CGFloat(longest) * 8 + 14))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(table.caption.uppercased())
                .font(.plate(15, 600))
                .tracking(2)
                .foregroundColor(park.paint)
                .padding(.top, 20)
            Rectangle().fill(park.paint).frame(height: 3).padding(.top, 4)
            ScrollView(.horizontal, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    headerRow
                    ForEach(Array(table.rows.enumerated()), id: \.offset) { _, cells in
                        dataRow(cells)
                    }
                }
            }
        }
    }

    private var headerRow: some View {
        HStack(spacing: 6) {
            ForEach(Array(table.headers.enumerated()), id: \.offset) { i, h in
                if i == 0 {
                    if rankWidth > 0 { Color.clear.frame(width: rankWidth, height: 1) }
                } else {
                    Text(h)
                        .font(.plate(10.5, 500))
                        .tracking(1)
                        .foregroundColor(park.paint.opacity(0.8))
                        .frame(width: width(i), alignment: i == 1 ? .leading : .trailing)
                }
            }
        }
        .padding(.vertical, 6)
    }

    private func dataRow(_ cells: [String]) -> some View {
        HStack(spacing: 6) {
            ForEach(Array(cells.enumerated()), id: \.offset) { i, cell in
                if i == 0 {
                    if rankWidth > 0 {
                        if rankPlates && !cell.isEmpty {
                            Plate(text: cell, width: rankWidth, height: ui(26), size: 15)
                        } else {
                            Text(cell)
                                .font(.plate(14, 500))
                                .foregroundColor(park.paint.opacity(0.7))
                                .frame(width: rankWidth, alignment: .trailing)
                        }
                    }
                } else if i == 1 {
                    Text(cell)
                        .font(.plate(16, 600))
                        .tracking(0.4)
                        .lineLimit(1)
                        .foregroundColor(park.paint)
                        .frame(width: width(1), alignment: .leading)
                } else if let pc = plateColumn, i == pc {
                    Plate(text: cell, width: width(i), height: ui(26), size: 15)
                } else {
                    Text(cell)
                        .font(.plate(14, 500))
                        .monospacedDigit()
                        .lineLimit(1)
                        .foregroundColor(park.paint)
                        .frame(width: width(i), alignment: .trailing)
                }
            }
        }
        .padding(.vertical, 6)
        .overlay(alignment: .bottom) { Rectangle().fill(park.paint.opacity(0.2)).frame(height: 1) }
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
