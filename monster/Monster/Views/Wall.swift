import SwiftUI

// MARK: - The painted wall

private struct SeededRandom: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
}

/// Wall paint with panel seams (Fenway, vertical) or slats (Wrigley, horizontal), speckle and shaded edges.
struct WallBackground: View {
    let park: Park

    var body: some View {
        ZStack {
            park.wall
            Canvas { ctx, size in
                guard size.width > 1, size.height > 1 else { return }
                if park == .fenway {
                    var x: CGFloat = 0
                    while x < size.width {
                        ctx.fill(Path(CGRect(x: x, y: 0, width: 2, height: size.height)), with: .color(Color.black.opacity(0.30)))
                        ctx.fill(Path(CGRect(x: x + 2, y: 0, width: 2, height: size.height)), with: .color(Color.white.opacity(0.06)))
                        x += 96
                    }
                } else {
                    var y: CGFloat = 0
                    while y < size.height {
                        ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(Color.black.opacity(0.24)))
                        ctx.fill(Path(CGRect(x: 0, y: y + 1, width: size.width, height: 1)), with: .color(Color.white.opacity(0.05)))
                        y += 15
                    }
                }
                var rng = SeededRandom(state: 7)
                for i in 0..<340 {
                    let x = CGFloat.random(in: 0..<size.width, using: &rng)
                    let y = CGFloat.random(in: 0..<size.height, using: &rng)
                    let dark = i % 3 != 0
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.4, height: 1.4)),
                             with: .color(dark ? Color.black.opacity(0.18) : Color.white.opacity(0.07)))
                }
            }
            LinearGradient(
                stops: [
                    Gradient.Stop(color: Color.black.opacity(0.5), location: 0),
                    Gradient.Stop(color: Color.clear, location: 0.12),
                    Gradient.Stop(color: Color.clear, location: 0.8),
                    Gradient.Stop(color: Color.black.opacity(0.5), location: 1),
                ],
                startPoint: .top, endPoint: .bottom)
        }
        .ignoresSafeArea()
    }
}

// MARK: - Plates

/// A metal plate hung on the wall. `paint` is the white plate used for winners and totals.
struct Plate: View {
    @Environment(\.park) private var park
    let text: String
    var paint = false
    var width: CGFloat = ui(36)
    var height: CGFloat = ui(30)
    var size: CGFloat = 19

    var body: some View {
        Text(text)
            .font(.fixedPlate(text.count > 2 ? size * 0.74 : size))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .foregroundColor(paint ? park.wallDeep : park.paint)
            .frame(width: width, height: height)
            .background(
                RoundedRectangle(cornerRadius: 2)
                    .fill(LinearGradient(
                        colors: paint ? [Color(hex: 0xfbf8ec), Color(hex: 0xdedacb)] : [Color(hex: 0x1a201b), Color(hex: 0x090b09)],
                        startPoint: .top, endPoint: .bottom))
            )
            .overlay(RoundedRectangle(cornerRadius: 2).stroke(Color.white.opacity(paint ? 0 : 0.09), lineWidth: 1))
            .shadow(color: Color.black.opacity(0.55), radius: 0, x: 0, y: 2)
    }
}

/// The wider white plate at the right of a row: Final, a start time, or a live clock in red.
struct StatusPlate: View {
    @Environment(\.park) private var park
    let text: String
    var live = false
    var close = false

    var body: some View {
        Text(text)
            .font(.fixedPlate(12, 600))
            .tracking(0.3)
            .multilineTextAlignment(.center)
            .lineLimit(3)
            .minimumScaleFactor(0.8)
            .foregroundColor(live ? Color.white : park.wallDeep)
            .padding(.horizontal, 5)
            .frame(width: ui(68))
            .frame(minHeight: ui(40))
            .background(
                RoundedRectangle(cornerRadius: 2)
                    .fill(live ? park.live : Color(hex: 0xf1eee0))
            )
            .shadow(color: live ? park.live.opacity(0.65) : Color.black.opacity(0.5), radius: live ? 7 : 0, x: 0, y: live ? 0 : 2)
            .overlay(alignment: .topLeading) {
                if close {
                    Circle().fill(park.lamp).frame(width: 9, height: 9)
                        .shadow(color: park.lamp, radius: 4)
                        .offset(x: -4, y: -4)
                }
            }
    }
}

// MARK: - Header

struct ParkHeader: View {
    @Environment(\.park) private var park

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 7) {
                    Text(park.name.uppercased())
                        .font(.plate(32, 700))
                        .tracking(1)
                        .foregroundColor(park.paint)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                    Text(park.place.uppercased())
                        .font(.plate(11, 500))
                        .tracking(3)
                        .foregroundColor(park.paint.opacity(0.8))
                }
                Spacer(minLength: 8)
                if park == .wrigley { ClockFace() } else { HeightGaugeBadge() }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 10)
            Rectangle().fill(park.paint).frame(height: 4)
            if park == .wrigley {
                IvyBand()
            }
            HStack {
                ParkSwitch()
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
        }
    }
}

/// The clock that sits on top of the Wrigley board, showing the real time.
struct ClockFace: View {
    @Environment(\.park) private var park

    var body: some View {
        TimelineView(.periodic(from: Date(), by: 20)) { context in
            let c = Calendar.current.dateComponents([.hour, .minute], from: context.date)
            let m = Double(c.minute ?? 0)
            let h = Double((c.hour ?? 0) % 12) + m / 60
            ZStack {
                Circle().fill(park.paint)
                ForEach(0..<12, id: \.self) { i in
                    ZStack { Rectangle().fill(park.plate).frame(width: 2, height: 5).offset(y: -21) }
                        .frame(width: 54, height: 54)
                        .rotationEffect(.degrees(Double(i) * 30))
                }
                hand(length: 14, width: 3, degrees: h * 30)
                hand(length: 21, width: 2, degrees: m * 6)
            }
            .frame(width: 54, height: 54)
            .overlay(Circle().stroke(park.plate, lineWidth: 3))
            .shadow(color: Color.black.opacity(0.45), radius: 0, x: 0, y: 3)
        }
        .accessibilityHidden(true)
    }

    private func hand(length: CGFloat, width: CGFloat, degrees: Double) -> some View {
        ZStack { Capsule().fill(park.plate).frame(width: width, height: length).offset(y: -length / 2) }
            .frame(width: 54, height: 54)
            .rotationEffect(.degrees(degrees))
    }
}

/// A row of ivy leaves over a brick stripe.
struct IvyBand: View {
    @Environment(\.park) private var park

    var body: some View {
        VStack(spacing: 0) {
            Canvas { ctx, size in
                let greens: [Color] = [Color(hex: 0x3a8c45), Color(hex: 0x1f6a2d), Color(hex: 0x2f7a3a), Color(hex: 0x4a9a52)]
                var x: CGFloat = -6
                var i = 0
                while x < size.width + 12 {
                    let y = CGFloat((i * 7) % 9)
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 15, height: 15)), with: .color(greens[i % greens.count]))
                    x += 11
                    i += 1
                }
            }
            .frame(height: 20)
            Rectangle().fill(park.accent).frame(height: 6)
        }
        .accessibilityHidden(true)
    }
}

/// Fenway / Wrigley switch.
struct ParkSwitch: View {
    @Environment(\.park) private var park
    @AppStorage("park") private var parkRaw = Park.fenway.rawValue

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Park.allCases) { p in
                Button { parkRaw = p.rawValue } label: {
                    Text(p.title.uppercased())
                        .font(.plate(13, 600))
                        .tracking(1.5)
                        .foregroundColor(p == park ? park.wallDeep : park.paint)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(p == park ? park.paint : Color.clear)
                }
                .buttonStyle(.plain)
            }
        }
        .overlay(RoundedRectangle(cornerRadius: 3).stroke(park.paint, lineWidth: 2))
        .clipShape(RoundedRectangle(cornerRadius: 3))
    }
}

// MARK: - Page chrome

struct PageScaffold<Content: View>: View {
    @Environment(\.park) private var park
    @Environment(\.sidebar) private var sidebar
    var showHeader = true
    /// The narrowest a board column may get (before Mac scaling); the page fits as many columns as that allows.
    var minColumn: CGFloat = 380
    private let content: Content

    init(showHeader: Bool = true, minColumn: CGFloat = 380, @ViewBuilder content: () -> Content) {
        self.showHeader = showHeader
        self.minColumn = minColumn
        self.content = content()
    }

    var body: some View {
        GeometryReader { geo in
            let pad: CGFloat = geo.size.width > 700 ? ui(28) : 16
            let inner = min(geo.size.width, ui(2200)) - pad * 2
            let cols = max(1, min(4, Int(inner / ui(minColumn))))
            ZStack {
                WallBackground(park: park)
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        if showHeader && !sidebar { ParkHeader() }
                        VStack(alignment: .leading, spacing: 0) { content }
                            .padding(.horizontal, pad)
                            .padding(.bottom, 40)
                    }
                    .frame(maxWidth: ui(2200))
                    .frame(maxWidth: .infinity)
                    .environment(\.boardColumns, cols)
                }
            }
        }
        .foregroundColor(park.paint)
    }
}

/// Small painted caption with a rule running out to the right.
struct SectionLabel: View {
    @Environment(\.park) private var park
    let text: String

    var body: some View {
        HStack(spacing: 10) {
            Text(text.uppercased())
                .font(.plate(12, 500))
                .tracking(3)
                .foregroundColor(park.paint.opacity(0.9))
            Rectangle().fill(park.paint.opacity(0.4)).frame(height: 2)
        }
        .padding(.top, 22)
        .padding(.bottom, 6)
    }
}

struct StatusText: View {
    @Environment(\.park) private var park
    let text: String

    var body: some View {
        Text(text)
            .font(.line(14))
            .foregroundColor(park.paint.opacity(0.8))
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
    }
}
