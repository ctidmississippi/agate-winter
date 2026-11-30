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

struct RootView: View {
    @StateObject private var data = SlateData.shared
    @State private var path: [Dest] = []
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: 0) {
            SlateHeader(canGoBack: !path.isEmpty, back: { if !path.isEmpty { path.removeLast() } }, menu: { AnyView(menu) })
            NavigationStack(path: $path) {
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
            Button { path = [.dontMiss] } label: { Label("Don't Miss", systemImage: "bell.badge") }
            Button { path = [.polls] } label: { Label("Polls", systemImage: "list.number") }
            Button { path = [.ratings] } label: { Label("Deep cuts · BPI and FPI", systemImage: "chart.bar") }
            Button { path = [.olympics] } label: { Label("Winter and Summer Games", systemImage: "snowflake") }
            Button { path = [] } label: { Label("Home", systemImage: "house") }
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
