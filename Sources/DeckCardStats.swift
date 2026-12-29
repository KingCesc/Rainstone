import Foundation

struct DeckCardStats {
    enum Metric: String, CaseIterable {
        case offered = "起手见到"
        case kept = "起手保留"
        case discovered = "发现选取"
        case played = "打出"

        var denominator: String {
            switch self {
            case .offered, .played: return "出现局 / 有记录"
            case .kept: return "保留 / 见到"
            case .discovered: return "选取 / 提供"
            }
        }
    }

    struct Sample {
        var count = 0
        var opportunities = 0
        var record = DeckResults.Record()
    }

    private(set) var games = 0
    private(set) var cards = [String: Sample]()

    init(_ matches: [ReplaySummary], metric: Metric, source: String? = nil) {
        for match in matches where match.result == "胜利" || match.result == "失败" {
            let events: [String]
            var offered = [String]()
            switch metric {
            case .offered, .kept:
                guard let opening = match.opening else { continue }
                events = metric == .offered ? opening.offered : opening.kept
                if metric == .kept { offered = opening.offered }
            case .discovered:
                guard let choices = match.discoveries else { continue }
                let relevant = choices.filter { source == nil || $0.source == source }
                if source != nil && relevant.isEmpty { continue }
                events = relevant.map(\.selected)
                for choice in relevant { offered += Set(choice.alternatives + [choice.selected]) }
            case .played:
                guard let played = match.played else { continue }
                events = played
            }
            games += 1
            for id in offered { cards[id, default: Sample()].opportunities += 1 }
            for id in events { cards[id, default: Sample()].count += 1 }
            for id in Set(events) { cards[id, default: Sample()].record.include(match) }
        }
    }
}
