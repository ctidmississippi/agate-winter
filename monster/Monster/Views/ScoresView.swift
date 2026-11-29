import SwiftUI

struct ScoresView: View {
    @Environment(\.park) private var park
    @StateObject private var store = ScoresStore()
    @State private var date = Date()
    @State private var filter = "All"
    @State private var showSettings = false
    @State private var openGame: GameRef?
    @AppStorage("dataSaver") private var dataSaver = false
    @AppStorage("disabledLeagues") private var disabledRaw = ""

    private var enabledLeagues: [League] {
        let off = DisabledLeagues.set(from: disabledRaw)
        return Catalog.all.filter { !off.contains($0.id) }
    }
    private var loadKey: String { "\(ESPNClient.ymd(date))|\(disabledRaw)" }
    private var isToday: Bool { Calendar.current.isDateInToday(date) }
    private var chipNames: [String] { ["All"] + store.groups.map { $0.title } }
    private var activeFilter: String { chipNames.contains(filter) ? filter : "All" }
    private var visibleGroups: [GroupSection] {
        activeFilter == "All" ? store.groups : store.groups.filter { $0.title == activeFilter }
    }
    private var liveCount: Int {
        store.groups.flatMap { $0.blocks }.flatMap { $0.rows }.filter { $0.kind == .live }.count
    }

    var body: some View {
        PageScaffold(minColumn: 380) {
            dateline
            dateBar
            chips
            content
        }
        .refreshable { await store.load(date: date, leagues: enabledLeagues) }
        // Swipe left for the next day, right for the previous day (ignores mostly-vertical drags).
        .simultaneousGesture(
            DragGesture(minimumDistance: 50).onEnded { v in
                guard abs(v.translation.width) > abs(v.translation.height) * 2 else { return }
                shift(v.translation.width < 0 ? 1 : -1)
            }
        )
        .task(id: loadKey) {
            if isToday { store.loadSaved() }
            await store.load(date: date, leagues: enabledLeagues)
            // Keep refreshing while today's page is open and a game is live; only leagues with a live game reload.
            while !Task.isCancelled && isToday && store.hasLive {
                try? await Task.sleep(nanoseconds: (dataSaver ? 120 : 45) * 1_000_000_000)
                if Task.isCancelled { break }
                let live = store.liveLeagueIDs
                await store.load(date: date, leagues: enabledLeagues, only: live.isEmpty ? nil : live)
            }
        }
        .sheet(isPresented: $showSettings) { SettingsView().macSheetSize() }
        .sheet(item: $openGame) { BoxScoreView(ref: $0).macSheetSize() }
        .toolbarBackground(park.wallDeep, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .toolbarColorScheme(.dark, for: .tabBar)
    }

    private var dateline: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(Fmt.weekdayName(date)) \(Fmt.shortDay(date))".uppercased())
                .font(.plate(30, 700))
                .tracking(1)
                .foregroundColor(park.paint)
            Text(tally)
                .font(.plate(13, 500))
                .tracking(2)
                .foregroundColor(park.paint.opacity(0.85))
        }
        .padding(.top, 16)
    }

    private var tally: String {
        var parts: [String] = []
        if liveCount > 0 { parts.append("\(liveCount) live") }
        if let updated = store.updated { parts.append("updated \(Fmt.ago(updated))") }
        return parts.isEmpty ? "Scores" : parts.joined(separator: " · ")
    }

    private var dateBar: some View {
        HStack(spacing: 16) {
            Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                .keyboardShortcut(.leftArrow, modifiers: .command)
                .accessibilityLabel("Previous day")
            Button { shift(1) } label: { Image(systemName: "chevron.right") }
                .keyboardShortcut(.rightArrow, modifiers: .command)
                .accessibilityLabel("Next day")
            if !isToday {
                Button { date = Date() } label: {
                    Text("TODAY").font(.plate(13, 600)).tracking(1.5)
                }
            }
            Spacer()
            if store.isLoading { ProgressView().controlSize(.small).tint(park.paint) }
            DatePicker("", selection: $date, displayedComponents: .date)
                .labelsHidden()
                .environment(\.colorScheme, .dark)
            Button { showSettings = true } label: { Image(systemName: "gearshape") }
                .accessibilityLabel("Settings")
        }
        .font(.system(size: ui(17), weight: .semibold))
        .buttonStyle(.plain)
        .foregroundColor(park.paint)
        .padding(.vertical, 12)
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(chipNames, id: \.self) { name in
                    let on = name == activeFilter
                    Button { filter = name } label: {
                        Text(name.uppercased())
                            .font(.plate(13, 600))
                            .tracking(1.5)
                            .foregroundColor(on ? park.wallDeep : park.paint)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(on ? park.paint : Color.black.opacity(0.18))
                            .overlay(RoundedRectangle(cornerRadius: 3).stroke(park.paint, lineWidth: 2))
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 2)
        }
    }

    @ViewBuilder private var content: some View {
        ForEach(visibleGroups) { group in
            SectionLabel(text: group.title)
            Masonry(items: group.blocks, weight: { $0.rows.count + 2 }) { block in
                BlockBoard(block: block, onOpen: { openGame = $0 })
            }
        }
        if store.groups.isEmpty && !store.isLoading {
            StatusText(text: "No games found for this date.")
        }
        if store.offline || store.showingSaved {
            StatusText(text: store.offline
                       ? "Can't reach the score feeds. Showing the last saved scores, updated \(Fmt.ago(store.updated))."
                       : "Showing saved scores, updated \(Fmt.ago(store.updated)), while the feeds respond.")
        }
        if !store.failures.isEmpty && !store.offline {
            StatusText(text: "No response from: " + store.failures.joined(separator: ", ") + ".")
        }
        if store.offline || !store.failures.isEmpty {
            Button {
                Task { await store.load(date: date, leagues: enabledLeagues) }
            } label: {
                Text("TRY AGAIN").font(.plate(14, 600)).tracking(2).foregroundColor(park.paint)
                    .frame(maxWidth: .infinity).padding(.vertical, 10)
            }
        }
        if store.updated != nil {
            StatusText(text: "Via ESPN, NHL, MLB")
        }
    }

    private func shift(_ days: Int) {
        date = Calendar.current.date(byAdding: .day, value: days, to: date) ?? date
    }
}

// MARK: - Blocks and rows

/// One league (or one tournament): a painted title, a rule, then a row per game.
struct BlockBoard: View {
    @Environment(\.park) private var park
    let block: Block
    var onOpen: (GameRef) -> Void = { _ in }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(block.title.uppercased())
                .font(.plate(20, 700))
                .tracking(1.5)
                .foregroundColor(park.paint)
                .padding(.top, 18)
            Rectangle().fill(park.paint).frame(height: 3).padding(.top, 4)
            ForEach(block.rows) { row in
                RowBoard(row: row, onOpen: onOpen)
            }
        }
    }
}

struct RowBoard: View {
    @Environment(\.park) private var park
    let row: Row
    var onOpen: (GameRef) -> Void

    var body: some View {
        switch row.kind {
        case .sub:
            Text(row.left.uppercased())
                .font(.plate(12, 500))
                .tracking(3)
                .foregroundColor(park.paint.opacity(0.85))
                .padding(.top, 12)
                .padding(.bottom, 2)
        case .note:
            Text(row.left)
                .font(.line(15))
                .foregroundColor(park.paint.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 6)
        default:
            if let game = row.game {
                Button { onOpen(game) } label: { line }
                    .buttonStyle(.plain)
            } else {
                line
            }
        }
    }

    private var line: some View {
        HStack(alignment: .center, spacing: 8) {
            if row.sides.count == 2 {
                teams
            } else {
                Text(row.left)
                    .font(.plate(17, 600))
                    .tracking(0.5)
                    .foregroundColor(park.paint)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !row.right.isEmpty {
                StatusPlate(text: row.right, live: row.kind == .live, close: row.close)
            }
        }
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) {
            Rectangle().fill(park.paint.opacity(0.2)).frame(height: 1)
        }
        .contentShape(Rectangle())
    }

    private var teams: some View {
        let finished = row.sides.contains { $0.won }
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(0..<2, id: \.self) { i in
                    Text(row.sides[i].name)
                        .font(.plate(18, 600))
                        .tracking(0.6)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .foregroundColor(park.paint.opacity(finished && !row.sides[i].won ? 0.55 : 1))
                        .frame(height: ui(30), alignment: .leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(spacing: 6) {
                ForEach(0..<2, id: \.self) { i in
                    Plate(text: row.sides[i].score, paint: row.sides[i].won)
                }
            }
        }
    }
}
