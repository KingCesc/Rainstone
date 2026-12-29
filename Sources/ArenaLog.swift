import Foundation

struct ArenaLog {
    private static let deckSize = 30
    private var snapshots: [(time: TimeInterval, cards: [String: Int]?)] = []
    private var pending: [String]?
    private var lastTime: TimeInterval?

    private func precedes(_ event: TimeInterval, _ time: TimeInterval) -> Bool {
        let halfDay: TimeInterval = 12 * 60 * 60
        let elapsed = elapsedSince(event, at: time)
        return event == time || (elapsed > 0 && elapsed < halfDay)
    }

    func deck(beforeGameLine line: String) -> [String: Int]? {
        guard let time = TurnClock.timestamp(line) else { return nil }
        return snapshots.last { precedes($0.time, time) }?.cards
    }

    mutating func consume(_ line: String) {
        let contents = "DraftManager.OnChoicesAndContents - Draft "
        guard line.contains(contents) || line.contains("SetDraftMode - ") || line.contains("DraftManager.OnBegin")
                || line.contains("DraftManager.OnChosen") || line.contains("Client chooses:") else { return }
        guard let time = TurnClock.timestamp(line) else {
            self = ArenaLog()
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
               let count = pending?.count, count < Self.deckSize {
                pending?.append(String(card.1))
                return
            }
            pending = detail.wholeMatch(of: #/Deck ID: [0-9]+, Hero Card = HERO_[0-9]+[A-Za-z0-9_]*/#) == nil ? nil : []
            snapshots.append((time, nil))
            return
        }
        if event.hasSuffix("SetDraftMode - ACTIVE_DRAFT_DECK"), let pending, pending.count == Self.deckSize {
            snapshots.append((time, Dictionary(pending.map { ($0, 1) }, uniquingKeysWith: +)))
        } else {
            snapshots.append((time, nil))
        }
        pending = nil
    }
}
