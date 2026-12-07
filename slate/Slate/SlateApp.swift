import SwiftUI

@main
struct SlateApp: App {
    init() {
        FontLoader.registerBundledFonts()
        URLCache.shared = URLCache(memoryCapacity: 30_000_000, diskCapacity: 150_000_000)
        Alerts.registerBackground()
    }

    var body: some Scene {
        WindowGroup { RootView() }
    }
}

final class Nav: ObservableObject {
    @Published var path: [Dest] = []
}

struct RootView: View {
    @StateObject private var data = SlateData.shared
    @StateObject private var nav = Nav()
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: 0) {
            SlateHeader(canGoBack: !nav.path.isEmpty, back: { if !nav.path.isEmpty { nav.path.removeLast() } }, menu: { AnyView(menu) })
            NavigationStack(path: $nav.path) {
                HubView()
                    .toolbar(.hidden, for: .navigationBar)
                    .navigationDestination(for: Dest.self) { dest in
                        destination(dest).toolbar(.hidden, for: .navigationBar)
                    }
            }
            WireTicker()
        }
        .background(Slt.navy.ignoresSafeArea(edges: .top))
        .environmentObject(data)
        .environmentObject(nav)
        .preferredColorScheme(.light)
        .tint(Slt.navy)
        .sheet(isPresented: $showSettings) { SettingsView() }
    }

    @ViewBuilder private func destination(_ d: Dest) -> some View {
        switch d {
        case .scoreboard(let id):
            let p = Panel.find(id)
            ScoreboardView(title: "Scoreboard",
                           leagueIDs: (p?.leagueIDs ?? []).filter { Catalog.league($0)?.kind == .team })
        case .standings(let id):
            let p = Panel.find(id)
            SlateStandingsView(title: "Standings", leagueIDs: (p?.leagueIDs ?? []).filter { Catalog.league($0)?.hasStandings ?? false })
        case .dontMiss: CalendarHub()
        case .ratings: StandingsHubRatings()
        case .polls: PollsView()
        case .olympics: OlympicsView()
        }
    }

    private var menu: some View {
        Menu {
            Button { nav.path = [.dontMiss] } label: { Label("Don't Miss", systemImage: "bell.badge") }
            Button { nav.path = [.polls] } label: { Label("Polls", systemImage: "list.number") }
            Button { nav.path = [.ratings] } label: { Label("Deep cuts · BPI and FPI", systemImage: "chart.bar") }
            Button { nav.path = [.olympics] } label: { Label("Winter and Summer Games", systemImage: "snowflake") }
            Button { nav.path = [] } label: { Label("Home", systemImage: "house") }
            Button { showSettings = true } label: { Label("Settings", systemImage: "gearshape") }
        } label: {
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 48, height: 48)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.white.opacity(0.4), lineWidth: 1))
        }
    }
}

/// Ratings page with the cream background.
struct StandingsHubRatings: View {
    var body: some View { RatingsView() }
}
