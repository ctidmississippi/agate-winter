import SwiftUI
import UIKit

/// Size helpers. On a Mac everything the app draws is scaled up so the boards read at desk distance.
enum UI {
    static let isMac: Bool = {
        #if targetEnvironment(macCatalyst)
        return true
        #else
        return ProcessInfo.processInfo.isiOSAppOnMac
        #endif
    }()
    static let s: CGFloat = isMac ? 1.2 : 1
}

@inline(__always) func ui(_ x: CGFloat) -> CGFloat { x * UI.s }

// MARK: - Environment

private struct SidebarKey: EnvironmentKey { static let defaultValue = false }
private struct ColumnsKey: EnvironmentKey { static let defaultValue = 1 }
extension EnvironmentValues {
    /// True when the sidebar layout is on screen (the park header then lives in the sidebar).
    var sidebar: Bool {
        get { self[SidebarKey.self] }
        set { self[SidebarKey.self] = newValue }
    }
    /// How many board columns the current page has room for.
    var boardColumns: Int {
        get { self[ColumnsKey.self] }
        set { self[ColumnsKey.self] = newValue }
    }
}

// MARK: - Columns

/// Lays items into `columns` side-by-side stacks, always adding to the shortest one, so boards of different
/// heights pack without gaps.
struct Masonry<Item: Identifiable, Cell: View>: View {
    @Environment(\.boardColumns) private var columns
    let items: [Item]
    let spacing: CGFloat
    let weight: (Item) -> Int
    let cell: (Item) -> Cell

    init(items: [Item], spacing: CGFloat = 28, weight: @escaping (Item) -> Int,
         @ViewBuilder cell: @escaping (Item) -> Cell) {
        self.items = items
        self.spacing = spacing
        self.weight = weight
        self.cell = cell
    }

    private var split: [[Item]] {
        let n = max(1, columns)
        var out = Array(repeating: [Item](), count: n)
        var load = Array(repeating: 0, count: n)
        for item in items {
            let i = load.indices.min { load[$0] < load[$1] } ?? 0
            out[i].append(item)
            load[i] += weight(item)
        }
        return out
    }

    var body: some View {
        if columns <= 1 {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(items) { cell($0) }
            }
        } else {
            HStack(alignment: .top, spacing: spacing) {
                ForEach(Array(split.enumerated()), id: \.offset) { _, col in
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(col) { cell($0) }
                    }
                    .frame(maxWidth: .infinity, alignment: .top)
                }
            }
        }
    }
}

// MARK: - Mac window niceties

extension View {
    /// Gives a sheet a proper size on a Mac instead of a phone-width card.
    @ViewBuilder func macSheetSize() -> some View {
        if UI.isMac { frame(minWidth: 820, idealWidth: 900, minHeight: 760, idealHeight: 820) } else { self }
    }
}

enum MacWindow {
    /// Keeps the window from being squeezed back to phone width.
    static func setMinimumSize() {
        #if targetEnvironment(macCatalyst)
        for scene in UIApplication.shared.connectedScenes {
            (scene as? UIWindowScene)?.sizeRestrictions?.minimumSize = CGSize(width: 980, height: 680)
        }
        #endif
    }
}

// MARK: - Sidebar

enum AppPage: String, CaseIterable, Identifiable {
    case scores, standings, ranks
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var icon: String {
        switch self {
        case .scores: return "sportscourt"
        case .standings: return "list.number"
        case .ranks: return "trophy"
        }
    }
}

/// The left rail: the park's name and gauge up top, then the three pages hung as plates.
struct SidebarRail: View {
    @Environment(\.park) private var park
    @Binding var selection: AppPage

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Text(park.name.uppercased())
                    .font(.plate(28, 700))
                    .tracking(1)
                    .foregroundColor(park.paint)
                    .fixedSize(horizontal: false, vertical: true)
                Text(park.place.uppercased())
                    .font(.plate(11, 500))
                    .tracking(3)
                    .foregroundColor(park.paint.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, ui(30))
            Rectangle().fill(park.paint).frame(height: 4).padding(.vertical, ui(14))
            if park == .wrigley { IvyBand().padding(.bottom, ui(14)) }

            ForEach(AppPage.allCases) { item in
                Button { selection = item } label: {
                    HStack(spacing: 12) {
                        Image(systemName: item.icon).font(.system(size: ui(17), weight: .semibold)).frame(width: ui(24))
                        Text(item.title.uppercased()).font(.plate(18, 700)).tracking(1.5)
                        Spacer(minLength: 0)
                    }
                    .foregroundColor(selection == item ? park.wallDeep : park.paint)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .background(
                        RoundedRectangle(cornerRadius: 3)
                            .fill(selection == item ? park.paint : Color.black.opacity(0.22))
                    )
                    .shadow(color: Color.black.opacity(0.45), radius: 0, x: 0, y: selection == item ? 2 : 0)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(KeyEquivalent(Character("\(AppPage.allCases.firstIndex(of: item)! + 1)")), modifiers: .command)
                .padding(.bottom, 8)
            }

            Spacer(minLength: 20)
            ParkSwitch().padding(.bottom, 16)
            HStack {
                if park == .wrigley { ClockFace() } else { HeightGaugeBadge() }
                Spacer()
            }
            .padding(.bottom, 22)
        }
        .padding(.horizontal, 20)
        .frame(width: ui(250))
        .frame(maxHeight: .infinity, alignment: .top)
        .background(
            ZStack(alignment: .trailing) {
                park.wallDeep.opacity(0.55)
                Rectangle().fill(park.paint.opacity(0.35)).frame(width: 2)
            }
            .ignoresSafeArea()
        )
    }
}

struct HeightGaugeBadge: View {
    @Environment(\.park) private var park
    var body: some View {
        VStack(spacing: 4) {
            Text("37′ 2″").font(.fixedPlate(20, 600)).foregroundColor(park.paint)
            Text("WALL HEIGHT").font(.fixedPlate(8, 500)).tracking(1.5).foregroundColor(park.paint.opacity(0.7))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(RoundedRectangle(cornerRadius: 2).fill(park.plate))
        .shadow(color: Color.black.opacity(0.5), radius: 0, x: 0, y: 2)
    }
}
