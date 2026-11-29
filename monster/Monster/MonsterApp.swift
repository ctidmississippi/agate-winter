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
    @State private var page: AppPage = .scores
    private var park: Park { Park(rawValue: parkRaw) ?? .fenway }

    var body: some View {
        GeometryReader { geo in
            if geo.size.width >= 820 {
                // Wide window (a Mac, or an iPad on its side): a rail on the left and the page filling the rest.
                HStack(spacing: 0) {
                    SidebarRail(selection: $page)
                    ZStack {
                        ForEach(AppPage.allCases) { p in
                            pageView(p)
                                .opacity(page == p ? 1 : 0)
                                .allowsHitTesting(page == p)
                                .accessibilityHidden(page != p)
                        }
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .environment(\.sidebar, true)
            } else {
                TabView {
                    ScoresView()
                        .tabItem { Label("Scores", systemImage: "sportscourt") }
                    StandingsView()
                        .tabItem { Label("Standings", systemImage: "list.number") }
                    RanksView()
                        .tabItem { Label("Ranks", systemImage: "trophy") }
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
        .background(park.wallDeep.ignoresSafeArea())
        .tint(park.paint)
        .environment(\.park, park)
        .preferredColorScheme(.dark)
        .onAppear { MacWindow.setMinimumSize() }
    }

    @ViewBuilder private func pageView(_ p: AppPage) -> some View {
        switch p {
        case .scores: ScoresView()
        case .standings: StandingsView()
        case .ranks: RanksView()
        }
    }
}
