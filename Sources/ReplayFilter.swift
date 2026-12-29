import Foundation

struct ReplayFilter: Equatable {
    var opponent = ""
    var start: Date?
    var end: Date?
    var mode: MatchMode? {
        didSet {
            if mode == .arena {
                format = ""
                deckName = ""
            }
        }
    }
    var format = ""
    var result = ""
    var deckName = ""
    var profession = ""
    var friendlyFirst: Bool?

    var hasConditions: Bool {
        start != nil || end != nil || mode != nil || !format.isEmpty || !result.isEmpty ||
            !deckName.isEmpty || !profession.isEmpty || friendlyFirst != nil
    }

    func matches(_ match: ReplaySummary, catalog: Catalog?, calendar: Calendar = .current) -> Bool {
        let query = opponent.trimmingCharacters(in: .whitespacesAndNewlines)
        if !query.isEmpty && match.opponentName?.localizedCaseInsensitiveContains(query) != true { return false }
        if let start, calendar.compare(match.started, to: start, toGranularity: .day) == .orderedAscending { return false }
        if let end, calendar.compare(match.started, to: end, toGranularity: .day) == .orderedDescending { return false }
        if let mode, match.matchMode != mode { return false }
        if match.matchMode == .arena && (!format.isEmpty || !deckName.isEmpty) { return false }
        if !format.isEmpty && match.format != format { return false }
        if !result.isEmpty && match.result != result { return false }
        if !deckName.isEmpty && match.deckName != deckName { return false }
        if let friendlyFirst, match.friendlyFirst != friendlyFirst { return false }
        if !profession.isEmpty && match.opponentHero.flatMap({ catalog?.card(id: $0)?.playerClass }) != profession { return false }
        return true
    }
}
