import Foundation

struct DeckCardStats {
    enum Metric: CaseIterable {
        case offered, kept, discovered, played

        var title: String {
            switch self {
            case .offered: return L("起手见到", "Offered")
            case .kept: return L("起手保留", "Kept")
            case .discovered: return L("发现选取", "Discovered")
            case .played: return L("打出", "Played")
            }
        }

        var denominator: String {
            switch self {
            case .offered, .played: return L("出现局 / 有记录", "Games / Total")
            case .kept: return L("保留 / 见到", "Kept / Offered")
            case .discovered: return L("选取 / 提供", "Picked / Offered")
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
