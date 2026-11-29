import SwiftUI

struct BoxScoreView: View {
    @Environment(\.park) private var park
    @Environment(\.dismiss) private var dismiss
    let ref: GameRef

    @State private var content: GameDetailContent?
    @State private var loading = true
    @State private var failed = false
    @State private var savedAt: Date?
    @State private var showFull = false
    @State private var showPlays = false
    @State private var allPlays = false

    var body: some View {
        PageScaffold(showHeader: false) {
            topBar
            if let c = content {
                Text(c.title)
                    .font(.plate(22, 700))
                    .tracking(0.5)
                    .foregroundColor(park.paint)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 14)
                Text(c.status.uppercased())
                    .font(.plate(12, 500))
                    .tracking(2)
                    .foregroundColor(park.paint.opacity(0.85))
                    .padding(.top, 4)
                if let r = ref.recap {
                    Text(r)
                        .font(.line(17))
                        .foregroundColor(park.paint.opacity(0.92))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 10)
                }
                if let t = c.lineScore { LineScoreBoard(table: t) }
                ForEach(c.sections) { BlockBoard(block: $0) }
                if let t = c.teamStats { BoardTable(table: t) }

                if !c.players.isEmpty {
                    toggle(showFull ? "Hide full box score" : "Full box score", open: $showFull)
                    if showFull {
                        ForEach(c.players) { BoardTable(table: Self.table(for: $0)) }
                    }
                }
                if !c.playByPlay.isEmpty {
                    toggle(showPlays ? "Hide play by play" : "Play by play (\(c.playByPlay.count))", open: $showPlays)
                    if showPlays {
                        let shown = allPlays ? c.playByPlay : Array(c.playByPlay.prefix(60))
                        BlockBoard(block: Block(id: "pbp", title: "Play by play · newest first", rows: shown, sport: ref.league.sport))
                        if !allPlays && c.playByPlay.count > 60 {
                            Button { allPlays = true } label: {
                                Text("SHOW ALL \(c.playByPlay.count) PLAYS")
                                    .font(.plate(13, 600)).tracking(1.5)
                                    .foregroundColor(park.paint)
                                    .frame(maxWidth: .infinity).padding(.vertical, 10)
                            }
                        }
                    }
                }
                if let saved = savedAt {
                    StatusText(text: "Showing the saved copy from \(Fmt.ago(saved)). Close and reopen to refresh.")
                }
                StatusText(text: "Via ESPN")
            } else if loading {
                ProgressView().tint(park.paint).frame(maxWidth: .infinity).padding(.top, 40)
            } else {
                StatusText(text: failed ? "Couldn't load this game. Close and try again." : "No detail available for this game.")
            }
        }
        .task { await load() }
    }

    private var topBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("BOX SCORE").font(.plate(22, 700)).tracking(2).foregroundColor(park.paint)
                Text(ref.league.title.uppercased()).font(.plate(11, 500)).tracking(3).foregroundColor(park.paint.opacity(0.8))
            }
            Spacer()
            Button { dismiss() } label: {
                Text("DONE").font(.plate(14, 600)).tracking(2)
                    .foregroundColor(park.wallDeep)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 3).fill(park.paint))
            }
        }
        .padding(.top, 20)
    }

    private func toggle(_ label: String, open: Binding<Bool>) -> some View {
        Button { open.wrappedValue.toggle() } label: {
            Text(label.uppercased())
                .font(.plate(13, 600)).tracking(1.5)
                .foregroundColor(park.paint)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .overlay(RoundedRectangle(cornerRadius: 3).stroke(park.paint.opacity(0.6), style: StrokeStyle(lineWidth: 2, dash: [5, 4])))
        }
        .padding(.top, 14)
    }

    private static func table(for p: PlayerTable) -> TableData {
        var rows = p.rows.map { [""] + $0 }
        if let totals = p.totals, !totals.isEmpty { rows.append(["", "Totals"] + totals) }
        return TableData(caption: p.caption, headers: ["", "PLAYER"] + p.headers, rows: rows)
    }

    @MainActor private func load() async {
        loading = true
        defer { loading = false }
        // Show the saved copy at once while the network answers.
        if let id = ref.eventID, content == nil, let c = ESPNClient.cachedSummary(eventID: id),
           let built = GameDetailBuilder.build(c.summary, league: ref.league) {
            content = built
            savedAt = c.saved
        }
        do {
            var id = ref.eventID
            if id == nil { id = try await resolveEventID() }
            guard let id else { return }
            let sum = try await ESPNClient.summary(sport: ref.league.sport, slug: ref.league.slug, eventID: id)
            if let built = GameDetailBuilder.build(sum, league: ref.league) {
                content = built
                savedAt = nil
            }
        } catch {
            // A saved copy on screen stays; only a blank screen counts as failure.
            if content == nil { failed = true }
        }
    }

    /// NHL/MLB rows come from their own feeds, so match the ESPN event by team names.
    private func resolveEventID() async throws -> String? {
        let events = try await ESPNClient.scoreboard(ref.league, date: ref.date)
        let wanted = ref.names.map { $0.lowercased() }
        return events.first { e in
            let comps = e.competitions?.first?.competitors ?? []
            let blob = comps.map { ($0.team?.displayName ?? "") + " " + ($0.team?.name ?? "") }.joined(separator: " ").lowercased()
            return !wanted.isEmpty && wanted.allSatisfy { blob.contains($0) }
        }?.id
    }
}

/// The line score, hung plate by plate: one plate per period, with the total on a white plate.
struct LineScoreBoard: View {
    @Environment(\.park) private var park
    let table: TableData   // headers ["", "TEAM", "1", "2", ..., "T"]; rows ["", abbr, cells..., total]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 3) {
                    Color.clear.frame(width: ui(54), height: 1)
                    ForEach(Array(table.headers.dropFirst(2).enumerated()), id: \.offset) { _, h in
                        Text(h)
                            .font(.plate(11, 500))
                            .foregroundColor(park.paint.opacity(0.85))
                            .frame(width: ui(30))
                    }
                }
                ForEach(Array(table.rows.enumerated()), id: \.offset) { _, cells in
                    HStack(spacing: 3) {
                        Text(cells.count > 1 ? cells[1] : "")
                            .font(.plate(18, 700))
                            .tracking(0.5)
                            .foregroundColor(park.paint)
                            .frame(width: ui(54), alignment: .leading)
                        ForEach(Array(cells.dropFirst(2).enumerated()), id: \.offset) { i, c in
                            Plate(text: c, paint: i == cells.count - 3, width: ui(30), height: ui(34), size: 18)
                        }
                    }
                }
            }
            .padding(.vertical, 10)
        }
        .padding(.top, 6)
    }
}
