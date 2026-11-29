import WidgetKit
import SwiftUI
#if canImport(ActivityKit) && !targetEnvironment(macCatalyst)
import ActivityKit
#endif

// A "Don't Miss" widget: the next big events from events.json, a file of a few kilobytes.
// See README.txt in this folder for the Xcode steps.

private let feedURL = "https://raw.githubusercontent.com/ctidmississippi/agate-winter/main/events.json"
private let cacheKey = "widgetEventsCache"

struct MiniEvent: Decodable, Identifiable {
    let start: String
    let end: String?
    let sport: String
    let title: String
    let tier: Int?
    var id: String { start + "|" + title }
    var big: Bool { tier == 1 }

    private static let df: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
    var startDate: Date { Self.df.date(from: start) ?? .distantFuture }
    var endDate: Date { Self.df.date(from: end ?? start) ?? startDate }

    func label(from now: Date) -> String {
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        if startDate <= today && endDate >= today { return startDate == endDate ? "Today" : "Now" }
        let days = cal.dateComponents([.day], from: today, to: startDate).day ?? 0
        if days == 1 { return "Tomorrow" }
        if days < 7 { return "In \(days) days" }
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        return f.string(from: startDate)
    }
}

private struct MiniFeed: Decodable { let events: [MiniEvent] }

struct Entry: TimelineEntry {
    let date: Date
    let events: [MiniEvent]
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry {
        Entry(date: Date(), events: [MiniEvent(start: "2027-04-19", end: nil, sport: "Running", title: "Boston Marathon", tier: 1)])
    }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        Task {
            let all = await load()
            let now = Date()
            let today = Calendar.current.startOfDay(for: now)
            let week = Calendar.current.date(byAdding: .day, value: 7, to: today) ?? today
            let upcoming = all
                .filter { $0.endDate >= today && ($0.big || $0.startDate < week) }
                .sorted { $0.startDate == $1.startDate ? ($0.big && !$1.big) : $0.startDate < $1.startDate }
            let next = Calendar.current.date(byAdding: .hour, value: 6, to: now) ?? now
            completion(Timeline(entries: [Entry(date: now, events: Array(upcoming.prefix(6)))], policy: .after(next)))
        }
    }

    private func load() async -> [MiniEvent] { await loadEvents() }
}

/// The events feed, fetched at most every six hours by the timeline, with the last good copy as a fallback.
private func loadEvents() async -> [MiniEvent] {
    let defaults = UserDefaults.standard
    if let url = URL(string: feedURL),
       let (data, _) = try? await URLSession.shared.data(from: url),
       let feed = try? JSONDecoder().decode(MiniFeed.self, from: data) {
        defaults.set(data, forKey: cacheKey)
        return feed.events
    }
    if let data = defaults.data(forKey: cacheKey),
       let feed = try? JSONDecoder().decode(MiniFeed.self, from: data) {
        return feed.events
    }
    return []
}

/// Paper, ink and accent that follow light and dark mode, matching the app.
private func wdyn(_ light: UInt32, _ dark: UInt32) -> Color {
    func ui(_ h: UInt32) -> UIColor {
        UIColor(red: CGFloat((h >> 16) & 0xff) / 255, green: CGFloat((h >> 8) & 0xff) / 255, blue: CGFloat(h & 0xff) / 255, alpha: 1)
    }
    return Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? ui(dark) : ui(light) })
}
private let widgetPaper = wdyn(0xf1efea, 0x161513)
private let widgetInk = wdyn(0x161616, 0xeeebe4)
private let widgetAccent = wdyn(0x8b1a1a, 0xe0746b)

struct AgateWidgetView: View {
    let entry: Entry
    private let ink = widgetInk
    private let accent = widgetAccent

    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryInline:
            Text(entry.events.first.map { "\($0.label(from: entry.date)): \($0.title)" } ?? "Nothing big soon")
        case .accessoryCircular:
            let days = entry.events.first.map { max(0, Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: entry.date), to: $0.startDate).day ?? 0) }
            VStack(spacing: 0) {
                Text(days.map(String.init) ?? "–").font(.system(size: 20, weight: .bold))
                Text("days").font(.system(size: 9))
            }
            .containerBackground(.clear, for: .widget)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                if entry.events.isEmpty { Text("Nothing big soon").font(.system(size: 12)) }
                ForEach(entry.events.prefix(3)) { e in
                    Text("\(e.label(from: entry.date)) · \(e.title)")
                        .font(.system(size: 11, weight: e.big ? .bold : .regular))
                        .lineLimit(1)
                }
            }
            .containerBackground(.clear, for: .widget)
        default:
            home
        }
    }

    private var home: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Don't Miss")
                .font(.system(size: 15, weight: .black, design: .serif))
            Rectangle().frame(height: 1)
            if entry.events.isEmpty {
                Text("Nothing big on the radar.")
                    .font(.system(size: 11, design: .serif)).italic().padding(.top, 4)
            }
            ForEach(entry.events.prefix(family == .systemSmall ? 3 : 5)) { e in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(e.label(from: entry.date))
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(e.big ? accent : .secondary)
                        .frame(width: family == .systemSmall ? 0 : 62, alignment: .leading)
                        .opacity(family == .systemSmall ? 0 : 1)
                    Text(e.title)
                        .font(.system(size: 12, weight: e.big ? .bold : .regular, design: .serif))
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(ink)
        .containerBackground(widgetPaper, for: .widget)
    }
}

struct AgateWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AgateWidget", provider: Provider()) { entry in
            AgateWidgetView(entry: entry)
        }
        .configurationDisplayName("Don't Miss")
        .description("The next big events, from your Don't Miss list.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline, .accessoryCircular])
    }
}

// MARK: - Live Activity (lock screen and Dynamic Island)

#if canImport(ActivityKit) && !targetEnvironment(macCatalyst)
/// agate://game/<id>?league=<id>&day=yyyyMMdd. The app opens the box score for that game.
private func gameURL(_ a: AgateGameAttributes) -> URL? {
    URL(string: "agate://game/\(a.key)?league=\(a.league)&day=\(a.day)")
}

struct AgateLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AgateGameAttributes.self) { context in
            VStack(alignment: .leading, spacing: 2) {
                Text(context.attributes.title.uppercased()).font(.system(size: 10, weight: .bold))
                Text(context.state.score).font(.system(size: 15, weight: .bold, design: .serif))
                Text(context.isStale ? "Not updating. Open Agate to refresh." : context.state.detail)
                    .font(.system(size: 11)).foregroundStyle(context.isStale ? widgetAccent : .secondary)
            }
            .padding(12)
            .activityBackgroundTint(widgetPaper)
            .foregroundStyle(widgetInk)
            .widgetURL(gameURL(context.attributes))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) {
                    Text(context.state.score).font(.system(size: 14, weight: .bold)).lineLimit(2).minimumScaleFactor(0.7)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.isStale ? "Not updating. Open Agate." : context.state.detail)
                        .font(.system(size: 12)).lineLimit(1).minimumScaleFactor(0.7)
                }
            } compactLeading: {
                // The score is the part that must never truncate; shrink it before cutting it.
                Text(context.state.score).font(.system(size: 11, weight: .bold)).lineLimit(1).minimumScaleFactor(0.5)
                    .frame(maxWidth: 70)
            } compactTrailing: {
                Text(context.state.detail).font(.system(size: 11)).lineLimit(1).minimumScaleFactor(0.5)
                    .frame(maxWidth: 52)
            } minimal: {
                Image(systemName: "sportscourt.fill")
            }
            .widgetURL(gameURL(context.attributes))
        }
    }
}

#endif

// MARK: - This week (medium and large)

struct WeekEntry: TimelineEntry {
    let date: Date
    let events: [MiniEvent]
}

struct WeekProvider: TimelineProvider {
    func placeholder(in context: Context) -> WeekEntry {
        WeekEntry(date: Date(), events: [MiniEvent(start: "2027-04-19", end: nil, sport: "Running", title: "Boston Marathon", tier: 1)])
    }

    func getSnapshot(in context: Context, completion: @escaping (WeekEntry) -> Void) {
        completion(placeholder(in: context))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WeekEntry>) -> Void) {
        Task {
            let all = await loadEvents()
            let now = Date()
            let today = Calendar.current.startOfDay(for: now)
            let end = Calendar.current.date(byAdding: .day, value: 7, to: today) ?? today
            // Everything starting in the next seven days, plus big events already under way.
            let week = all.filter { ($0.startDate >= today && $0.startDate < end) || ($0.big && $0.startDate < today && $0.endDate >= today) }
            let next = Calendar.current.date(byAdding: .hour, value: 6, to: now) ?? now
            completion(Timeline(entries: [WeekEntry(date: now, events: week)], policy: .after(next)))
        }
    }
}

struct WeekWidgetView: View {
    let entry: WeekEntry
    @Environment(\.widgetFamily) private var family

    private struct Line: Identifiable {
        let id: String
        let day: String
        let event: MiniEvent
    }

    private var lines: [Line] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: entry.date)
        let f = DateFormatter()
        f.dateFormat = "EEE d"
        var out: [Line] = []
        let now = entry.events.filter { $0.startDate < today }.prefix(2)
        for e in now { out.append(Line(id: "now-" + e.id, day: "ON NOW", event: e)) }
        for offset in 0..<7 {
            guard let d = cal.date(byAdding: .day, value: offset, to: today) else { continue }
            let day = entry.events.filter { $0.startDate == d }.sorted { $0.big && !$1.big }
            for e in day { out.append(Line(id: e.id, day: offset == 0 ? "TODAY" : f.string(from: d).uppercased(), event: e)) }
        }
        return out
    }

    var body: some View {
        let limit = family == .systemLarge ? 13 : 5
        let all = lines
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text("This week").font(.system(size: 15, weight: .black, design: .serif))
                Spacer()
                Text("Don't Miss").font(.system(size: 9, weight: .bold)).foregroundStyle(widgetAccent)
            }
            Rectangle().frame(height: 1)
            if all.isEmpty {
                Text("A quiet week.").font(.system(size: 11, design: .serif)).italic().padding(.top, 4)
            }
            ForEach(Array(all.prefix(limit).enumerated()), id: \.element.id) { i, l in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(i > 0 && all[i - 1].day == l.day ? "" : l.day)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(l.day == "TODAY" || l.day == "ON NOW" ? widgetAccent : .secondary)
                        .frame(width: 44, alignment: .leading)
                    Text(l.event.title)
                        .font(.system(size: 12, weight: l.event.big ? .bold : .regular, design: .serif))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    if family == .systemLarge {
                        Text(l.event.sport).font(.system(size: 9)).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
            }
            if all.count > limit {
                Text("+\(all.count - limit) more in the app").font(.system(size: 9)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(widgetInk)
        .containerBackground(widgetPaper, for: .widget)
        .widgetURL(URL(string: "agate://tab/0"))
    }
}

struct AgateWeekWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "AgateWeekWidget", provider: WeekProvider()) { entry in
            WeekWidgetView(entry: entry)
        }
        .configurationDisplayName("This week")
        .description("Everything on the calendar for the next seven days, grouped by day.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

#if canImport(ActivityKit) && !targetEnvironment(macCatalyst)
// MARK: - Countdown Live Activity

struct AgateCountdownActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AgateCountdownAttributes.self) { context in
            VStack(alignment: .leading, spacing: 2) {
                Text("STARTS IN").font(.system(size: 10, weight: .bold)).foregroundStyle(widgetAccent)
                Text(timerInterval: Date()...max(context.attributes.start, Date().addingTimeInterval(1)), countsDown: true)
                    .font(.system(size: 28, weight: .black, design: .serif))
                    .monospacedDigit()
                Text(context.attributes.title).font(.system(size: 14, weight: .bold, design: .serif)).lineLimit(1)
                if !context.attributes.detail.isEmpty {
                    Text(context.attributes.detail).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .activityBackgroundTint(widgetPaper)
            .foregroundStyle(widgetInk)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) {
                    Text(context.attributes.title).font(.system(size: 14, weight: .bold)).lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(timerInterval: Date()...max(context.attributes.start, Date().addingTimeInterval(1)), countsDown: true)
                        .font(.system(size: 22, weight: .bold)).monospacedDigit()
                }
            } compactLeading: {
                Image(systemName: "bell.fill")
            } compactTrailing: {
                Text(timerInterval: Date()...max(context.attributes.start, Date().addingTimeInterval(1)), countsDown: true)
                    .monospacedDigit().frame(width: 48)
            } minimal: {
                Image(systemName: "bell.fill")
            }
        }
    }
}

#endif

@main
struct AgateWidgetBundle: WidgetBundle {
    var body: some Widget {
        AgateWidget()
        AgateWeekWidget()
        #if canImport(ActivityKit) && !targetEnvironment(macCatalyst)
        AgateLiveActivity()
        AgateCountdownActivity()
        #endif
    }
}
