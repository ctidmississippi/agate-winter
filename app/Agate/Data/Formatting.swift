import Foundation

enum Fmt {
    private static let sponsors = [
        "Qatar Airways", "Aramco", "Gulf Air", "STC", "Moët & Chandon", "Lenovo", "Heineken", "Hard Rock", "AWS",
        "Louis Vuitton", "MSC Cruises", "TAG Heuer", "Pirelli", "Singapore Airlines", "Etihad Airways", "Rolex",
        "Mutua", "Rakuten", "BNP Paribas", "BNL", "Emirates", "Mercedes-Benz", "Cinch", "Hologic", "Dubai Duty Free",
        "Credit Agricole", "Libéma", "Terra Wortmann", "Erste Bank", "ATX", "Citi", "Fifth Third", "Mubadala",
        "Boss", "Generali", "Tata", "Nitto",
    ]
    private static let renames = [
        "Western & Southern Open": "Cincinnati Open",
        "Internazionali d'Italia": "Italian Open",
        "Roland Garros": "French Open",
        "Abierto Mexicano Telcel": "Mexican Open",
    ]

    /// A tournament name without the sponsor: "Rolex Paris Masters" becomes "Paris Masters".
    static func plain(_ name: String) -> String {
        var s = name
        for cut in [" presented by ", " presentado por ", " powered by ", " sponsored by ", " - "] {
            if let r = s.range(of: cut, options: .caseInsensitive) { s = String(s[..<r.lowerBound]) }
        }
        for (from, to) in renames where s.localizedCaseInsensitiveContains(from) {
            s = s.replacingOccurrences(of: from, with: to, options: .caseInsensitive)
        }
        for sp in sponsors {
            guard s.count > sp.count + 3 else { continue }
            s = s.replacingOccurrences(of: "\\b" + NSRegularExpression.escapedPattern(for: sp) + "\\b", with: "",
                                       options: [.regularExpression, .caseInsensitive])
        }
        let squeezed = s.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: " ,-:·"))
        // If stripping leaves one bare word ("Boss Open" becoming "Open"), keep the original.
        return squeezed.contains(" ") || squeezed == name ? squeezed : (name.contains(" ") ? name : squeezed)
    }

    private static func posix(_ format: String, tz: TimeZone? = nil) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        if let tz { f.timeZone = tz }
        f.dateFormat = format
        return f
    }

    private static let parser = posix("yyyy-MM-dd'T'HH:mm'Z'", tz: TimeZone(identifier: "UTC"))
    private static let parserSeconds = posix("yyyy-MM-dd'T'HH:mm:ss'Z'", tz: TimeZone(identifier: "UTC"))

    private static let clock: DateFormatter = {
        let f = posix("h:mm a")
        f.amSymbol = "a.m."
        f.pmSymbol = "p.m."
        return f
    }()

    private static let dayClock: DateFormatter = {
        let f = posix("EEE h:mm a")
        f.amSymbol = "a.m."
        f.pmSymbol = "p.m."
        return f
    }()

    private static let shortDate = posix("MMM d")
    private static let longDate = posix("EEEE · MMMM d, yyyy")
    private static let weekday = posix("EEEE")

    static func parse(_ s: String?) -> Date? {
        guard let s else { return nil }
        return parser.date(from: s) ?? parserSeconds.date(from: s)
    }

    /// "just now", "4 min ago", "2 hr ago", or the day for anything older.
    static func ago(_ d: Date?) -> String {
        guard let d else { return "never" }
        let secs = Int(Date().timeIntervalSince(d))
        if secs < 60 { return "just now" }
        if secs < 3600 { return "\(secs / 60) min ago" }
        if secs < 86_400 { return "\(secs / 3600) hr ago" }
        return shortDate.string(from: d)
    }

    static func time(_ d: Date?) -> String { d.map { clock.string(from: $0) } ?? "TBA" }
    static func dayTime(_ d: Date?) -> String { d.map { dayClock.string(from: $0) } ?? "TBA" }
    static func shortDay(_ d: Date?) -> String { d.map { shortDate.string(from: $0) } ?? "" }
    static func longDay(_ d: Date) -> String { longDate.string(from: d) }
    static func weekdayName(_ d: Date) -> String { weekday.string(from: d) }
}

extension Team {
    func label(for league: League) -> String {
        if league.useLocation {
            let loc = location ?? ""
            let ambiguous = ["LA", "Los Angeles", "New York", "NY", "Chicago"].contains(loc)
            if league.isProUS && ambiguous { return shortDisplayName ?? displayName ?? loc }
            if !loc.isEmpty { return loc }
        }
        return shortDisplayName ?? displayName ?? location ?? abbreviation ?? "?"
    }

    /// Everything we match favorites against.
    var searchText: String {
        [location, name, displayName, shortDisplayName].compactMap { $0 }.joined(separator: " ")
    }
}

extension Athlete {
    var label: String { shortName ?? displayName ?? fullName ?? "?" }
}

func isFavorite(_ text: String, favorites: [String]) -> Bool {
    let hay = text.lowercased()
    return favorites.contains { !$0.isEmpty && hay.contains($0) }
}

/// Favorite-team highlighting is switched off: only live games are colored.
func parseFavorites(_ raw: String) -> [String] { [] }
