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
        let all: [Row] = groups.flatMap { (g: GroupSection) -> [Row] in
            g.blocks.flatMap { (b: Block) -> [Row] in b.rows }
        }
        var open: [Row] = []
        for r in all {
            guard r.kind == .line else { continue }
            guard r.story == nil else { continue }
            guard !r.isFinal else { continue }
            guard !r.sides.isEmpty else { continue }
            let start: Date = r.start ?? Date.distantPast
            guard start > now else { continue }
            open.append(r)
        }
        return open.sorted { (x: Row, y: Row) -> Bool in
            let dx: Date = x.start ?? Date.distantFuture
            let dy: Date = y.start ?? Date.distantFuture
            return dx < dy
        }
    }

    /// Today's-interest filter for calendar events, big ones first.
    private func visible(_ list: [RadarEvent]) -> [RadarEvent] {
        let kept: [RadarEvent] = list.filter { (e: RadarEvent) -> Bool in
            SportInterest.level(e.sport, raw: interestRaw) != "off"
        }
        return kept.sorted { (x: RadarEvent, y: RadarEvent) -> Bool in
            let ax: Int = x.big ? 0 : 1
            let ay: Int = y.big ? 0 : 1
            return ax < ay
        }
    }

    private var tomorrowRows: [Row] {
        let cal = Calendar.current
        guard let t = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: Date())) else { return [] }
        let onDay: [RadarEvent] = events.filter { (e: RadarEvent) -> Bool in e.startDate == t }
        var rows: [Row] = []
        for e in visible(onDay).prefix(3) {
            let star: String = e.big ? "★ " : ""
            let right: String = e.timeLabel ?? e.sport
            rows.append(Row(kind: .line, left: star + e.title, right: right))
        }
        return rows
    }

    private var eventRows: [Row] {
        let today = Calendar.current.startOfDay(for: Date())
        let now: [RadarEvent] = events.filter { (e: RadarEvent) -> Bool in
            e.startDate <= today && e.endDate >= today
        }
        var rows: [Row] = []
        for e in visible(now).prefix(4) {
            let star: String = e.big ? "★ " : ""
            let placeText: String = e.place ?? ""
            let place: String = placeText.isEmpty ? "" : " · " + placeText
            let left: String = star + e.title + place
            rows.append(Row(kind: .line, left: left, right: e.whenLabel))
        }
        return rows
    }

    private var topResults: [Row] {
        var stories: [Row] = []
        for g in groups {
            for b in g.blocks {
                for r in b.rows where r.story != nil { stories.append(r) }
            }
        }
        stories.sort { (x: Row, y: Row) -> Bool in
            let wx: Double = Double(x.story?.weight ?? 0)
            let wy: Double = Double(y.story?.weight ?? 0)
            return wx > wy
        }
        return Array(stories.prefix(nightcap ? 5 : 3))
    }

    var body: some View {
        let ev = eventRows, res = topResults, sl = Array(slate.prefix(5)), tm = tomorrowRows
        if !ev.isEmpty || !res.isEmpty || !sl.isEmpty || !tm.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                editionButton
                if nightcap {
                    nightcapBlocks(ev: ev, res: res, sl: sl, tm: tm)
                } else {
                    morningBlocks(ev: ev, res: res, sl: sl)
                }
            }
        }
    }

    private var editionButton: some View {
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
    }

    private func briefBlock(_ id: String, _ title: String, _ rows: [Row]) -> some View {
        BlockView(block: Block(id: id, title: title, rows: rows), favorites: favorites)
    }

    @ViewBuilder private func nightcapBlocks(ev: [Row], res: [Row], sl: [Row], tm: [Row]) -> some View {
        if !res.isEmpty { briefBlock("brief-results", "Worth knowing", res) }
        if !sl.isEmpty { briefBlock("brief-slate", "Still to come tonight", Array(sl.prefix(3))) }
        if !ev.isEmpty { briefBlock("brief-events", "On today", ev) }
        if !tm.isEmpty { briefBlock("brief-tomorrow", "Tomorrow", tm) }
    }

    @ViewBuilder private func morningBlocks(ev: [Row], res: [Row], sl: [Row]) -> some View {
        if !ev.isEmpty { briefBlock("brief-events", "Don't miss today", ev) }
        if !sl.isEmpty { briefBlock("brief-slate", "Next up on the slate", sl) }
        if !res.isEmpty { briefBlock("brief-results", "Top results so far", res) }
    }
}
