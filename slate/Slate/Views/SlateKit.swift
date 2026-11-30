import SwiftUI

/// Fixed palette and small building blocks for the Slate look (navy, cream, lavender, hard edges).
enum Slt {
    static let navy = Color(uiColor: UIColor(hex: 0x1b3763))
    static let navyDeep = Color(uiColor: UIColor(hex: 0x14284a))
    static let cream = Color(uiColor: UIColor(hex: 0xf8f1dd))
    static let strip = Color(uiColor: UIColor(hex: 0xeee4cc))
    static let lav = Color(uiColor: UIColor(hex: 0xe6dff2))
    static let red = Color(uiColor: UIColor(hex: 0xc4001d))
    static let ink = Color(uiColor: UIColor(hex: 0x16223f))
    static let muted = Color(uiColor: UIColor(hex: 0x5d6685))
    static let gold = Color(uiColor: UIColor(hex: 0xc9a227))
    static let paper = Color(uiColor: UIColor(hex: 0xfffaf0))
}

extension Font {
    static func plate(_ size: CGFloat) -> Font { .custom("SlatePlate-Bold", size: size) }
    static func cond(_ size: CGFloat, _ weight: String = "SemiBold") -> Font { .custom("SlateLine-\(weight)", size: size) }
}

extension Text {
    /// Letterspaced heading in the plate face.
    func plate(_ size: CGFloat, spacing: CGFloat = 3, color: Color = Slt.ink) -> some View {
        self.font(.plate(size)).tracking(spacing).foregroundColor(color)
    }
}

/// Squared button with a hard border, used for filters and panel actions.
struct BoxChip: View {
    let label: String
    var selected = false
    var size: CGFloat = 15
    var fill: Color = .white
    var line: Color = Slt.navyDeep
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .plate(size, spacing: 2.5, color: selected ? .white : Slt.ink)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(selected ? Slt.navyDeep : fill)
                .overlay(Rectangle().stroke(line, lineWidth: 2))
        }
        .buttonStyle(.plain)
    }
}

/// A letterspaced small label like QUALITY or CONFERENCE.
struct FilterLabel: View {
    let text: String
    var body: some View {
        Text(text).plate(13, spacing: 3.5, color: Slt.muted)
    }
}

struct Logo: View {
    let url: URL?
    var size: CGFloat = 24
    var body: some View {
        AsyncImage(url: url) { img in
            img.resizable().scaledToFit()
        } placeholder: {
            Image(systemName: "shield.lefthalf.filled").resizable().scaledToFit().foregroundColor(.gray.opacity(0.5))
        }
        .frame(width: size, height: size)
    }
}

/// Navy band with the app name, a back button and a menu, and a slanted cream strip under it.
struct SlateHeader: View {
    var canGoBack: Bool
    var back: () -> Void
    var menu: () -> AnyView

    var body: some View {
        ZStack(alignment: .bottom) {
            Slt.navy
            HStack {
                if canGoBack {
                    Button(action: back) {
                        Image(systemName: "chevron.left").font(.system(size: 22, weight: .bold)).foregroundColor(.white)
                            .frame(width: 44, height: 44)
                    }
                } else {
                    Color.clear.frame(width: 44, height: 44)
                }
                Spacer()
                Text("Slate")
                    .font(.plate(34))
                    .foregroundColor(Color(red: 0.78, green: 0.8, blue: 0.86))
                    .rotationEffect(.degrees(-8))
                    .offset(y: -2)
                Spacer()
                menu()
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 14)
        }
        .frame(height: 72)
        .overlay(alignment: .bottom) {
            SlantStrip().fill(Slt.strip).frame(height: 12).offset(y: 12)
        }
        .zIndex(1)
    }
}

struct SlantStrip: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 0))
        p.addLine(to: CGPoint(x: r.width, y: 0))
        p.addLine(to: CGPoint(x: r.width, y: r.height))
        p.addLine(to: CGPoint(x: r.width * 0.93, y: r.height * 0.15))
        p.addLine(to: CGPoint(x: r.width * 0.07, y: r.height * 0.15))
        p.addLine(to: CGPoint(x: 0, y: r.height))
        p.closeSubpath()
        return p
    }
}
