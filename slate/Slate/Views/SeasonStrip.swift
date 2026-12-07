import SwiftUI

/// "Season so far" for one sport, shown at the top of Don't Miss when you pick that sport.
/// Fetched only when you open it (a few kilobytes), and kept in memory for the session.
struct SeasonStrip: View {
    let sport: String
    let events: [RadarEvent]
    @Environment(\.textScale) private var s
    @State private var tables: [SeasonTable] = []

    private var next: RadarEvent? {
        let today = Calendar.current.startOfDay(for: Date())
        return events.first { $0.sport == sport && $0.endDate >= today }
    }

    var body: some View {
        Group {
            if !tables.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("SEASON SO FAR")
                        .font(.sans(10 * s, bold: true)).tracking(1.2).foregroundStyle(Theme.accent)
                    if let n = next {
                        Text("Next: \(n.title) · \(n.whenLabel)" + (n.countdown.map { " · " + $0.lowercased() } ?? ""))
                            .font(.sans(11 * s, bold: true)).foregroundStyle(Theme.ink2)
                    }
                    HStack(alignment: .top, spacing: 18) {
                        ForEach(tables) { t in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(t.title.uppercased())
                                    .font(.sans(9.5 * s, bold: true)).tracking(0.9).foregroundStyle(Theme.muted)
                                ForEach(Array(t.rows.enumerated()), id: \.offset) { i, r in
                                    HStack(spacing: 6) {
                                        Text("\(i + 1)").font(.sans(11 * s)).foregroundStyle(Theme.muted)
                                            .frame(width: 14 * s, alignment: .trailing)
                                        Text(r.name).font(.line(13 * s, bold: i == 0)).foregroundStyle(Theme.ink).lineLimit(1)
                                        Spacer(minLength: 2)
                                        Text(r.points).font(.sans(11 * s)).monospacedDigit().foregroundStyle(Theme.muted)
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                .padding(.vertical, 8)
                .overlay(alignment: .bottom) { Rule(height: 0.5, color: Theme.rule) }
            }
        }
        .task(id: sport) { tables = await SeasonData.tables(for: sport) }
    }
}

struct SeasonTable: Identifiable {
    var id: String { title }
    var title: String
    var rows: [(name: String, points: String)]
}

enum SeasonData {
    private static var cache: [String: [SeasonTable]] = [:]

    static func tables(for sport: String) async -> [SeasonTable] {
        if let c = cache[sport] { return c }
        var out: [SeasonTable] = []
        switch sport {
        case "Racing":
            if let t = await f1() { out = [t] }
        case "Tennis":
            for (lg, label) in [("atp", "ATP rankings"), ("wta", "WTA rankings")] {
                if let t = await tennis(lg, label) { out.append(t) }
            }
        default:
            break
        }
        if !out.isEmpty { cache[sport] = out }
        return out
    }

    private static func json(_ url: String) async -> [String: Any]? {
        guard let u = URL(string: url), let (data, _) = try? await URLSession.shared.data(from: u) else { return nil }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    private static func f1() async -> SeasonTable? {
        guard let d = await json("https://site.api.espn.com/apis/v2/sports/racing/f1/standings"),
              let kids = d["children"] as? [[String: Any]],
              let st = kids.first?["standings"] as? [String: Any],
              let entries = st["entries"] as? [[String: Any]] else { return nil }
        let year = (st["season"] as? String) ?? ""
        let rows = entries.prefix(5).compactMap { e -> (name: String, points: String)? in
            guard let name = (e["athlete"] as? [String: Any])?["displayName"] as? String else { return nil }
            let stats = e["stats"] as? [[String: Any]] ?? []
            let pts = stats.first { ($0["name"] as? String) == "championshipPts" }?["displayValue"] as? String ?? ""
            return (name, pts)
        }
        return rows.isEmpty ? nil : SeasonTable(title: "F1 drivers \(year)", rows: rows)
    }

    private static func tennis(_ league: String, _ label: String) async -> SeasonTable? {
        guard let d = await json("https://site.api.espn.com/apis/site/v2/sports/tennis/\(league)/rankings"),
              let ranks = (d["rankings"] as? [[String: Any]])?.first?["ranks"] as? [[String: Any]] else { return nil }
        let rows = ranks.prefix(5).compactMap { r -> (name: String, points: String)? in
            guard let name = (r["athlete"] as? [String: Any])?["displayName"] as? String else { return nil }
            let pts = (r["points"] as? Double).map { String(Int($0)) } ?? ""
            return (name, pts)
        }
        return rows.isEmpty ? nil : SeasonTable(title: label, rows: rows)
    }
}
