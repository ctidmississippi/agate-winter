import SwiftUI

private struct WidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// Endless right-to-left scroller driven by one linear animation, so it glides instead of stepping.
struct Marquee<Content: View>: View {
    let speed: Double
    let content: Content
    @State private var width: CGFloat = 0

    init(speed: Double = 38, @ViewBuilder content: () -> Content) {
        self.speed = speed
        self.content = content()
    }

    var body: some View {
        GeometryReader { geo in
            MarqueeRunner(width: width, speed: speed, viewWidth: geo.size.width, content: content)
                .id(Int(width))
        }
        .clipped()
        .onPreferenceChange(WidthKey.self) { width = $0 }
    }
}

private struct MarqueeRunner<C: View>: View {
    let width: CGFloat
    let speed: Double
    let viewWidth: CGFloat
    let content: C
    @State private var x: CGFloat = 0

    var body: some View {
        HStack(spacing: 0) {
            content.background(GeometryReader { g in
                Color.clear.preference(key: WidthKey.self, value: g.size.width)
            })
            content
        }
        .fixedSize()
        .offset(x: x)
        .frame(width: viewWidth, alignment: .leading)
        .onAppear {
            guard width > 1 else { return }
            withAnimation(.linear(duration: Double(width) / speed).repeatForever(autoreverses: false)) {
                x = -width
            }
        }
    }
}

/// The sticky bottom ticker: headlines on top, a league's games below, and a gear to pick the league.
struct WireTicker: View {
    @EnvironmentObject private var data: SlateData
    @AppStorage("tickerLeague") private var tickerLeague = "nba"
    @State private var pick = false

    static let choices: [(String, String)] = [
        ("nba", "NBA"), ("nfl", "NFL"), ("nhl", "NHL"), ("cbb-m", "Men's college hoops"),
        ("cbb-w", "Women's college hoops"), ("cfb-fbs", "College football"), ("mlb", "MLB"),
        ("epl", "Premier League"), ("mls", "MLS"),
    ]

    private var label: String {
        (Catalog.league(tickerLeague)?.title.leagueTag ?? "NBA").uppercased()
    }

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                strip(tag: "WIRE") { wire }
                Rectangle().fill(Slt.navyDeep.opacity(0.35)).frame(height: 1)
                strip(tag: label) { scores }
            }
            Button { pick = true } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 22))
                    .foregroundColor(Color(red: 0.7, green: 0.72, blue: 0.78))
                    .frame(width: 50)
                    .frame(maxHeight: .infinity)
                    .background(Slt.navy)
            }
            .buttonStyle(.plain)
        }
        .frame(height: 76)
        .overlay(alignment: .top) { Rectangle().fill(Slt.navyDeep).frame(height: 2) }
        .confirmationDialog("Scores ticker", isPresented: $pick) {
            ForEach(Self.choices, id: \.0) { c in
                Button(c.1) { tickerLeague = c.0 }
            }
        }
    }

    private func strip<C: View>(tag: String, @ViewBuilder _ content: () -> C) -> some View {
        HStack(spacing: 0) {
            Text(tag).plate(13, spacing: 3, color: .white)
                .frame(width: 64, alignment: .center)
                .frame(maxHeight: .infinity)
                .background(Slt.navy)
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Slt.strip)
        }
    }

    @ViewBuilder private var wire: some View {
        if data.wire.isEmpty {
            Text("Headlines appear here once games finish.")
                .font(.cond(15)).foregroundColor(Slt.muted).padding(.leading, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            Marquee(speed: 34) {
                HStack(spacing: 22) {
                    ForEach(data.wire) { w in
                        HStack(spacing: 8) {
                            Text(w.tag).plate(13, spacing: 1.5, color: .white)
                                .padding(.horizontal, 8).padding(.vertical, 4).background(Slt.red)
                            Text(w.text).font(.cond(16)).foregroundColor(Slt.ink)
                        }
                    }
                }
                .padding(.trailing, 40)
            }
        }
    }

    @ViewBuilder private var scores: some View {
        let list = data.today[tickerLeague] ?? []
        if list.isEmpty {
            Text(data.updated == nil ? "Loading…" : "No games today.")
                .font(.cond(15)).foregroundColor(Slt.muted).padding(.leading, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            Marquee(speed: 30) {
                HStack(spacing: 26) {
                    ForEach(list) { g in
                        HStack(spacing: 6) {
                            Rectangle().fill(g.away.color).frame(width: 4, height: 18)
                            Text(g.away.abbr).font(.plate(16)).foregroundColor(Slt.ink)
                            Text(g.state == .pre ? "@" : g.away.score).font(.cond(15)).foregroundColor(Slt.muted)
                            Rectangle().fill(g.home.color).frame(width: 4, height: 18)
                            Text(g.home.abbr).font(.plate(16)).foregroundColor(Slt.ink)
                            if g.state != .pre {
                                Text(g.home.score).font(.cond(15)).foregroundColor(Slt.muted)
                            }
                            Text(g.state == .pre ? g.detail : (g.state == .post ? "FINAL" : g.detail))
                                .font(.cond(14))
                                .foregroundColor(g.state == .live ? Slt.red : Slt.ink)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .overlay(Rectangle().stroke(Slt.muted.opacity(0.6), lineWidth: 1))
                        }
                    }
                }
                .padding(.trailing, 40)
            }
        }
    }
}
