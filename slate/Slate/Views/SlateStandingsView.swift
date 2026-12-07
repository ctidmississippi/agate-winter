import SwiftUI

/// Conference cards: navy header with a gold rule, ranked rows with logos and two record columns.
struct SlateStandingsView: View {
    let title: String
    let leagueIDs: [String]

    @EnvironmentObject private var data: SlateData
    @State private var leagueID: String
    @State private var loading = false
    @State private var failed = false

    init(title: String, leagueIDs: [String]) {
        self.title = title
        self.leagueIDs = leagueIDs
        _leagueID = State(initialValue: leagueIDs.first ?? "")
    }

    private var league: League? { Catalog.league(leagueID) }

    private static func columns(_ l: League) -> [(String, String)] {
        switch l.sport {
        case "hockey", "soccer": return [("GP", "gamesplayed"), ("PTS", "points")]
        case "baseball": return [("W-L", "total"), ("GB", "gamesbehind")]
        default:
            if l.id.hasPrefix("cfb") || l.id.hasPrefix("cbb") { return [("REC", "total"), ("CONF", "vsconf")] }
            if l.id == "nfl" { return [("W-L", "total"), ("CONF", "vsconf")] }
            return [("W-L", "total"), ("L10", "lasttengames")]
        }
    }

    private static func stat(_ e: StandingsEntry, _ type: String) -> String {
        let v = e.stats?.first { $0.type == type }?.displayValue ?? "—"
        if type == "lasttengames" { return v.split(separator: ",").first.map { String($0) } ?? v }
        return v
    }

    private static func sortKey(_ e: StandingsEntry) -> Double? {
        for type in ["playoffseed", "rank"] {
            if let v = e.stats?.first(where: { $0.type == type })?.displayValue, let d = Double(v), d > 0 { return d }
        }
        return nil
    }

    private static func leaves(_ node: StandingsNode, path: [String]) -> [(String, [StandingsEntry])] {
        let here = path + [node.name].compactMap { $0 }
        var out: [(String, [StandingsEntry])] = []
        if let entries = node.standings?.entries, !entries.isEmpty {
            out.append((node.name ?? here.last ?? "Standings", entries))
        }
        for c in node.children ?? [] { out += leaves(c, path: here) }
        return out
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                Text(title.uppercased()).font(.plate(40)).tracking(1).foregroundColor(Slt.ink)
                if leagueIDs.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(leagueIDs, id: \.self) { id in
                                BoxChip(label: (Catalog.league(id)?.title ?? id).uppercased(), selected: leagueID == id, size: 13) {
                                    leagueID = id
                                }
                            }
                        }
                        .padding(2)
                    }
                }
                content
            }
            .padding(16)
            .padding(.bottom, 24)
        }
        .background(Slt.cream.ignoresSafeArea())
        .task(id: leagueID) { await load() }
        .refreshable { data.standings[leagueID] = nil; await load() }
    }

    private func load() async {
        guard let l = league else { return }
        loading = true
        defer { loading = false }
        failed = await data.loadStandings(l) == nil
    }

    @ViewBuilder private var content: some View {
        if let l = league, let root = data.standings[l.id] {
            let cols = Self.columns(l)
            let tables = Self.leaves(root, path: [])
            ForEach(Array(tables.enumerated()), id: \.offset) { _, t in
                card(l, name: t.0, entries: t.1, cols: cols)
            }
        } else if loading {
            ProgressView().frame(maxWidth: .infinity).padding(.top, 30)
        } else {
            Text(failed ? "Couldn't load standings. Pull down to try again." : "No standings for this league.")
                .font(.cond(15)).foregroundColor(Slt.muted).frame(maxWidth: .infinity).padding(.top, 30)
        }
    }

    private func card(_ l: League, name: String, entries: [StandingsEntry], cols: [(String, String)]) -> some View {
        var sorted = entries
        if sorted.allSatisfy({ Self.sortKey($0) != nil }) {
            sorted.sort { (Self.sortKey($0) ?? 0) < (Self.sortKey($1) ?? 0) }
        }
        return LazyVStack(spacing: 0) {
            HStack {
                Text(name.uppercased()).plate(16, spacing: 4, color: .white)
                Spacer()
                ForEach(cols, id: \.0) { c in
                    Text(c.0).plate(12, spacing: 1.5, color: Color.white.opacity(0.65)).frame(width: 64, alignment: .trailing)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(Slt.navy)
            Rectangle().fill(Slt.gold).frame(height: 3)
            ForEach(Array(sorted.enumerated()), id: \.offset) { i, e in
                HStack(spacing: 10) {
                    Text("\(i + 1)").font(.cond(16, "Medium")).foregroundColor(Slt.muted).frame(width: 24, alignment: .leading)
                    Logo(url: e.team?.logo.flatMap { URL(string: $0) }, size: 30)
                    Text((e.team?.shortDisplayName ?? e.team?.displayName ?? "?").uppercased())
                        .font(.plate(19)).foregroundColor(Slt.ink).lineLimit(1).minimumScaleFactor(0.6)
                    Spacer(minLength: 4)
                    ForEach(cols, id: \.0) { c in
                        Text(Self.stat(e, c.1))
                            .font(.system(size: 14, weight: .regular, design: .monospaced))
                            .foregroundColor(Slt.ink)
                            .frame(width: 64, alignment: .trailing)
                    }
                }
                .padding(.horizontal, 16)
                .frame(height: 50)
                .overlay(alignment: .top) { Rectangle().fill(Color.gray.opacity(0.25)).frame(height: 1) }
            }
        }
        .background(Color.white)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.gray.opacity(0.35), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}
