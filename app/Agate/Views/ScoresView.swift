import SwiftUI

struct ScoresView: View {
    @Environment(\.textScale) private var s
    @StateObject private var store = ScoresStore()
    @State private var date = Date()
    @AppStorage("scoreSort") private var sort = "league"   // league, time, watch
    private var byTime: Bool { sort != "league" }
    @State private var showSettings = false
    @State private var showShare = false
    @StateObject private var radar = RadarStore()
    @AppStorage("winterURL") private var winterURL = ""
    @AppStorage("dataSaver") private var dataSaver = false
    @AppStorage("favorites") private var favoritesRaw = "Ole Miss, Titans, Grizzlies, Predators"
    @AppStorage("disabledLeagues") private var disabledRaw = ""
    @AppStorage("compactScores") private var compact = false

    private var favorites: [String] { parseFavorites(favoritesRaw) }
    private var enabledLeagues: [League] {
        let off = DisabledLeagues.set(from: disabledRaw)
        return Catalog.all.filter { !off.contains($0.id) }
    }
    private var loadKey: String { "\(ESPNClient.ymd(date))|\(disabledRaw)" }
    private var isToday: Bool { Calendar.current.isDateInToday(date) }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            PageScroll {
                header
                dayStrip
                filterRow
                if !byTime && isToday {
                    TodayBrief(groups: store.groups, events: radar.events, favorites: favorites)
                }
                if !byTime && isToday && !closeRows.isEmpty {
                    BlockView(block: Block(id: "close", title: "Close games right now", rows: closeRows), favorites: favorites)
                }
                content(proxy)
            }
            }
            // Swipe left for the next day, right for the previous day (ignores mostly-vertical drags).
            .simultaneousGesture(
                DragGesture(minimumDistance: 50).onEnded { v in
                    guard abs(v.translation.width) > abs(v.translation.height) * 2 else { return }
                    shift(v.translation.width < 0 ? 1 : -1)
                }
            )
            .refreshable { await store.load(date: date, leagues: enabledLeagues) }
            .onReceive(NotificationCenter.default.publisher(for: .scoreboardRefresh)) { _ in
                Task { await store.load(date: date, leagues: enabledLeagues) }
            }
            .onReceive(NotificationCenter.default.publisher(for: .scoreboardDay)) { note in
                guard let n = note.object as? Int else { return }
                if n == 0 { date = Date() } else { shift(n) }
            }
            .task(id: loadKey) {
                if isToday { store.loadSaved() }
                await store.load(date: date, leagues: enabledLeagues)
                // Keep refreshing while today's page is open and a game is live. Only leagues
                // with a live game are reloaded, which keeps the data use small.
                while !Task.isCancelled && isToday && store.hasLive {
                    try? await Task.sleep(nanoseconds: (dataSaver ? 120 : 30) * 1_000_000_000)
                    if Task.isCancelled { break }
                    let live = store.liveLeagueIDs
                    await store.load(date: date, leagues: enabledLeagues, only: live.isEmpty ? nil : live)
                }
            }
            .task(id: winterURL) {
                let t = winterURL.trimmingCharacters(in: .whitespacesAndNewlines)
                await radar.load(urlString: t.isEmpty ? "" : t.replacingOccurrences(of: "winter.json", with: "events.json"))
            }
            .hideNavigationBar()
            .sheet(isPresented: $showSettings) { SettingsView() }
            .sheet(isPresented: $showShare) { DayShareSheet(date: date, groups: store.groups) }
        }
    }

    private var header: some View {
        HStack {
            circleButton("square.and.arrow.up", label: "Share the day") { showShare = true }
            Spacer()
            Text("SCOREBOARD")
                .font(.nameplate(32 * s))
                .tracking(1)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(Theme.accent)
                .shadow(color: Theme.gold, radius: 0, x: 1.5, y: 1.5)
            Spacer()
            circleButton("gearshape", label: "Settings") { showSettings = true }
        }
        .padding(.top, 6)
        .padding(.bottom, 10)
        .overlay(alignment: .top) { Rule(height: 3, color: Theme.coral).padding(.horizontal, -16).offset(y: -6) }
    }

    private func circleButton(_ icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 46, height: 46)
                .background(Circle().fill(Theme.card))
                .overlay(Circle().stroke(Theme.cardLine, lineWidth: 1))
        }
        .accessibilityLabel(label)
    }

    /// Seven days around the selected one; the selected day is a coral pill.
    private var dayStrip: some View {
        let days = (-3...3).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: date) }
        return HStack(spacing: 0) {
            ForEach(days, id: \.self) { d in
                let on = Calendar.current.isDate(d, inSameDayAs: date)
                Button { date = d } label: {
                    VStack(spacing: 1) {
                        Text(Self.dow.string(from: d).uppercased())
                        Text(Self.mon.string(from: d).uppercased())
                    }
                    .font(.head(13 * s))
                    .foregroundStyle(on ? Color.white : Theme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 14).fill(on ? Theme.coral : Color.clear))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 20).fill(Color.black.opacity(0.35)))
        .animation(.snappy(duration: 0.2), value: date)
        .sensoryFeedback(.selection, trigger: date)
        .padding(.bottom, 10)
    }

    private static let dow: DateFormatter = { let f = DateFormatter(); f.dateFormat = "EEE"; return f }()
    private static let mon: DateFormatter = { let f = DateFormatter(); f.dateFormat = "MMM d"; return f }()

    private var filterRow: some View {
        HStack(spacing: 8) {
            Button {
                sort = sort == "league" ? "watch" : (sort == "watch" ? "time" : "league")
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: sort == "watch" ? "flame" : (sort == "time" ? "clock" : "line.3.horizontal.decrease"))
                    Text(sort == "watch" ? "WATCH" : (sort == "time" ? "BY TIME" : "BY LEAGUE"))
                }
                .font(.head(14 * s))
                .foregroundStyle(Color.white)
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(Capsule().fill(Theme.coral))
            }
            .buttonStyle(.plain)
            Button {
                Haptics.tick()
                withAnimation(.snappy(duration: 0.25)) { compact.toggle() }
            } label: {
                Image(systemName: compact ? "rectangle.grid.1x2" : "list.bullet")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Theme.card))
                    .overlay(Circle().stroke(Theme.cardLine, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(compact ? "Show game cards" : "Show compact list")
            Spacer()
            if store.isLoading { ProgressView().controlSize(.small) }
            DatePicker("", selection: $date, displayedComponents: .date)
                .labelsHidden()
                .colorScheme(.dark)
            Button { date = Date() } label: {
                Text("TODAY")
                    .font(.head(14 * s))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .background(Capsule().fill(Theme.amber))
            }
            .buttonStyle(.plain)
        }
        .padding(.bottom, 6)
    }

    /// "Live · updated 12s ago" so you can trust what you're looking at.
    private var freshness: some View {
        TimelineView(.periodic(from: .now, by: 5)) { ctx in
            HStack(spacing: 5) {
                if store.hasLive && isToday {
                    Image(systemName: "circle.fill").font(.system(size: 6)).foregroundStyle(Theme.coral)
                        .symbolEffect(.pulse)
                    Text("LIVE · AUTO-UPDATING").font(.head(11 * s)).foregroundStyle(Theme.accent)
                }
                Spacer()
                if let u = store.updated {
                    Text("Updated \(Self.age(u, now: ctx.date))")
                        .font(.line(11 * s))
                        .foregroundStyle(Theme.muted)
                        .monospacedDigit()
                }
            }
        }
        .padding(.bottom, 8)
    }

    private static func age(_ d: Date, now: Date) -> String {
        let secs = max(0, Int(now.timeIntervalSince(d)))
        if secs < 10 { return "just now" }
        if secs < 60 { return "\(secs / 5 * 5)s ago" }
        if secs < 3600 { return "\(secs / 60) min ago" }
        return Fmt.time(d)
    }

    /// One chip per league with games today, live count first. Tap to jump.
    private struct Chip: Identifiable {
        let id: String      // block id to scroll to
        let label: String
        let live: Int
    }

    private var chips: [Chip] {
        var out: [Chip] = []
        var seen = Set<String>()
        for g in store.groups {
            for b in g.blocks {
                let key = b.leagueID.isEmpty ? b.id : b.leagueID
                guard !seen.contains(key) else { continue }
                seen.insert(key)
                let live = g.blocks.filter { ($0.leagueID.isEmpty ? $0.id : $0.leagueID) == key }
                    .reduce(0) { $0 + $1.rows.filter { $0.kind == .live }.count }
                out.append(Chip(id: b.id, label: b.title.leagueTag, live: live))
            }
        }
        return out
    }

    private func jumpBar(_ proxy: ScrollViewProxy) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(chips) { chip in
                    Button {
                        Haptics.tick()
                        withAnimation(.snappy) { proxy.scrollTo(chip.id, anchor: .top) }
                    } label: {
                        HStack(spacing: 4) {
                            Text(chip.label.uppercased())
                            if chip.live > 0 {
                                Text("\(chip.live)")
                                    .font(.head(11 * s, black: true))
                                    .foregroundStyle(Color.white)
                                    .padding(.horizontal, 5).padding(.vertical, 1)
                                    .background(Capsule().fill(Theme.coral))
                            }
                        }
                        .font(.head(13 * s))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 11).padding(.vertical, 6)
                        .background(Capsule().fill(Theme.card))
                        .overlay(Capsule().stroke(chip.live > 0 ? Theme.coral : Theme.cardLine, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(chip.live > 0 ? "\(chip.label), \(chip.live) live" : chip.label)
                }
            }
            .padding(.vertical, 6)
        }
        .padding(.horizontal, -16)
        .contentMargins(.horizontal, 16, for: .scrollContent)
        .background(Theme.paper)
    }

    /// Live games that are tight late in the game.
    private var closeRows: [Row] {
        var rows: [Row] = []
        for g in store.groups {
            for b in g.blocks {
                for r in b.rows where r.close {
                    var close = Row(kind: .live, left: "\(b.title.leagueTag): \(r.left)", right: r.right,
                                    search: r.search, game: r.game, art: r.art)
                    close.tv = r.tv
                    rows.append(close)
                }
            }
        }
        return rows
    }

    /// Every game across leagues, most worth watching first; finished games last.
    private var watchList: Block? {
        var open: [Row] = []
        var done: [Row] = []
        for g in store.groups {
            for b in g.blocks {
                for r in b.rows where (r.kind == .line || r.kind == .live) && r.sides.count == 2 {
                    var row = r
                    row.right = "\(b.title.leagueTag) · \(r.right)"
                    if r.kind == .live || r.sides.allSatisfy({ $0.score.isEmpty }) { open.append(row) } else { done.append(row) }
                }
            }
        }
        open.sort { (x: Row, y: Row) -> Bool in
            if x.watch != y.watch { return x.watch > y.watch }
            return (x.start ?? Date.distantFuture) < (y.start ?? Date.distantFuture)
        }
        done.sort { (x: Row, y: Row) -> Bool in x.watch > y.watch }
        for i in open.indices { open[i].rank = i + 1 }
        var rows: [Row] = []
        if !open.isEmpty { rows.append(Row(kind: .sub, left: "Best to watch")); rows += open }
        if !done.isEmpty {
            rows.append(Row(kind: .sub, left: "Already over"))
            rows += done.map { (r: Row) -> Row in var f = r; f.why = ""; return f }
        }
        return rows.isEmpty ? nil : Block(id: "watch", title: "Watch", rows: rows)
    }

    /// Every game across leagues, by status then start time.
    private var slate: Block? {
        var live: [(Date, Row)] = [], next: [(Date, Row)] = [], done: [(Date, Row)] = []
        for g in store.groups {
            for b in g.blocks {
                for r in b.rows where r.kind == .line || r.kind == .live {
                    guard let start = r.start else { continue }
                    var row = Row(kind: r.kind, left: "\(b.title.leagueTag) · \(r.left)", right: r.right, search: r.search, game: r.game, start: start, art: r.art)
                    row.tv = r.kind == .live || (r.game == nil && !r.isFinal) ? r.tv : nil
                    if r.kind == .live { live.append((start, row)) }
                    else if r.game != nil || r.isFinal { done.append((start, row)) }
                    else { next.append((start, row)) }
                }
            }
        }
        var rows: [Row] = []
        if !live.isEmpty { rows.append(Row(kind: .sub, left: "Live now")); rows += live.sorted { $0.0 < $1.0 }.map { $0.1 } }
        if !next.isEmpty { rows.append(Row(kind: .sub, left: "Up next")); rows += next.sorted { $0.0 < $1.0 }.map { $0.1 } }
        if !done.isEmpty { rows.append(Row(kind: .sub, left: "Final")); rows += done.sorted { $0.0 > $1.0 }.map { $0.1 } }
        return rows.isEmpty ? nil : Block(id: "slate", title: "Today's slate", rows: rows)
    }

    @ViewBuilder private func content(_ proxy: ScrollViewProxy) -> some View {
        freshness
        if sort == "watch" {
            if let ranked = watchList { BlockView(block: ranked, favorites: favorites) }
        } else if byTime {
            if let slate { BlockView(block: slate, favorites: favorites) }
        } else {
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                Section {
                    ForEach(store.groups) { group in
                        SportHeader(title: group.title, sport: group.blocks.first?.sport ?? "")
                        ForEach(group.blocks) { block in
                            BlockView(block: block, favorites: favorites, collapsible: true)
                                .id(block.id)
                        }
                    }
                } header: {
                    if chips.count > 1 { jumpBar(proxy) }
                }
            }
        }
        if store.groups.isEmpty && store.isLoading {
            ForEach(0..<4, id: \.self) { _ in SkeletonCard() }
        }
        if store.groups.isEmpty && !store.isLoading {
            EmptyState(icon: "sportscourt",
                       title: "No games",
                       message: "Nothing on the schedule for this day. Try another date, or tap Today.")
        }
        if store.offline || store.showingSaved {
            StatusLine(text: store.offline
                       ? "Can't reach the score feeds. Showing the last saved scores, updated \(Fmt.ago(store.updated))."
                       : "Showing saved scores, updated \(Fmt.ago(store.updated)), while the feeds respond.")
        }
        if !store.failures.isEmpty && !store.offline {
            StatusLine(text: "No response from: " + store.failures.joined(separator: ", ") + ".")
        }
        if store.offline || !store.failures.isEmpty {
            Button("Try again") {
                Task { await store.load(date: date, leagues: enabledLeagues) }
            }
            .font(.sans(13 * s, bold: true))
            .foregroundStyle(Theme.accent)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }
        if let updated = store.updated {
            StatusLine(text: "Via ESPN, NHL, MLB · updated \(Fmt.ago(updated)) (\(Fmt.time(updated)))")
        }
    }

    private func shift(_ days: Int) {
        date = Calendar.current.date(byAdding: .day, value: days, to: date) ?? date
    }
}
