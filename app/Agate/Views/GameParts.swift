import SwiftUI

// Small pieces shared by the game card, the compact row and the expanded view.

enum GameStatus {
    /// "Starts in 25 min" close to the start; otherwise the feed's status. Keeps a "NBA · " prefix.
    static func text(_ row: Row, now: Date) -> String {
        let pending = row.kind != .live && row.sides.allSatisfy { $0.score.isEmpty }
        guard pending, let start = row.start else { return row.right }
        let mins = Int((start.timeIntervalSince(now) / 60).rounded(.up))
        let soon: String
        if mins > 0 && mins <= 90 { soon = "Starts in \(mins) min" }
        else if mins <= 0 && mins > -20 { soon = "Starting now" }
        else { return row.right }
        let parts = row.right.components(separatedBy: " · ")
        return parts.count > 1 ? "\(parts[0]) · \(soon)" : soon
    }

    /// Halftime, end of a period, intermission, a delay: a pause worth flagging.
    static func isBreak(_ status: String) -> Bool {
        let t = (status.components(separatedBy: " · ").last ?? status).lowercased()
        return t == "halftime" || t.hasPrefix("end of") || t.hasPrefix("end ") || t.hasPrefix("int")
            || t.hasPrefix("middle") || t.contains("delay")
    }
}

/// The status line of a game. A pause is drawn as an amber chip; a game about to start counts down.
struct StatusLabel: View {
    @Environment(\.textScale) private var s
    let row: Row
    var size: CGFloat = 13

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { ctx in
            let t = GameStatus.text(row, now: ctx.date)
            let live = row.kind == .live
            if live && GameStatus.isBreak(t) {
                Text(t.uppercased())
                    .font(.head(size * s, black: true))
                    .foregroundStyle(Color(hex: 0x16160f))
                    .padding(.horizontal, 6).padding(.vertical, 1)
                    .background(Capsule().fill(Theme.amber))
            } else {
                Text(t.uppercased())
                    .font(.head(size * s, black: t != row.right))
                    .tracking(0.6)
                    .foregroundStyle(live ? Theme.accent : (t != row.right ? Theme.ink : Theme.muted))
                    .lineLimit(1)
            }
        }
    }
}

/// A score that briefly lights up when it changes.
struct ScoreText: View {
    @Environment(\.textScale) private var s
    let score: String
    var size: CGFloat = 32
    var strong = true
    @State private var flash = false

    var body: some View {
        Text(score.isEmpty ? "–" : score)
            .font(.head(size * s, black: true))
            .monospacedDigit()
            .contentTransition(.numericText())
            .foregroundStyle(strong && !score.isEmpty ? Theme.ink : Theme.muted)
            .padding(.horizontal, 4)
            .background(RoundedRectangle(cornerRadius: 6).fill(Theme.amber.opacity(flash ? 0.45 : 0)))
            .animation(.snappy, value: score)
            .onChange(of: score) { old, new in
                guard !old.isEmpty, old != new else { return }
                withAnimation(.easeOut(duration: 0.2)) { flash = true }
                Task {
                    try? await Task.sleep(nanoseconds: 1_600_000_000)
                    withAnimation(.easeOut(duration: 0.6)) { flash = false }
                }
            }
    }
}

/// Runners on first, second and third.
struct BasesDiamond: View {
    let bases: [Bool]
    var size: CGFloat = 22

    var body: some View {
        let d = size * 0.42
        ZStack {
            base(bases.count > 1 && bases[1]).offset(y: -d * 0.55)            // second
            base(bases.count > 2 && bases[2]).offset(x: -d * 0.62, y: d * 0.1) // third
            base(!bases.isEmpty && bases[0]).offset(x: d * 0.62, y: d * 0.1)  // first
        }
        .frame(width: size, height: size * 0.8)
        .accessibilityElement()
        .accessibilityLabel(label)
    }

    private func base(_ on: Bool) -> some View {
        Rectangle()
            .fill(on ? Theme.amber : Color.clear)
            .overlay(Rectangle().stroke(on ? Theme.amber : Theme.muted, lineWidth: 1.2))
            .frame(width: size * 0.3, height: size * 0.3)
            .rotationEffect(.degrees(45))
    }

    private var label: String {
        let names = ["first", "second", "third"]
        let on = zip(names, bases).filter { $0.1 }.map { $0.0 }
        return on.isEmpty ? "Bases empty" : "Runners on " + on.joined(separator: " and ")
    }
}

/// Two or three small dots for outs.
struct OutsDots: View {
    let outs: Int
    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<3, id: \.self) { i in
                Circle()
                    .fill(i < outs ? Theme.coral : Color.clear)
                    .overlay(Circle().stroke(i < outs ? Theme.coral : Theme.muted, lineWidth: 1))
                    .frame(width: 6, height: 6)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(outs) out")
    }
}

/// Down and distance, bases and outs, the count. Empty when the feed has nothing.
struct SituationLine: View {
    @Environment(\.textScale) private var s
    let live: LiveInfo
    var compact = false

    var body: some View {
        HStack(spacing: 6) {
            if let bases = live.bases { BasesDiamond(bases: bases, size: compact ? 18 : 22) }
            if let outs = live.outs { OutsDots(outs: outs) }
            if let count = live.count {
                Text(count).font(.line(12 * s, bold: true)).foregroundStyle(Theme.ink2).monospacedDigit()
            }
            if let down = live.down {
                Text(down)
                    .font(.line((compact ? 11 : 13) * s, bold: true))
                    .foregroundStyle(live.redZone ? Theme.coral : Theme.ink2)
                    .lineLimit(1)
                if live.redZone && !compact {
                    Text("RED ZONE")
                        .font(.head(10 * s, black: true))
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(Capsule().fill(Theme.coral))
                }
            }
        }
    }

    static func has(_ live: LiveInfo?) -> Bool {
        guard let live else { return false }
        return live.bases != nil || live.outs != nil || live.down != nil
    }
}

/// The marker next to a team: the ball for possession, PP for a power play.
struct SideMark: View {
    @Environment(\.textScale) private var s
    let live: LiveInfo?
    let index: Int

    var body: some View {
        if live?.possession == index {
            Image(systemName: "football.fill")
                .font(.system(size: 11 * s))
                .foregroundStyle(live?.redZone == true ? Theme.coral : Theme.amber)
                .accessibilityLabel("Has the ball")
        } else if live?.powerPlay == index {
            Text("PP")
                .font(.head(10 * s, black: true))
                .foregroundStyle(Color(hex: 0x16160f))
                .padding(.horizontal, 4).padding(.vertical, 1)
                .background(Capsule().fill(Theme.amber))
                .accessibilityLabel("Power play")
        }
    }
}

/// Shown under a card when it is tapped: scoring by period, top performers, the last play.
struct GameExpansion: View {
    @Environment(\.textScale) private var s
    let row: Row
    var onBoxScore: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Rule(height: 0.5, color: Theme.cardLine)
            if let box = row.box, box.periods.count == 2 { grid(box) }
            if let leaders = row.box?.leaders, !leaders.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(leaders, id: \.self) { l in
                        Text(l).font(.line(13 * s)).foregroundStyle(Theme.ink2)
                    }
                }
            }
            if let play = row.live?.lastPlay {
                (Text("LAST PLAY  ").font(.head(11 * s, black: true)).foregroundStyle(Theme.accent)
                 + Text(play).font(.line(13 * s)).foregroundStyle(Theme.ink2))
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let onBoxScore {
                Button(action: onBoxScore) {
                    HStack(spacing: 4) {
                        Text("FULL BOX SCORE")
                        Image(systemName: "chevron.right")
                    }
                    .font(.head(13 * s, black: true))
                    .foregroundStyle(Theme.coral)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 2)
    }

    private func label(_ i: Int, _ box: BoxLines) -> String {
        if box.sport == "baseball" || box.regulation == 0 || i < box.regulation { return "\(i + 1)" }
        let extra = i - box.regulation + 1
        if box.sport == "soccer" { return extra == 1 ? "ET" : "PK" }
        return extra == 1 ? "OT" : "\(extra)OT"
    }

    private func grid(_ box: BoxLines) -> some View {
        let n = box.periods.map { $0.count }.max() ?? 0
        let cell: CGFloat = n > 9 ? 22 : 28
        return ScrollView(.horizontal, showsIndicators: false) {
            Grid(alignment: .trailing, horizontalSpacing: 2, verticalSpacing: 4) {
                GridRow {
                    Text("").gridColumnAlignment(.leading)
                    ForEach(0..<n, id: \.self) { i in
                        Text(label(i, box)).frame(width: cell)
                    }
                    Text("T").frame(width: cell + 6)
                }
                .font(.head(11 * s))
                .foregroundStyle(Theme.muted)
                ForEach(0..<2, id: \.self) { side in
                    GridRow {
                        Text(short(side))
                            .font(.head(13 * s, black: true))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                            .frame(maxWidth: 110, alignment: .leading)
                        ForEach(0..<n, id: \.self) { i in
                            let v = i < box.periods[side].count ? box.periods[side][i] : ""
                            Text(v).frame(width: cell)
                                .font(.line(13 * s))
                                .foregroundStyle(Theme.ink2)
                                .monospacedDigit()
                        }
                        Text(row.sides[side].score)
                            .font(.head(14 * s, black: true))
                            .foregroundStyle(Theme.ink)
                            .monospacedDigit()
                            .frame(width: cell + 6)
                    }
                }
            }
        }
    }

    /// Team name without ranking or record: "(5) Duke (8-1)" becomes "Duke".
    private func short(_ side: Int) -> String {
        guard side < row.sides.count else { return "" }
        var n = row.sides[side].name
        if n.hasPrefix("("), let close = n.firstIndex(of: ")") { n = String(n[n.index(after: close)...]) }
        if let open = n.lastIndex(of: "("), n.hasSuffix(")") { n = String(n[..<open]) }
        return n.trimmingCharacters(in: .whitespaces)
    }
}
