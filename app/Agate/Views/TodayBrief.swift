import SwiftUI

/// A short "what matters today" strip at the top of Scores. It changes with the time of day:
/// the Morning Wire looks ahead (what's on, the slate), the Nightcap looks back (results) and then to tomorrow.
struct TodayBrief: View {
    let groups: [GroupSection]
    let events: [RadarEvent]
    let favorites: [String]
    @Environment(\.textScale) private var s
    @AppStorage(SportInterest.key) private var interestRaw = ""
    /// "auto" follows the clock (Nightcap from 3 p.m.); tapping the edition name switches by hand.
    @AppStorage("editionMode") private var mode = "auto"

    private var nightcap: Bool {
        switch mode {
        case "night": return true
        case "morning": return false
        default: return Calendar.current.component(.hour, from: Date()) >= 15
        }
    }

    /// Games still to be played today, soonest first.
    private var slate: [Row] {
        let now = Date()
        var rows: [Row] = []
        for g in groups {
            for b in g.blocks {
                for r in b.rows {
                    guard r.kind == .line, r.story == nil, !r.isFinal, !r.sides.isEmpty else { continue }
                    guard let start = r.start, start > now else { continue }
                    rows.append(r)
                }
            }
        }
        rows.sort { (a: Row, b: Row) -> Bool in
            (a.start ?? Date.distantFuture) < (b.start ?? Date.distantFuture)
        }
        return rows
    }

    private var tomorrowRows: [Row] {
        let cal = Calendar.current
        guard let t = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: Date())) else { return [] }
        return events
            .filter { $0.startDate == t && SportInterest.level($0.sport, raw: interestRaw) != "off" }
            .sorted { ($0.big ? 0 : 1) < ($1.big ? 0 : 1) }
            .prefix(3)
            .map { e in Row(kind: .line, left: (e.big ? "★ " : "") + e.title, right: e.timeLabel ?? e.sport) }
    }

    private var eventRows: [Row] {
        let today = Calendar.current.startOfDay(for: Date())
        return events
            .filter { $0.startDate <= today && $0.endDate >= today && SportInterest.level($0.sport, raw: interestRaw) != "off" }
            .sorted { ($0.big ? 0 : 1) < ($1.big ? 0 : 1) }
            .prefix(4)
            .map { e in
                let place = (e.place ?? "").isEmpty ? "" : " · " + e.place!
                return Row(kind: .line, left: (e.big ? "★ " : "") + e.title + place, right: e.whenLabel)
            }
    }

    private var topResults: [Row] {
        groups.flatMap { $0.blocks.flatMap { $0.rows.filter { $0.story != nil } } }
            .sorted { ($0.story?.weight ?? 0) > ($1.story?.weight ?? 0) }
            .prefix(nightcap ? 5 : 3)
            .map { $0 }
    }

    var body: some View {
        let ev = eventRows, res = topResults, sl = Array(slate.prefix(5)), tm = tomorrowRows
        if !ev.isEmpty || !res.isEmpty || !sl.isEmpty || !tm.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Button {
                    Haptics.tick()
                    mode = nightcap ? "morning" : "night"
                } label: {
                    HStack(spacing: 6) {
                        Text(nightcap ? "THE NIGHTCAP" : "THE MORNING WIRE")
                            .font(.sans(10 * s, bold: true)).tracking(1.4).foregroundStyle(Theme.accent)
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 9 * s)).foregroundStyle(Theme.muted)
                        Spacer()
                    }
                    .padding(.top, 8)
                }
                .buttonStyle(.plain)
                if nightcap {
                    if !res.isEmpty {
                        BlockView(block: Block(id: "brief-results", title: "Worth knowing", rows: res), favorites: favorites)
                    }
                    if !sl.isEmpty {
                        BlockView(block: Block(id: "brief-slate", title: "Still to come tonight", rows: Array(sl.prefix(3))), favorites: favorites)
                    }
                    if !ev.isEmpty {
                        BlockView(block: Block(id: "brief-events", title: "On today", rows: ev), favorites: favorites)
                    }
                    if !tm.isEmpty {
                        BlockView(block: Block(id: "brief-tomorrow", title: "Tomorrow", rows: tm), favorites: favorites)
                    }
                } else {
                    if !ev.isEmpty {
                        BlockView(block: Block(id: "brief-events", title: "Don't miss today", rows: ev), favorites: favorites)
                    }
                    if !sl.isEmpty {
                        BlockView(block: Block(id: "brief-slate", title: "Next up on the slate", rows: sl), favorites: favorites)
                    }
                    if !res.isEmpty {
                        BlockView(block: Block(id: "brief-results", title: "Top results so far", rows: res), favorites: favorites)
                    }
                }
            }
        }
    }
}
