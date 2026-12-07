import SwiftUI

struct ScoreboardView: View {
    let title: String
    let leagueIDs: [String]

    @EnvironmentObject private var data: SlateData
    @State private var leagueID: String
    @State private var date = Date()
    @State private var mode = "lines"
    @State private var quality = "all"
    @State private var conf = "ALL"
    @State private var within = false
    @State private var status = "all"
    @State private var games: [SGame] = []
    @State private var loading = false
    @State private var failed = false
    @State private var opening: GameRef?

    init(title: String, leagueIDs: [String]) {
        self.title = title
        self.leagueIDs = leagueIDs
        _leagueID = State(initialValue: leagueIDs.first ?? "")
    }

    private var league: League? { Catalog.league(leagueID) }
    private var isToday: Bool { Calendar.current.isDateInToday(date) }
    private var loadKey: String { "\(leagueID)|\(ESPNClient.ymd(date))" }

    private var confNames: [String] {
        Array(Set((data.confs[leagueID] ?? [:]).values)).sorted()
    }

    private var shown: [SGame] {
        var out: [SGame] = []
        for g in games {
            if status == "live" && g.state != .live { continue }
            if status == "final" && g.state != .post { continue }
            if status == "upcoming" && g.state != .pre { continue }
            if quality == "top25" && g.away.rank == nil && g.home.rank == nil { continue }
            if quality == "top50" || quality == "top100" {
                let cap = quality == "top50" ? 50 : 100
                let a = data.rate(g.leagueID, g.away.teamID)?.rank ?? 999
                let h = data.rate(g.leagueID, g.home.teamID)?.rank ?? 999
                if a > cap && h > cap { continue }
            }
            if conf != "ALL" {
                let map = data.confs[g.leagueID] ?? [:]
                if map[g.away.teamID] != conf && map[g.home.teamID] != conf { continue }
            }
            if within {
                guard let p = data.projection(g), p.margin <= 5 else { continue }
            }
            out.append(g)
        }
        return out
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(title.uppercased())
                    .font(.plate(40))
                    .tracking(1)
                    .foregroundColor(Slt.ink)
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 10)
                dateBar.padding(.horizontal, 16)
                filters.padding(.horizontal, 16).padding(.top, 14)
                Rectangle().fill(Slt.navyDeep).frame(height: 3).padding(.top, 14)
                games_
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 30)
            }
        }
        .background(Slt.lav.ignoresSafeArea())
        .task(id: loadKey) { await load() }
        .task(id: leagueID) {
            guard let l = league else { return }
            await data.ensureRatings(l)
            _ = await data.loadStandings(l)
        }
        .refreshable { await load(force: true) }
        .sheet(item: $opening) { GameDetailView(ref: $0) }
    }

    // MARK: Loading

    private func load(force: Bool = false) async {
        guard let l = league else { return }
        loading = true
        defer { loading = false }
        if isToday && force { await data.reload(ids: [l.id]) }
        if isToday, let t = data.today[l.id] {
            games = t
            failed = false
        } else {
            games = []
            if let g = await data.games(for: l, date: date) {
                games = g
                failed = false
            } else {
                failed = true
            }
        }
        // Keep a live board fresh without hammering the network.
        while !Task.isCancelled && isToday && games.contains(where: { $0.state == .live }) {
            try? await Task.sleep(nanoseconds: 45 * 1_000_000_000)
            if Task.isCancelled { break }
            await data.reload(ids: [l.id])
            if let t = data.today[l.id] { games = t }
        }
    }

    private func shift(_ days: Int) {
        if let d = Calendar.current.date(byAdding: .day, value: days, to: date) { date = d }
    }

    // MARK: Controls

    private var dateBar: some View {
        HStack(spacing: 10) {
            squareButton("arrowtriangle.left.fill") { shift(-1) }
            Text(Self.dateText(date))
                .font(.system(size: 19, weight: .regular, design: .monospaced))
                .foregroundColor(Slt.ink)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(Color.white)
                .overlay(Rectangle().stroke(Slt.navyDeep, lineWidth: 2))
            squareButton("arrowtriangle.right.fill") { shift(1) }
            HStack(spacing: 0) {
                seg("CARDS", "cards")
                seg("LINES", "lines")
                seg("TV", "tv")
            }
            .overlay(Rectangle().stroke(Slt.navyDeep, lineWidth: 2))
        }
    }

    private func squareButton(_ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16))
                .foregroundColor(Slt.navy)
                .frame(width: 48, height: 48)
                .background(Color.white)
                .overlay(Rectangle().stroke(Slt.navyDeep, lineWidth: 2))
        }
        .buttonStyle(.plain)
    }

    private func seg(_ label: String, _ key: String) -> some View {
        Button { mode = key } label: {
            Text(label)
                .plate(12, spacing: 1.5, color: mode == key ? .white : Slt.ink)
                .padding(.horizontal, 7)
                .frame(height: 48)
                .background(mode == key ? Slt.navy : Color.white)
        }
        .buttonStyle(.plain)
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: 12) {
            if leagueIDs.count > 1 {
                row("LEAGUE") {
                    ForEach(leagueIDs, id: \.self) { id in
                        BoxChip(label: (Catalog.league(id)?.title ?? id).uppercased(), selected: leagueID == id, size: 13) {
                            leagueID = id
                            conf = "ALL"
                        }
                    }
                }
            }
            if league.map({ Self.hasRatings($0) }) ?? false {
                row("QUALITY") {
                    BoxChip(label: "ALL", selected: quality == "all") { quality = "all" }
                    BoxChip(label: "TOP 25", selected: quality == "top25") { quality = "top25" }
                    BoxChip(label: "TOP 50", selected: quality == "top50") { quality = "top50" }
                    BoxChip(label: "TOP 100", selected: quality == "top100") { quality = "top100" }
                }
            }
            if !confNames.isEmpty {
                HStack(spacing: 12) {
                    FilterLabel(text: "CONFERENCE")
                    Menu {
                        Button("ALL") { conf = "ALL" }
                        ForEach(confNames, id: \.self) { n in Button(n) { conf = n } }
                    } label: {
                        HStack {
                            Text(conf.uppercased()).plate(18, spacing: 1, color: Slt.ink).lineLimit(1)
                            Spacer()
                            Image(systemName: "chevron.up.chevron.down").foregroundColor(Slt.ink)
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 44)
                        .background(Color.white)
                        .overlay(Capsule().stroke(Slt.navyDeep, lineWidth: 2))
                        .clipShape(Capsule())
                    }
                    BoxChip(label: "WITHIN 5", selected: within, size: 13) { within.toggle() }
                }
            }
            row("STATUS") {
                BoxChip(label: "ALL", selected: status == "all") { status = "all" }
                BoxChip(label: "LIVE", selected: status == "live") { status = "live" }
                BoxChip(label: "FINAL", selected: status == "final") { status = "final" }
                BoxChip(label: "UPCOMING", selected: status == "upcoming") { status = "upcoming" }
            }
        }
    }

    private func row<C: View>(_ label: String, @ViewBuilder _ content: () -> C) -> some View {
        HStack(spacing: 10) {
            FilterLabel(text: label)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) { content() }.padding(2)
            }
        }
    }

    static func hasRatings(_ l: League) -> Bool { SlateData.powerSpec(l) != nil }

    static func dateText(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "MMM dd, yyyy"
        return f.string(from: d)
    }

    // MARK: Game sections

    @ViewBuilder private var games_: some View {
        let list = shown
        if loading && games.isEmpty {
            ProgressView().frame(maxWidth: .infinity).padding(.top, 30)
        } else if failed && games.isEmpty {
            note("Couldn't load scores. Pull down to try again.")
        } else if list.isEmpty {
            note(games.isEmpty ? "No games on this day." : "No games match these filters.")
        } else if mode == "tv" {
            tvView(list)
        } else {
            section("LIVE", list.filter { $0.state == .live })
            section("UPCOMING", list.filter { $0.state == .pre })
            section("FINAL", list.filter { $0.state == .post })
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.cond(15)).foregroundColor(Slt.muted).frame(maxWidth: .infinity).padding(.top, 30)
    }

    @ViewBuilder private func section(_ name: String, _ items: [SGame]) -> some View {
        if !items.isEmpty {
            HStack {
                Text(name).plate(18, spacing: 5, color: Slt.navy)
                Spacer()
                Text("(\(items.count))").plate(18, spacing: 1, color: Slt.red)
            }
            .padding(.bottom, 6)
            Rectangle().fill(Slt.navy).frame(height: 3).padding(.bottom, 12)
            LazyVStack(spacing: 0) {
                ForEach(items) { g in
                    Button { open(g) } label: {
                        if mode == "cards" { cardView(g) } else { lineView(g) }
                    }
                    .buttonStyle(.plain)
                    Rectangle().fill(Color.gray.opacity(0.25)).frame(height: 1)
                }
            }
            .background(Color.white)
            .overlay(Rectangle().stroke(Slt.navyDeep, lineWidth: 3).allowsHitTesting(false))
            .padding(.bottom, 22)
        }
    }

    private func open(_ g: SGame) {
        guard let l = Catalog.league(g.leagueID) else { return }
        opening = GameRef(league: l, date: date, eventID: g.id)
    }

    // MARK: Lines (the colored-bar rows)

    private func lineView(_ g: SGame) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text(g.detail.uppercased())
                    .plate(16, spacing: 1.5, color: g.state == .live ? Slt.red : Slt.ink)
                    .lineLimit(1)
                Spacer(minLength: 6)
                if let p = data.projection(g) {
                    Text(p.label.uppercased()).plate(14, spacing: 1, color: Slt.ink).lineLimit(1)
                }
                Spacer(minLength: 6)
                Text(g.tv.uppercased()).plate(14, spacing: 1.5, color: Slt.ink).lineLimit(1)
            }
            VStack(spacing: 3) {
                bar(g, g.away)
                bar(g, g.home)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private func bar(_ g: SGame, _ s: SSide) -> some View {
        let fg: Color = s.darkText ? Slt.ink : .white
        let r = data.rate(g.leagueID, s.teamID)
        return HStack(spacing: 10) {
            Logo(url: s.logo, size: 24)
                .padding(3)
                .background(Slt.strip)
            if let rk = s.rank {
                Text("#\(rk)").font(.plate(17)).foregroundColor(fg)
            }
            Text(s.name).font(.plate(20)).tracking(0.5).foregroundColor(fg).lineLimit(1).minimumScaleFactor(0.6)
            if let r, r.rank < 900 {
                Text("\(Self.key(g)) \(r.rank)").font(.plate(14)).tracking(1).foregroundColor(fg.opacity(0.7))
            }
            Spacer(minLength: 4)
            if g.state != .pre {
                Text(s.score).font(.plate(24)).foregroundColor(fg)
                    .opacity(g.state == .post && !s.winner ? 0.7 : 1)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(s.color)
    }

    static func key(_ g: SGame) -> String {
        guard let l = Catalog.league(g.leagueID), let spec = SlateData.powerSpec(l) else { return "" }
        return spec.key.uppercased()
    }

    // MARK: Cards (bigger)

    private func cardView(_ g: SGame) -> some View {
        VStack(spacing: 8) {
            HStack {
                Text(g.detail.uppercased()).plate(16, spacing: 1.5, color: g.state == .live ? Slt.red : Slt.navy)
                Spacer()
                Text(g.tv.uppercased()).plate(14, spacing: 1.5, color: Slt.muted)
            }
            cardSide(g, g.away)
            cardSide(g, g.home)
            if let p = data.projection(g) {
                Text("MODEL: \(p.label.uppercased())")
                    .plate(13, spacing: 1.5, color: Slt.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(14)
    }

    private func cardSide(_ g: SGame, _ s: SSide) -> some View {
        HStack(spacing: 12) {
            Rectangle().fill(s.color).frame(width: 6, height: 46)
            Logo(url: s.logo, size: 40)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    if let rk = s.rank { Text("#\(rk)").font(.plate(18)).foregroundColor(Slt.muted) }
                    Text(s.name).font(.plate(24)).foregroundColor(Slt.ink).lineLimit(1).minimumScaleFactor(0.6)
                }
                if !s.record.isEmpty {
                    Text(s.record).font(.cond(14, "Medium")).foregroundColor(Slt.muted)
                }
            }
            Spacer()
            if g.state != .pre {
                Text(s.score).font(.plate(34)).foregroundColor(Slt.ink).opacity(g.state == .post && !s.winner ? 0.45 : 1)
            }
        }
    }

    // MARK: TV (grouped by network)

    @ViewBuilder private func tvView(_ list: [SGame]) -> some View {
        let groups = Dictionary(grouping: list) { $0.tv.isEmpty ? "NO TV LISTED" : $0.tv.uppercased() }
        let names = groups.keys.sorted { a, b in
            if a == "NO TV LISTED" { return false }
            if b == "NO TV LISTED" { return true }
            return a < b
        }
        ForEach(names, id: \.self) { n in
            HStack {
                Text(n).plate(18, spacing: 4, color: Slt.navy)
                Spacer()
                Text("(\(groups[n]?.count ?? 0))").plate(18, spacing: 1, color: Slt.red)
            }
            .padding(.bottom, 6)
            Rectangle().fill(Slt.navy).frame(height: 3).padding(.bottom, 8)
            LazyVStack(spacing: 0) {
                ForEach(groups[n] ?? []) { g in
                    Button { open(g) } label: {
                        HStack(spacing: 10) {
                            Text(g.detail.uppercased()).plate(15, spacing: 1, color: g.state == .live ? Slt.red : Slt.ink)
                                .frame(width: 92, alignment: .leading)
                            Logo(url: g.away.logo, size: 22)
                            Text(g.away.name).font(.plate(17)).foregroundColor(Slt.ink).lineLimit(1)
                            Text("@").font(.cond(14)).foregroundColor(Slt.muted)
                            Logo(url: g.home.logo, size: 22)
                            Text(g.home.name).font(.plate(17)).foregroundColor(Slt.ink).lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                    }
                    .buttonStyle(.plain)
                    Rectangle().fill(Color.gray.opacity(0.25)).frame(height: 1)
                }
            }
            .background(Color.white)
            .overlay(Rectangle().stroke(Slt.navyDeep, lineWidth: 3).allowsHitTesting(false))
            .padding(.bottom, 22)
        }
    }
}
