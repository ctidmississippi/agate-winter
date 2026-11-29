import SwiftUI

struct SeasonListView: View {
    @Environment(\.textScale) private var s
    @StateObject private var store = WinterStore()
    @AppStorage("favorites") private var favoritesRaw = "Ole Miss, Titans, Grizzlies, Predators"
    @AppStorage private var url: String
    @State private var selected = "All sports"
    @StateObject private var radar = RadarStore()
    let title: String
    let motto: String
    let resource: String

    init(title: String, motto: String, resource: String, urlKey: String) {
        self.title = title
        self.motto = motto
        self.resource = resource
        _url = AppStorage(wrappedValue: "", urlKey)
    }

    private var shown: [GroupSection] {
        selected == "All sports" ? store.sections : store.sections.filter { $0.title == selected }
    }

    var body: some View {
        NavigationStack {
            PageScroll {
                Masthead(title: title, motto: motto)
                Rule(height: 1)
                HStack {
                    Picker("Sport", selection: $selected) {
                        Text("All sports").tag("All sports")
                        ForEach(store.sections, id: \.title) { Text($0.title).tag($0.title) }
                    }
                    .pickerStyle(.menu)
                    .tint(Theme.accent)
                    Spacer()
                    if store.loading { ProgressView().controlSize(.small) }
                }
                .padding(.vertical, 6)
                DoubleRule()

                if !store.updated.isEmpty {
                    StatusLine(text: "Compiled \(store.updated). Updated when you ask for a refresh.")
                }
                if !store.note.isEmpty { StatusLine(text: store.note) }

                if selected == "All sports" { watchNext }

                ForEach(shown) { group in
                    SportHeader(title: group.title)
                    NextUpBanner(group: group)
                    if !group.checked.isEmpty || !group.source.isEmpty {
                        Text(["Checked \(group.checked)", group.source.isEmpty ? "" : "Source: \(group.source)"]
                            .filter { !$0.hasSuffix(" ") && $0 != "" }.joined(separator: " · "))
                            .font(.sans(10 * s))
                            .foregroundStyle(Theme.ink.opacity(0.55))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 2)
                    }
                    ForEach(group.blocks) { block in
                        BlockView(block: block, favorites: parseFavorites(favoritesRaw))
                    }
                }
                if store.sections.isEmpty && !store.loading {
                    StatusLine(text: "No data found. Check the URL in Settings or reinstall the app.")
                }
            }
            .refreshable { await store.load(urlString: url, resource: resource) }
            .task(id: url) {
                await store.load(urlString: url, resource: resource)
                await radar.load(urlString: url.isEmpty ? "" : url.replacingOccurrences(of: "\(resource).json", with: "events.json"))
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    /// Sport labels in events.json that belong to this hub.
    private var hubSports: Set<String> {
        resource == "winter"
            ? ["Skiing", "Figure skating", "Biathlon", "Luge", "Speed skating", "Short track", "Hockey"]
            : ["Cycling", "Aquatics", "Athletics", "Triathlon", "Gymnastics", "Wrestling", "Surfing", "Table tennis", "Rugby", "Running"]
    }

    /// The next few events from the Don't Miss calendar for these sports, each one a jump to its sport below.
    @ViewBuilder private var watchNext: some View {
        let today = Calendar.current.startOfDay(for: Date())
        let list = radar.events.filter { hubSports.contains($0.sport) && $0.endDate >= today }.prefix(5)
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 5) {
                Text("WHAT TO WATCH NEXT")
                    .font(.sans(10 * s, bold: true)).tracking(1.2).foregroundStyle(Theme.accent)
                ForEach(Array(list)) { e in
                    Button {
                        Haptics.tick()
                        if let g = store.sections.first(where: { $0.title.localizedCaseInsensitiveContains(e.sport)
                                                                  || e.sport.localizedCaseInsensitiveContains($0.title) }) {
                            selected = g.title
                        }
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(e.big ? "★" : "·").font(.sans(11 * s, bold: true)).foregroundStyle(Theme.accent)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(e.title).font(.head(14.5 * s, black: true)).foregroundStyle(Theme.ink)
                                Text(([e.sport, e.place ?? "", e.whenLabel].filter { !$0.isEmpty }).joined(separator: " · "))
                                    .font(.sans(10.5 * s)).foregroundStyle(Theme.muted)
                            }
                            Spacer(minLength: 0)
                            if let c = e.countdown {
                                Text(c.replacingOccurrences(of: "Starts ", with: "")).font(.sans(10 * s, bold: true))
                                    .foregroundStyle(Theme.accent)
                            } else {
                                Text("On now").font(.sans(10 * s, bold: true)).foregroundStyle(Theme.accent)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 8)
            .overlay(alignment: .bottom) { Rule(height: 0.5, color: Theme.rule) }
        }
    }
}


/// The next thing on a sport's calendar, pulled from its first current-season block.
struct NextUpBanner: View {
    @Environment(\.textScale) private var s
    let group: GroupSection

    private var next: Row? {
        for b in group.blocks where !b.title.contains("Results") && !b.title.hasPrefix("LA28") {
            if let r = b.rows.first(where: { $0.kind == .line || $0.kind == .live }) { return r }
        }
        return nil
    }

    var body: some View {
        if let r = next, !r.left.contains("ask for a refresh") {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("NEXT UP")
                    .font(.sans(10 * s, bold: true))
                    .tracking(0.8)
                    .foregroundStyle(Theme.accent)
                Text(r.right.isEmpty ? r.left : "\(r.left) · \(r.right)")
                    .font(.line(13 * s, bold: true))
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 4)
            .padding(.horizontal, 6)
            .background(Theme.shade)
        }
    }
}

/// One tab for Olympic seasons and the LA28 guide.
struct OlympicsView: View {
    @State private var season = "winter"

    var body: some View {
        VStack(spacing: 0) {
            Picker("Games", selection: $season) {
                Text("Winter").tag("winter")
                Text("Summer").tag("summer")
                Text("LA28 map").tag("map")
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Theme.paper)
            if season == "map" {
                LA28MapView()
            } else if season == "winter" {
                SeasonListView(title: "Winter Sports", motto: "“Snow, ice, and everything that slides.”",
                               resource: "winter", urlKey: "winterURL")
            } else {
                SeasonListView(title: "Summer Sports", motto: "“Every sport in the Games, in small type.”",
                               resource: "summer", urlKey: "summerURL")
            }
        }
        .background(Theme.paper.ignoresSafeArea())
    }
}
