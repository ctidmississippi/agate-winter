import SwiftUI

// MARK: - Masthead

struct Masthead: View {
    @Environment(\.textScale) private var s
    var title = "SCOREBOARD"
    var motto = "Every final, every standing, every line."

    var body: some View {
        VStack(spacing: 4) {
            Rule(height: 3, color: Theme.crimson).padding(.bottom, 6)
            Text(title)
                .font(.nameplate(46 * s))
                .tracking(0.5)
                .foregroundStyle(Theme.accent)
                .shadow(color: Theme.gold, radius: 0, x: 1.5, y: 1.5)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(motto)
                .font(.sans(11.5 * s))
                .tracking(1.2)
                .textCase(.uppercase)
                .foregroundStyle(Theme.gold)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }
}

// MARK: - Section header (College Football, NFL, ...)

struct SportHeader: View {
    @Environment(\.textScale) private var s
    let title: String
    var sport = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Rule(height: 3, color: sport.isEmpty ? Theme.ink : SportAccent.color(sport))
            Text(title.uppercased())
                .font(.head(22 * s, black: true))
                .tracking(0.6)
                .foregroundStyle(Theme.ink)
                .padding(.top, 2)
        }
        .padding(.top, 14)
        .padding(.bottom, 4)
    }
}

// MARK: - Agate line block

struct BlockView: View {
    @Environment(\.textScale) private var s
    let block: Block
    let favorites: [String]
    @State private var selected: GameRef?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(block.title)
                .font(.head(15 * s))
                .foregroundStyle(block.sport.isEmpty ? Theme.ink : SportAccent.color(block.sport))
                .padding(.bottom, 3)
            Rule(height: 1, color: block.sport.isEmpty ? Theme.ink : SportAccent.color(block.sport))
            ForEach(block.rows) { row in
                if let game = row.game {
                    Button { selected = game } label: {
                        RowView(row: row, favorite: isFavorite(row.search, favorites: favorites))
                    }
                    .buttonStyle(.plain)
                } else {
                    RowView(row: row, favorite: isFavorite(row.search, favorites: favorites))
                }
            }
        }
        .modifier(BlockChrome(card: !block.rows.contains { $0.sides.count == 2 }))
        .sheet(item: $selected) { GameDetailView(ref: $0) }
    }
}

/// Blocks of head-to-head games get a card per game; every other block (golf, racing, tennis,
/// winter and summer lists) sits in one card.
struct BlockChrome: ViewModifier {
    let card: Bool
    func body(content: Content) -> some View {
        if card { content.cardStyle() } else { content.padding(.vertical, 8) }
    }
}

struct RowView: View {
    @Environment(\.textScale) private var s
    @AppStorage("showTeamColors") private var showColors = true
    @AppStorage("showLogos") private var showLogos = true
    let row: Row
    let favorite: Bool

    var body: some View {
        switch row.kind {
        case .sub:
            HStack(alignment: .firstTextBaseline) {
                Text(row.left.uppercased())
                    .font(.sans(10 * s, bold: true))
                    .tracking(1.4)
                    .foregroundStyle(Theme.ink2)
                Spacer(minLength: 8)
                if !row.right.isEmpty {
                    Text(row.right)
                        .font(.sans(10 * s))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }
            }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 10)
                .padding(.bottom, 2)
                .overlay(alignment: .bottom) { Rule(height: 0.5, color: Theme.ink2) }
        case .note:
            Text(row.left)
                .font(.sans(11 * s))
                .foregroundStyle(Theme.muted)
                .padding(.vertical, 3)
        case .line, .live:
            if row.sides.count == 2 { stacked } else { plain }
        }
    }

    private var plain: some View {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if showColors || showLogos, !row.art.isEmpty { teamArt }
                Text(row.left)
                    .font(.line(14 * s, bold: favorite))
                    .foregroundStyle(favorite ? Theme.accent : Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if !row.right.isEmpty || row.tv != nil {
                    VStack(alignment: .trailing, spacing: 3) {
                        if !row.right.isEmpty {
                            Text(row.right)
                                .font(.line(12 * s, bold: row.kind == .live))
                                .foregroundStyle(row.kind == .live ? Theme.accent : Theme.muted)
                                .multilineTextAlignment(.trailing)
                        }
                        if let tv = row.tv { TVChip(name: tv) }
                    }
                }
            }
            .padding(.vertical, 3.5)
            .overlay(alignment: .bottom) { Rule(height: 0.5, color: Theme.rule) }
    }
}

extension RowView {
    /// A rounded game card: status on top, then a big logo, name and score for each team.
    var stacked: some View {
        let live = row.kind == .live
        let pending = !live && row.sides.allSatisfy { $0.score.isEmpty }
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                if let rank = row.rank {
                    Text("\(rank)")
                        .font(.head(13 * s, black: true))
                        .foregroundStyle(Color.white)
                        .frame(minWidth: 22, minHeight: 22)
                        .background(Circle().fill(rank <= 3 ? Theme.coral : Theme.ink2))
                }
                if live {
                    Image(systemName: "circle.fill")
                        .font(.system(size: 7))
                        .foregroundStyle(Theme.coral)
                        .symbolEffect(.pulse)
                }
                Text(row.right.uppercased())
                    .font(.head(13 * s))
                    .tracking(0.6)
                    .foregroundStyle(live ? Theme.accent : Theme.muted)
                if row.close {
                    Text("CLOSE")
                        .font(.head(11 * s, black: true))
                        .foregroundStyle(Color(hex: 0x16160f))
                        .padding(.horizontal, 6).padding(.vertical, 1)
                        .background(Capsule().fill(Theme.amber))
                }
                Spacer(minLength: 0)
                if let tv = row.tv { TVChip(name: tv) }
                if favorite {
                    Image(systemName: "star.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.gold)
                        .accessibilityLabel("Favorite team")
                }
            }
            ForEach(Array(row.sides.enumerated()), id: \.offset) { i, side in
                let lead = live || side.won || pending
                HStack(spacing: 10) {
                    if showColors || showLogos { cardArt(i) }
                    Text(side.name)
                        .font(.head(21 * s, black: lead))
                        .foregroundStyle(lead ? Theme.ink : Theme.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if side.won && !live {
                        Image(systemName: "arrowtriangle.left.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.coral)
                    }
                    Text(side.score.isEmpty ? "–" : side.score)
                        .font(.head(32 * s, black: true))
                        .monospacedDigit()
                        .foregroundStyle(lead && !side.score.isEmpty ? Theme.ink : Theme.muted)
                        .frame(minWidth: 44 * s, alignment: .trailing)
                }
            }
            if row.rank != nil, !row.why.isEmpty {
                Text(row.why)
                    .font(.line(13 * s, bold: true))
                    .foregroundStyle(Theme.accent)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Theme.cardLine, lineWidth: 1))
        .padding(.vertical, 5)
    }

    @ViewBuilder func cardArt(_ i: Int) -> some View {
        if i < row.art.count {
            let a = row.art[i]
            if showLogos, let u = a.logo.flatMap({ URL(string: $0) }) {
                AsyncImage(url: u) { $0.resizable().scaledToFit() } placeholder: { Color.clear }
                    .frame(width: 34 * s, height: 34 * s)
            } else {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color(espnHex: a.color) ?? Theme.rule)
                    .frame(width: 6, height: 28 * s)
                    .frame(width: 34 * s)
            }
        } else {
            Color.clear.frame(width: 34 * s, height: 34 * s)
        }
    }

    @ViewBuilder func sideArt(_ a: TeamArt) -> some View {
        HStack(spacing: 3) {
            if showColors {
                Rectangle()
                    .fill(Color(espnHex: a.color) ?? Theme.rule)
                    .frame(width: 3, height: 13 * s)
            }
            if showLogos, let u = a.logo.flatMap({ URL(string: $0) }) {
                AsyncImage(url: u) { $0.resizable().scaledToFit() } placeholder: { Color.clear }
                    .frame(width: 15 * s, height: 15 * s)
            }
        }
    }

    /// Color strips and small logos for the two teams, in the order they appear in the row.
    @ViewBuilder var teamArt: some View {
        HStack(spacing: 3) {
            if showColors {
                ForEach(Array(row.art.enumerated()), id: \.offset) { _, a in
                    Rectangle()
                        .fill(Color(espnHex: a.color) ?? Theme.rule)
                        .frame(width: 4, height: 14 * s)
                        .overlay(Rectangle().stroke(Theme.rule, lineWidth: 0.5))
                }
            }
            if showLogos {
                ForEach(Array(row.art.enumerated()), id: \.offset) { _, a in
                    if let u = a.logo.flatMap({ URL(string: $0) }) {
                        AsyncImage(url: u) { img in
                            img.resizable().scaledToFit()
                        } placeholder: {
                            Color.clear
                        }
                        .frame(width: 16 * s, height: 16 * s)
                    }
                }
            }
        }
        .alignmentGuide(.firstTextBaseline) { d in d[.bottom] - 3 }
    }
}

// MARK: - Table (rankings & standings)

struct TableData: Identifiable {
    let id = UUID()
    var caption: String
    var headers: [String]      // headers[0] is the rank column, headers[1] the team
    var rows: [[String]]
    /// Column indexes (2 and up) drawn as heat chips, higher = greener.
    var heat: [Int] = []
}

struct AgateTable: View {
    @Environment(\.textScale) private var s
    let table: TableData
    let favorites: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(table.caption.uppercased())
                .font(.head(16 * s, black: true))
                .tracking(0.5)
                .foregroundStyle(Theme.ink)
            Rule(height: 2, color: Theme.coral)
            Grid(alignment: .trailing, horizontalSpacing: 10, verticalSpacing: 3) {
                GridRow {
                    ForEach(Array(table.headers.enumerated()), id: \.offset) { i, h in
                        Text(h)
                            .font(.sans(9.5 * s, bold: true))
                            .tracking(0.5)
                            .foregroundStyle(Theme.muted)
                            .frame(maxWidth: i == 1 ? CGFloat.infinity : nil, alignment: i == 1 ? .leading : .trailing)
                    }
                }
                Rule(height: 0.5, color: Theme.ink2)
                ForEach(Array(table.rows.enumerated()), id: \.offset) { _, cells in
                    let fav = cells.count > 1 && isFavorite(cells[1], favorites: favorites)
                    GridRow {
                        ForEach(Array(cells.enumerated()), id: \.offset) { i, cell in
                            if let level = heatLevel(column: i, cell: cell) {
                                HeatChip(text: cell, level: level)
                            } else {
                            Text(cell)
                                .font(.line(13 * s, bold: fav))
                                .monospacedDigit()
                                .foregroundStyle(fav ? Theme.accent : (i == 0 ? Theme.muted : Theme.ink))
                                .lineLimit(1)
                                .frame(maxWidth: i == 1 ? CGFloat.infinity : nil, alignment: i == 1 ? .leading : .trailing)
                            }
                        }
                    }
                }
            }
        }
        .cardStyle()
    }

    private func number(_ cell: String) -> Double? {
        Double(cell.filter { "0123456789.-".contains($0) })
    }

    /// 0...1 position of this cell within its column, or nil when the column isn't a heat column.
    private func heatLevel(column: Int, cell: String) -> Double? {
        guard table.heat.contains(column), let v = number(cell) else { return nil }
        let values: [Double] = table.rows.compactMap { (r: [String]) -> Double? in
            column < r.count ? number(r[column]) : nil
        }
        guard let lo = values.min(), let hi = values.max(), hi > lo else { return nil }
        return (v - lo) / (hi - lo)
    }
}

/// The channel a game is on.
struct TVChip: View {
    @Environment(\.textScale) private var s
    let name: String
    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "tv")
                .font(.system(size: 9 * s, weight: .bold))
            Text(name)
                .font(.head(11 * s))
                .lineLimit(1)
        }
        .foregroundStyle(Theme.ink2)
        .padding(.horizontal, 6).padding(.vertical, 2)
        .background(Capsule().fill(Theme.shade))
        .overlay(Capsule().stroke(Theme.cardLine, lineWidth: 0.5))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("On \(name)")
    }
}

/// Placeholder card shown while the first scores load.
struct SkeletonCard: View {
    @State private var dim = false
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            bar(width: 90, height: 12)
            ForEach(0..<2, id: \.self) { _ in
                HStack(spacing: 10) {
                    Circle().fill(Theme.cardLine).frame(width: 34, height: 34)
                    bar(width: 150, height: 18)
                    Spacer()
                    bar(width: 36, height: 28)
                }
            }
        }
        .cardStyle()
        .opacity(dim ? 0.5 : 1)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { dim = true }
        }
        .accessibilityHidden(true)
    }

    private func bar(width: CGFloat, height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 5).fill(Theme.cardLine).frame(width: width, height: height)
    }
}

/// A friendly empty state: icon, title, one line of help.
struct EmptyState: View {
    @Environment(\.textScale) private var s
    let icon: String
    let title: String
    let message: String
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 34))
                .foregroundStyle(Theme.coral)
            Text(title.uppercased())
                .font(.head(20 * s, black: true))
                .foregroundStyle(Theme.ink)
            Text(message)
                .font(.line(14 * s))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}

// MARK: - Shared page chrome

struct PageScroll<Content: View>: View {
    private let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) { content }
                .padding(.horizontal, 16)
                .padding(.bottom, 40)
        }
        .background(Theme.paper.ignoresSafeArea())
    }
}

struct StatusLine: View {
    @Environment(\.textScale) private var s
    let text: String
    var body: some View {
        Text(text)
            .font(.sans(11 * s))
            .foregroundStyle(Theme.muted)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, 12)
    }
}
