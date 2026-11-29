import SwiftUI

@main
struct AgateApp: App {
    @Environment(\.scenePhase) private var phase

    init() {
        FontLoader.registerBundledFonts()
        URLCache.shared = URLCache(memoryCapacity: 30_000_000, diskCapacity: 150_000_000)
        Alerts.registerBackground()
        let bar = UITabBarAppearance()
        bar.configureWithOpaqueBackground()
        bar.backgroundColor = UIColor(Theme.paper)
        bar.shadowColor = UIColor(Theme.ink2)
        UITabBar.appearance().standardAppearance = bar
        UITabBar.appearance().scrollEdgeAppearance = bar
    }

    var body: some Scene {
        WindowGroup { RootView() }
            .onChange(of: phase) { _, new in
                if new == .background { Alerts.scheduleBackground() }
            }
    }
}

struct RootView: View {
    @AppStorage("textScale") private var textScale = 1.0
    @AppStorage("appearance") private var appearance = "system"
    @State private var tab = 0
    @State private var openGame: GameRef?

    private var scheme: ColorScheme? {
        switch appearance {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    var body: some View {
        TabView(selection: $tab) {
            CalendarHub()
                .tabItem { Label("Don't Miss", systemImage: "bell.badge") }
                .tag(0)
            ScoresView()
                .tabItem { Label("Scores", systemImage: "newspaper") }
                .tag(1)
            StandingsHub()
                .tabItem { Label("Standings", systemImage: "list.number") }
                .tag(2)
            OlympicsView()
                .tabItem { Label("Olympics", systemImage: "snowflake") }
                .tag(3)
        }
        .tint(Theme.accent)
        .environment(\.textScale, CGFloat(textScale))
        .preferredColorScheme(scheme)
        .onOpenURL { url in handle(url) }
        .sheet(item: $openGame) { GameDetailView(ref: $0) }
    }

    /// agate://tab/<n> switches tabs. agate://game/<eventID>?league=<id>&day=yyyyMMdd opens that box score.
    private func handle(_ url: URL) {
        guard url.scheme == "agate" else { return }
        if url.host == "tab", let n = Int(url.lastPathComponent), (0...3).contains(n) { tab = n; return }
        guard url.host == "game",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              let leagueID = items.first(where: { $0.name == "league" })?.value,
              let league = Catalog.all.first(where: { $0.id == leagueID }) else { return }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMdd"
        let day = items.first(where: { $0.name == "day" })?.value.flatMap { f.date(from: $0) } ?? Date()
        tab = 1
        openGame = GameRef(league: league, date: day, eventID: url.lastPathComponent)
    }
}
