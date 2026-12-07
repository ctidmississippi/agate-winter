import SwiftUI

enum Dest: Hashable {
    case scoreboard(String)
    case standings(String)
    case dontMiss
    case ratings
    case polls
    case olympics
}

enum PanelStyle {
    case fantasy, gridiron, sheet, parquet, street, hardwood, saturday, net, diamond, pitch, links, circuit, octagon
}

struct Panel: Identifiable {
    let id: String
    let title: String
    let leagueIDs: [String]
    let style: PanelStyle
    var noun = "GAMES"

    static let all: [Panel] = [
        Panel(id: "dontmiss", title: "Don't Miss", leagueIDs: [], style: .fantasy),
        Panel(id: "gridiron", title: "The Gridiron", leagueIDs: ["nfl"], style: .gridiron),
        Panel(id: "sheet", title: "The Sheet", leagueIDs: ["nhl", "chockey-m", "chockey-w"], style: .sheet),
        Panel(id: "parquet", title: "The Parquet", leagueIDs: ["nba", "wnba"], style: .parquet),
        Panel(id: "street", title: "State Street", leagueIDs: ["cbb-m"], style: .street),
        Panel(id: "hardwood", title: "The Hardwood", leagueIDs: ["cbb-w"], style: .hardwood),
        Panel(id: "saturday", title: "Saturday", leagueIDs: ["cfb-fbs", "cfb-fcs"], style: .saturday),
        Panel(id: "net", title: "The Net", leagueIDs: ["atp", "wta"], style: .net, noun: "MATCHES"),
        Panel(id: "diamond", title: "The Diamond", leagueIDs: ["mlb", "cbase"], style: .diamond),
        Panel(id: "pitch", title: "The Pitch", leagueIDs: ["epl", "mls", "ucl", "liga", "seriea", "bundes", "ligue1", "csoc-m", "csoc-w"],
              style: .pitch, noun: "MATCHES"),
        Panel(id: "links", title: "The Links", leagueIDs: ["pga", "lpga"], style: .links, noun: "EVENTS"),
        Panel(id: "circuit", title: "The Circuit", leagueIDs: ["f1", "nascar"], style: .circuit, noun: "RACES"),
        Panel(id: "octagon", title: "The Octagon", leagueIDs: ["ufc"], style: .octagon, noun: "CARDS"),
        Panel(id: "court", title: "Campus Courts", leagueIDs: ["cvb-w", "cfh-w"], style: .net, noun: "MATCHES"),
    ]

    static func find(_ id: String) -> Panel? { all.first { $0.id == id } }

    /// Header and body colors.
    var head: Color {
        switch style {
        case .fantasy: return Slt.red
        case .gridiron: return Color(uiColor: UIColor(hex: 0x0b4a6e))
        case .sheet: return Color(uiColor: UIColor(hex: 0xe3edf7))
        case .parquet: return Color(uiColor: UIColor(hex: 0xd4a574))
        case .street: return Color(uiColor: UIColor(hex: 0x0033a0))
        case .hardwood: return Color(uiColor: UIColor(hex: 0x40256e))
        case .saturday: return Color(uiColor: UIColor(hex: 0x1a4a2c))
        case .net: return Color(uiColor: UIColor(hex: 0xe8c99b))
        case .diamond: return Color(uiColor: UIColor(hex: 0x8c3b24))
        case .pitch: return Color(uiColor: UIColor(hex: 0x2e7d3a))
        case .links: return Color(uiColor: UIColor(hex: 0x4f7a1f))
        case .circuit: return Color(uiColor: UIColor(hex: 0x2b2b2b))
        case .octagon: return Color(uiColor: UIColor(hex: 0x7a1020))
        }
    }

    /// Light panels draw their body in the header color; dark ones open onto cream.
    var lightBody: Bool {
        switch style {
        case .sheet, .parquet, .net: return true
        default: return false
        }
    }

    var headInk: Color {
        switch style {
        case .sheet, .net: return Slt.ink
        case .parquet: return Color(uiColor: UIColor(hex: 0x3b2412))
        default: return .white
        }
    }

    var border: Color {
        switch style {
        case .parquet: return Color(uiColor: UIColor(hex: 0x3b2412))
        case .sheet, .net: return Slt.navyDeep
        case .gridiron: return Color(uiColor: UIColor(hex: 0x14161c))
        default: return head
        }
    }

    var accent: Color {
        switch style {
        case .parquet: return Color(uiColor: UIColor(hex: 0x0b6b2f))
        case .net: return Color(uiColor: UIColor(hex: 0x9a1b1b))
        case .sheet: return Slt.navy
        default: return head
        }
    }
}

// MARK: - Panel decoration

struct PanelBG: View {
    let style: PanelStyle
    let panel: Panel

    var body: some View {
        ZStack {
            switch style {
            case .gridiron:
                LinearGradient(colors: [Color(uiColor: UIColor(hex: 0x0b4a6e)), Color(uiColor: UIColor(hex: 0x4a1224))],
                               startPoint: .leading, endPoint: .trailing)
            case .saturday:
                LinearGradient(colors: [Color(uiColor: UIColor(hex: 0x1d5a35)), Color(uiColor: UIColor(hex: 0x0f2e1c))],
                               startPoint: .top, endPoint: .bottom)
            default:
                panel.head
            }
            Canvas { ctx, size in
                var p = Path()
                switch style {
                case .parquet:
                    var x: CGFloat = -size.height
                    while x < size.width {
                        p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x + size.height, y: size.height))
                        p.move(to: CGPoint(x: x + size.height, y: 0)); p.addLine(to: CGPoint(x: x, y: size.height))
                        x += 90
                    }
                    ctx.stroke(p, with: .color(Color.black.opacity(0.10)), lineWidth: 1)
                case .net:
                    var x: CGFloat = 0
                    while x < size.width {
                        p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: size.height))
                        x += 70
                    }
                    ctx.stroke(p, with: .color(Color.black.opacity(0.08)), lineWidth: 1)
                case .sheet:
                    for (x, c) in [(0.30, Color.blue), (0.50, Color.red), (0.68, Color.blue)] {
                        var q = Path()
                        q.move(to: CGPoint(x: size.width * x, y: 0)); q.addLine(to: CGPoint(x: size.width * x, y: size.height))
                        ctx.stroke(q, with: .color(c.opacity(0.22)), lineWidth: 1.5)
                    }
                default:
                    break
                }
            }
        }
    }
}

struct CourtStrip: View {
    let a: Color
    let b: Color
    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<22, id: \.self) { i in
                Rectangle().fill(i % 2 == 0 ? a : b)
            }
        }
        .frame(height: 10)
    }
}

// MARK: - Hub

struct HubView: View {
    @EnvironmentObject private var data: SlateData
    @EnvironmentObject private var nav: Nav
    @AppStorage("hiddenPanels") private var hiddenRaw = ""
    @AppStorage("dataSaver") private var dataSaver = false
    @State private var open: Set<String> = []
    @State private var showPick = false

    private var hidden: Set<String> { Set(hiddenRaw.split(separator: ",").map(String.init)) }
    private var visible: [Panel] { Panel.all.filter { !hidden.contains($0.id) } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Button { showPick = true } label: {
                    Text("PICK YOUR SPORTS")
                        .plate(15, spacing: 3, color: .white)
                        .padding(.horizontal, 36)
                        .padding(.vertical, 14)
                        .background(SlantShape().fill(Slt.navy))
                }
                .buttonStyle(.plain)
                ForEach(visible) { panel in
                    panelView(panel)
                }
                if let u = data.updated {
                    Text("Updated \(Fmt.ago(u)) · ESPN")
                        .font(.cond(13)).foregroundColor(Slt.muted)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 22)
            .padding(.bottom, 30)
        }
        .background(Slt.cream.ignoresSafeArea())
        .refreshable { await data.loadToday(force: true) }
        .task {
            await data.loadToday()
            await data.loadNext(visible.compactMap { $0.leagueIDs.first })
            // Refresh only the leagues with a live game, which keeps data use small.
            while !Task.isCancelled && !data.liveIDs.isEmpty {
                try? await Task.sleep(nanoseconds: (dataSaver ? 120 : 60) * 1_000_000_000)
                if Task.isCancelled { break }
                await data.reload(ids: data.liveIDs)
            }
        }
        .sheet(isPresented: $showPick) { PickSportsSheet(hiddenRaw: $hiddenRaw) }
    }

    // MARK: Panels

    @ViewBuilder private func panelView(_ panel: Panel) -> some View {
        if panel.style == .fantasy {
            Button { nav.path.append(Dest.dontMiss) } label: {
                HStack {
                    Text(panel.title.uppercased()).plate(26, spacing: 3, color: .white)
                    Spacer()
                    Image(systemName: "chevron.right").foregroundColor(.white)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 24)
                .background(panel.head)
                .overlay(Rectangle().stroke(Color(uiColor: UIColor(hex: 0x7a0013)), lineWidth: 2))
            }
            .buttonStyle(.plain)
        } else {
            VStack(spacing: 0) {
                let isOpen = open.contains(panel.id)
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        if isOpen { open.remove(panel.id) } else { open.insert(panel.id) }
                    }
                } label: {
                    header(panel, isOpen: isOpen)
                }
                .buttonStyle(.plain)
                if isOpen { expanded(panel) }
                if panel.style == .street || panel.style == .hardwood {
                    CourtStrip(a: Color(uiColor: UIColor(hex: 0xb98c4e)), b: Color(uiColor: UIColor(hex: 0xd4a574)))
                }
            }
            .overlay(Rectangle().stroke(panel.border, lineWidth: panel.lightBody || panel.style == .gridiron ? 4 : 2).allowsHitTesting(false))
        }
    }

    private func rightLabel(_ panel: Panel) -> String {
        let n = data.count(panel.leagueIDs)
        if n > 0 { return "\(n) TODAY" }
        if let next = data.nextLabel(panel.leagueIDs) { return "NEXT: \(next)" }
        return data.updated == nil ? "" : "NONE TODAY"
    }

    private func header(_ panel: Panel, isOpen: Bool) -> some View {
        HStack {
            Text(panel.title.uppercased()).plate(26, spacing: 3, color: panel.headInk)
            Spacer()
            Text(rightLabel(panel)).plate(16, spacing: 2, color: panel.headInk)
            Image(systemName: isOpen ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill")
                .font(.system(size: 14)).foregroundColor(panel.headInk)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 24)
        .background(PanelBG(style: panel.style, panel: panel))
    }

    @ViewBuilder private func expanded(_ panel: Panel) -> some View {
        let n = data.count(panel.leagueIDs)
        let ink: Color = panel.style == .parquet ? Color(uiColor: UIColor(hex: 0x3b2412)) : Slt.ink
        VStack(alignment: .leading, spacing: 12) {
            if n > 0 {
                Text("\(panel.title.uppercased()) · TODAY").plate(18, spacing: 4, color: panel.accent)
                Text("\(n) \(panel.noun) TODAY").font(.plate(34)).foregroundColor(ink)
            } else if let next = data.nextLabel(panel.leagueIDs) {
                Text("\(panel.title.uppercased()) · \(next)").plate(18, spacing: 4, color: panel.accent)
                Text("NOTHING TODAY, NEXT UP \(next)").font(.plate(28)).foregroundColor(ink)
            } else {
                Text("\(panel.title.uppercased())").plate(18, spacing: 4, color: panel.accent)
                Text("NOTHING SCHEDULED").font(.plate(28)).foregroundColor(ink)
            }
            actions(panel)
            gameList(panel, ink: ink)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(panel.lightBody ? AnyView(PanelBG(style: panel.style, panel: panel)) : AnyView(Slt.paper))
    }

    private func actions(_ panel: Panel) -> some View {
        let standingsIDs = panel.leagueIDs.filter { Catalog.league($0)?.hasStandings ?? false }
        let teamPanel = panel.leagueIDs.contains { Catalog.league($0)?.kind == .team }
        let ranked = panel.leagueIDs.contains { Catalog.league($0)?.hasRankings ?? false }
        let line = panel.lightBody ? panel.accent : panel.border
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                if teamPanel {
                    Button { nav.path.append(Dest.scoreboard(panel.id)) } label: { actionLabel("SCORES", line) }.buttonStyle(.plain)
                }
                if !standingsIDs.isEmpty {
                    Button { nav.path.append(Dest.standings(panel.id)) } label: { actionLabel("STANDINGS", line) }.buttonStyle(.plain)
                }
                if ranked {
                    Button { nav.path.append(Dest.polls) } label: { actionLabel("RANKINGS", line) }.buttonStyle(.plain)
                }
                if panel.leagueIDs.contains(where: { SlateData.powerSpec(Catalog.league($0) ?? Catalog.all[0]) != nil }) {
                    Button { nav.path.append(Dest.ratings) } label: { actionLabel("DEEP CUTS", line) }.buttonStyle(.plain)
                }
                if !teamPanel {
                    Button { nav.path.append(Dest.polls) } label: { actionLabel("RANKINGS", line) }.buttonStyle(.plain)
                }
            }
            .padding(2)
        }
    }

    private func actionLabel(_ text: String, _ line: Color) -> some View {
        Text(text)
            .plate(15, spacing: 3, color: Slt.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Slt.strip)
            .overlay(Rectangle().stroke(line, lineWidth: 2))
    }

    // MARK: Game list

    @ViewBuilder private func gameList(_ panel: Panel, ink: Color) -> some View {
        let teamIDs = panel.leagueIDs.filter { Catalog.league($0)?.kind == .team }
        let all: [SGame] = teamIDs.flatMap { data.today[$0] ?? [] }.sorted { ($0.start ?? .distantFuture) < ($1.start ?? .distantFuture) }
        let cut = Array(all.prefix(10))
        ForEach(cut) { g in
            MiniGame(game: g, ink: ink, multi: teamIDs.count > 1)
        }
        if all.count > cut.count {
            Button { nav.path.append(Dest.scoreboard(panel.id)) } label: {
                Text("ALL \(all.count) GAMES →").plate(15, spacing: 3, color: panel.accent)
            }
            .buttonStyle(.plain)
        }
        let others = panel.leagueIDs.filter { Catalog.league($0)?.kind != .team }
        ForEach(others, id: \.self) { id in
            ForEach((data.blocks[id] ?? []).prefix(4)) { b in
                BlockView(block: b, favorites: [])
            }
        }
    }
}

struct MiniGame: View {
    let game: SGame
    let ink: Color
    var multi = false
    @State private var opening: GameRef?

    var body: some View {
        Button {
            if let l = Catalog.league(game.leagueID) { opening = GameRef(league: l, date: Date(), eventID: game.id) }
        } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(game.detail.uppercased() == "FINAL" ? "FINAL" : game.detail)
                        .font(.cond(17, "Medium"))
                        .foregroundColor(game.state == .live ? Slt.red : ink)
                        .lineLimit(1)
                    Text(game.tv.isEmpty && multi ? (Catalog.league(game.leagueID)?.title.leagueTag.uppercased() ?? "") : game.tv.uppercased())
                        .plate(12, spacing: 1, color: ink)
                        .lineLimit(1)
                }
                .frame(width: 96, alignment: .leading)
                VStack(alignment: .leading, spacing: 4) {
                    line(game.away)
                    line(game.home)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 8)
            .overlay(alignment: .bottom) { Rectangle().fill(ink.opacity(0.25)).frame(height: 1) }
        }
        .buttonStyle(.plain)
        .sheet(item: $opening) { GameDetailView(ref: $0) }
    }

    private func line(_ s: SSide) -> some View {
        HStack(spacing: 8) {
            Logo(url: s.logo, size: 22)
            Text(s.name).font(.plate(18)).foregroundColor(ink).lineLimit(1)
            Spacer(minLength: 6)
            if game.state != .pre {
                Text(s.score).font(.plate(20)).foregroundColor(ink).opacity(game.state == .post && !s.winner ? 0.5 : 1)
            }
        }
    }
}

struct SlantShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.width * 0.06, y: 0))
        p.addLine(to: CGPoint(x: r.width, y: 0))
        p.addLine(to: CGPoint(x: r.width * 0.94, y: r.height))
        p.addLine(to: CGPoint(x: 0, y: r.height))
        p.closeSubpath()
        return p
    }
}

struct PickSportsSheet: View {
    @Binding var hiddenRaw: String
    @Environment(\.dismiss) private var dismiss

    private var hidden: Set<String> { Set(hiddenRaw.split(separator: ",").map(String.init)) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Panel.all) { p in
                        Toggle(isOn: Binding(
                            get: { !hidden.contains(p.id) },
                            set: { on in
                                var h = hidden
                                if on { h.remove(p.id) } else { h.insert(p.id) }
                                hiddenRaw = h.sorted().joined(separator: ",")
                            }
                        )) {
                            Text(p.title.uppercased()).plate(16, spacing: 2, color: Slt.ink)
                        }
                    }
                } footer: {
                    Text("Switch off the sports you don't follow. They disappear from the home page.")
                }
            }
            .navigationTitle("Pick your sports")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.large])
    }
}
