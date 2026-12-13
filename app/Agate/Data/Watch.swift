import Foundation

/// How worth watching a game is right now, 0...100, with a short reason.
/// Live and close beats live and late beats starting soon beats a blowout beats finished.
enum Watch {
    struct Pick {
        var score: Double
        var why: String
    }

    /// Points that count as "one score" in each sport.
    private static func unit(_ sport: String) -> Double {
        switch sport {
        case "basketball": return 3
        case "football": return 8
        default: return 1          // hockey, baseball, soccer, volleyball sets...
        }
    }

    /// Regulation periods in a game.
    private static func periods(_ sport: String, _ leagueID: String) -> Double {
        switch sport {
        case "basketball": return leagueID == "cbb-m" ? 2 : 4
        case "football": return 4
        case "hockey": return 3
        case "baseball": return 9
        case "soccer": return 2
        default: return 4
        }
    }

    static func live(sport: String, leagueID: String, a: Int, b: Int, period: Int,
                     overtime: Bool = false, ranked: Int = 0, tv: String?, national: Bool) -> Pick {
        let margin = Double(abs(a - b))
        let u = unit(sport)
        let closeness: Double = max(0, 1 - margin / (u * 4))
        let regulation: Double = periods(sport, leagueID)
        let late: Double = overtime ? 1 : min(1, Double(max(period, 1)) / regulation)
        var score: Double = 40
        score += 35 * closeness * (0.35 + 0.65 * late)
        score += Double(min(ranked, 2)) * 6
        if national { score += 5 }
        if overtime { score += 12 }

        var why: [String] = []
        if overtime { why.append("Overtime") }
        if a == b { why.append("Tied") }
        else if margin <= u { why.append("One-score game") }
        else if margin <= u * 2 { why.append("Within \(abs(a - b))") }
        else if closeness == 0 { why.append("Blowout") }
        if !overtime && late >= 0.75 && closeness > 0.5 { why.append("Late") }
        if ranked == 2 { why.append("Top-25 matchup") } else if ranked == 1 { why.append("Ranked team") }
        if national, let tv { why.append("National TV · \(tv)") }
        return Pick(score: score, why: why.isEmpty ? "In progress" : why.joined(separator: " · "))
    }

    static func upcoming(start: Date?, ranked: Int = 0, tv: String?, national: Bool) -> Pick {
        var score: Double = 30
        var why: [String] = []
        if let start {
            let mins = start.timeIntervalSinceNow / 60
            if mins <= 0 { score += 16; why.append("Starting now") }
            else if mins <= 30 { score += 15; why.append("Starts in \(Int(mins.rounded())) min") }
            else if mins <= 120 { score += 8; why.append("Starts soon") }
            else if mins > 24 * 60 { score -= 10 }
        }
        score += Double(min(ranked, 2)) * 6
        if ranked == 2 { why.append("Top-25 matchup") } else if ranked == 1 { why.append("Ranked team") }
        if national { score += 5; if let tv { why.append("National TV · \(tv)") } }
        return Pick(score: score, why: why.joined(separator: " · "))
    }

    /// Finished games sit below everything else, ordered by how big the result was.
    static func final(weight: Int?) -> Pick {
        Pick(score: min(20, Double(weight ?? 0) / 5), why: "")
    }
}
