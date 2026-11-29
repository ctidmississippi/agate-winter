import SwiftUI

@main
struct MonsterApp: App {
    init() {
        FontLoader.registerBundledFonts()
        URLCache.shared = URLCache(memoryCapacity: 30_000_000, diskCapacity: 150_000_000)
    }

    var body: some Scene {
        WindowGroup { RootView() }
    }
}

struct RootView: View {
    @AppStorage("park") private var parkRaw = Park.fenway.rawValue
    private var park: Park { Park(rawValue: parkRaw) ?? .fenway }

    var body: some View {
        TabView {
            ScoresView()
                .tabItem { Label("Scores", systemImage: "sportscourt") }
            StandingsView()
                .tabItem { Label("Standings", systemImage: "list.number") }
            RanksView()
                .tabItem { Label("Ranks", systemImage: "trophy") }
        }
        .tint(park.paint)
        .environment(\.park, park)
        .preferredColorScheme(.dark)
    }
}
