import Foundation

struct ArenaDeck {
    let hero: String
    let cards: [String: Int]
}

struct ArenaLog {
    private static let deckSize = 30
    private let session: LogSessionTime?
    private var snapshots: [(time: TimeInterval, deck: ArenaDeck?)] = []
    private var pending: (hero: String, cards: [String])?
    private var lastTime: TimeInterval?

    init(session: LogSessionTime? = nil) { self.session = session }

    private func precedes(_ event: TimeInterval, _ time: TimeInterval) -> Bool {
        if let session {
            return (session.dayOffset(for: event), event) <= (session.dayOffset(for: time), time)
        }
        let halfDay: TimeInterval = 12 * 60 * 60
        let elapsed = elapsedSince(event, at: time)
        return event == time || (elapsed > 0 && elapsed < halfDay)
    }

    func deck(beforeGameLine line: String) -> ArenaDeck? {
        guard let time = TurnClock.timestamp(line) else { return nil }
        return snapshots.last { precedes($0.time, time) }?.deck
    }

    mutating func consume(_ line: String) {
        let contents = "DraftManager.OnChoicesAndContents - Draft "
        guard line.contains(contents) || line.contains("SetDraftMode - ") || line.contains("DraftManager.OnBegin")
                || line.contains("DraftManager.OnChosen") || line.contains("Client chooses:") else { return }
        guard let time = TurnClock.timestamp(line) else {
            self = ArenaLog(session: session)
            return
        }
        if let lastTime, !precedes(lastTime, time) {
            pending = nil
            snapshots.append((time, nil))
            return
        }
        lastTime = time
        let event = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if let range = event.range(of: contents) {
            let detail = event[range.upperBound...]
            if let card = detail.wholeMatch(of: #/deck contains card ([A-Za-z0-9_]+)/#),
               let count = pending?.cards.count, count < Self.deckSize {
                pending?.cards.append(String(card.1))
                return
            }
            let header = detail.wholeMatch(of: #/Deck ID: [0-9]+, Hero Card = (HERO_[0-9]+[A-Za-z0-9_]*)/#)
            pending = header.map { (String($0.1), []) }
            snapshots.append((time, nil))
            return
        }
        if event.hasSuffix("SetDraftMode - ACTIVE_DRAFT_DECK"), let pending, pending.cards.count == Self.deckSize {
            let cards = Dictionary(pending.cards.map { ($0, 1) }, uniquingKeysWith: +)
            snapshots.append((time, ArenaDeck(hero: pending.hero, cards: cards)))
        } else {
            snapshots.append((time, nil))
        }
        pending = nil
    }
}
