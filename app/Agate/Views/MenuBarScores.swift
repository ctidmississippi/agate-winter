#if os(macOS)
import SwiftUI
import AppKit

/// Keeps today's scores fresh for the menu bar, even when the main window is closed. Loading goes through
/// ScoresStore, so close-game and nightly alerts keep firing as well.
@MainActor
final class MenuBarModel: ObservableObject {
    let store = ScoresStore()
    @Published var liveCount = 0
    private var task: Task<Void, Never>?

    init() {
        task = Task { [weak self] in await self?.run() }
    }

    private var leagues: [League] {
        let raw = UserDefaults.standard.string(forKey: "disabledLeagues") ?? ""
        let off = DisabledLeagues.set(from: raw)
        return Catalog.all.filter { !off.contains($0.id) }
    }

    private func run() async {
        while !Task.isCancelled {
            await reload()
            let seconds: UInt64 = store.hasLive ? 45 : 300
            try? await Task.sleep(nanoseconds: seconds * 1_000_000_000)
        }
    }

    func reload() async {
        await store.load(date: Date(), leagues: leagues)
        liveCount = rows.filter { $0.kind == .live }.count
    }

    /// Team games for today, live first, then by start time.
    var rows: [Row] {
        var out: [Row] = []
        for g in store.groups {
            for b in g.blocks {
                for r in b.rows where r.sides.count == 2 { out.append(r) }
            }
        }
        return out.sorted { (x: Row, y: Row) -> Bool in
            let lx: Int = x.kind == .live ? 0 : 1
            let ly: Int = y.kind == .live ? 0 : 1
            if lx != ly { return lx < ly }
            let dx: Date = x.start ?? Date.distantFuture
            let dy: Date = y.start ?? Date.distantFuture
            return dx < dy
        }
    }
}

struct MenuBarLabel: View {
    @ObservedObject var model: MenuBarModel
    var body: some View {
        if model.liveCount > 0 {
            Text("● \(model.liveCount)")
        } else {
            Image(systemName: "sportscourt")
        }
    }
}

struct MenuBarContent: View {
    @ObservedObject var model: MenuBarModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let rows = model.rows
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("SCOREBOARD")
                    .font(.nameplate(22))
                    .foregroundStyle(Theme.accent)
                Spacer()
                if model.store.isLoading { ProgressView().controlSize(.small) }
            }
            .padding(.horizontal, 14).padding(.top, 12).padding(.bottom, 8)

            Divider()

            if rows.isEmpty {
                Text(model.store.isLoading ? "Loading scores…" : "No games today.")
                    .font(.line(14))
                    .foregroundStyle(Theme.muted)
                    .padding(14)
            } else {
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(rows.prefix(16)) { r in
                            MenuBarGame(row: r)
                        }
                    }
                    .padding(12)
                }
                .frame(maxHeight: 420)
            }

            Divider()

            HStack(spacing: 14) {
                Button("Open") {
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                }
                Button("Refresh") { Task { await model.reload() } }
                SettingsLink { Text("Settings…") }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
            .buttonStyle(.plain)
            .font(.head(14))
            .foregroundStyle(Theme.coral)
            .padding(.horizontal, 14).padding(.vertical, 10)
        }
        .frame(width: 340)
        .background(Theme.paper)
    }
}

private struct MenuBarGame: View {
    let row: Row
    var body: some View {
        let live = row.kind == .live
        HStack(alignment: .center, spacing: 10) {
            VStack(spacing: 4) {
                ForEach(Array(row.sides.enumerated()), id: \.offset) { _, side in
                    HStack {
                        Text(side.name)
                            .font(.head(15, black: live || side.won))
                            .foregroundStyle(live || side.won ? Theme.ink : Theme.muted)
                            .lineLimit(1)
                        Spacer(minLength: 6)
                        Text(side.score)
                            .font(.head(18, black: true))
                            .monospacedDigit()
                            .foregroundStyle(live || side.won ? Theme.ink : Theme.muted)
                    }
                }
            }
            VStack(alignment: .trailing, spacing: 4) {
                Text(row.right.uppercased())
                    .font(.head(11))
                    .foregroundStyle(live ? Theme.accent : Theme.muted)
                    .multilineTextAlignment(.trailing)
                if let tv = row.tv { TVChip(name: tv) }
            }
            .frame(width: 84, alignment: .trailing)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.cardLine, lineWidth: 1))
    }
}
#endif
