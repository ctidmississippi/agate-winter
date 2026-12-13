import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

@main
struct AgateApp: App {
    @Environment(\.scenePhase) private var phase
    #if os(macOS)
    @StateObject private var menuModel = MenuBarModel()
    #endif

    init() {
        FontLoader.registerBundledFonts()
        URLCache.shared = URLCache(memoryCapacity: 30_000_000, diskCapacity: 150_000_000)
        Alerts.registerBackground()
        #if os(iOS)
        let bar = UITabBarAppearance()
        bar.configureWithOpaqueBackground()
        bar.backgroundColor = UIColor(Theme.card)
        bar.shadowColor = UIColor(Theme.rule)
        let label = UIFont(name: "FiraSansExtraCondensed-Bold", size: 12) ?? UIFont.boldSystemFont(ofSize: 12)
        for item in [bar.stackedLayoutAppearance, bar.inlineLayoutAppearance, bar.compactInlineLayoutAppearance] {
            item.normal.titleTextAttributes = [.font: label]
            item.selected.titleTextAttributes = [.font: label]
        }
        let seg = UISegmentedControl.appearance()
        seg.selectedSegmentTintColor = UIColor(Theme.coral)
        seg.backgroundColor = UIColor(Theme.card)
        let segFont = UIFont(name: "FiraSansExtraCondensed-Bold", size: 14) ?? UIFont.boldSystemFont(ofSize: 14)
        seg.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: segFont], for: .selected)
        seg.setTitleTextAttributes([.foregroundColor: UIColor(Theme.ink), .font: segFont], for: .normal)
        UITabBar.appearance().standardAppearance = bar
        UITabBar.appearance().scrollEdgeAppearance = bar
        #endif
    }

    var body: some Scene {
        #if os(macOS)
        Window("Scoreboard", id: "main") {
            RootView()
                .frame(minWidth: 820, minHeight: 600)
        }
        .defaultSize(width: 1080, height: 780)
        .commands { MacCommands() }

        MenuBarExtra {
            MenuBarContent(model: menuModel)
        } label: {
            MenuBarLabel(model: menuModel)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .frame(width: 560, height: 640)
        }
        #else
        WindowGroup { RootView() }
            .onChange(of: phase) { _, new in
                if new == .background { Alerts.scheduleBackground() }
            }
        #endif
    }
}

#if os(macOS)
/// Menu bar commands: jump between sections, refresh, and move between days.
struct MacCommands: Commands {
    var body: some Commands {
        CommandGroup(after: .sidebar) {
            Button("Don't Miss") { NotificationCenter.default.post(name: .scoreboardTab, object: 0) }
                .keyboardShortcut("1")
            Button("Scores") { NotificationCenter.default.post(name: .scoreboardTab, object: 1) }
                .keyboardShortcut("2")
            Button("Standings") { NotificationCenter.default.post(name: .scoreboardTab, object: 2) }
                .keyboardShortcut("3")
            Button("Olympics") { NotificationCenter.default.post(name: .scoreboardTab, object: 3) }
                .keyboardShortcut("4")
            Divider()
            Button("Refresh") { NotificationCenter.default.post(name: .scoreboardRefresh, object: nil) }
                .keyboardShortcut("r")
            Button("Previous Day") { NotificationCenter.default.post(name: .scoreboardDay, object: -1) }
                .keyboardShortcut("[")
            Button("Next Day") { NotificationCenter.default.post(name: .scoreboardDay, object: 1) }
                .keyboardShortcut("]")
            Button("Today") { NotificationCenter.default.post(name: .scoreboardDay, object: 0) }
                .keyboardShortcut("t")
        }
    }
}
#endif

struct RootView: View {
    @AppStorage("textScale") private var textScale = 1.0
    @AppStorage("appearance") private var appearance = "dark"
    @State private var tab = 0
    @State private var openGame: GameRef?

    private var scheme: ColorScheme? {
        switch appearance {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    private struct NavItem: Identifiable {
        let id: Int
        let title: String
        let icon: String
    }

    private let sections = [
        NavItem(id: 0, title: "DON'T MISS", icon: "bell.badge"),
        NavItem(id: 1, title: "SCORES", icon: "newspaper"),
        NavItem(id: 2, title: "STANDINGS", icon: "list.number"),
        NavItem(id: 3, title: "OLYMPICS", icon: "snowflake"),
    ]

    @ViewBuilder private func page(_ n: Int) -> some View {
        switch n {
        case 0: CalendarHub()
        case 1: ScoresView()
        case 2: StandingsHub()
        default: OlympicsView()
        }
    }

    var body: some View {
        container
            .tint(Theme.coral)
            .environment(\.textScale, CGFloat(textScale))
            .preferredColorScheme(scheme)
            .onOpenURL { url in handle(url) }
            .sheet(item: $openGame) { GameDetailView(ref: $0) }
    }

    @ViewBuilder private var container: some View {
        #if os(macOS)
        NavigationSplitView {
            List(selection: Binding<Int?>(get: { tab }, set: { if let v = $0 { tab = v } })) {
                ForEach(sections) { sec in
                    Label(sec.title, systemImage: sec.icon)
                        .font(.head(16))
                        .tag(sec.id)
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 170, ideal: 190, max: 240)
        } detail: {
            page(tab)
                .frame(maxWidth: 860)
                .frame(maxWidth: .infinity)
                .background(Theme.paper)
        }
        .onReceive(NotificationCenter.default.publisher(for: .scoreboardTab)) { note in
            if let n = note.object as? Int, (0...3).contains(n) { tab = n }
        }
        #else
        TabView(selection: $tab) {
            ForEach(sections) { sec in
                page(sec.id)
                    .tabItem { Label(sec.title, systemImage: sec.icon) }
                    .tag(sec.id)
            }
        }
        #endif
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
