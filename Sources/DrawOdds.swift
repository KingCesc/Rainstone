import Foundation

struct DrawOdds {
    static let initialDraws = 3
    let rest: [CardRow]
    let total: Int
    let unavailable: String?
    private let top: [CardRow]
    private let bottom: [[CardRow]]
    private let randomCount: Int

    init(side: Side) {
        top = side.top
        bottom = side.bottomGroups
        total = side.remaining ?? 0
        var placed = [String: Int]()
        for card in top + side.bottom { placed[card.id, default: 0] += card.count }
        rest = side.cards.compactMap { card in
            var row = card
            row.count -= placed[card.id, default: 0]
            return row.count > 0 ? row : nil
        }
        randomCount = rest.reduce(0) { $0 + $1.count }
        if side.code == nil { unavailable = L("未识别套牌", "No deck detected") }
        else if !side.unrevealedShuffles.isEmpty { unavailable = L("洗入牌未全部公开", "Unknown shuffles") }
        else if side.warning != nil || randomCount + placed.values.reduce(0, +) != total {
            unavailable = L("牌库数量不符", "Deck size mismatch")
        } else if total == 0 { unavailable = L("牌库已空", "Empty deck") }
        else { unavailable = nil }
    }

    func chance(_ id: String, draws: Int) -> Double? {
        guard unavailable == nil, draws > 0, draws <= total else { return nil }
        if top.prefix(draws).contains(where: { $0.id == id }) { return 1 }
        var left = draws - top.count
        guard left > 0 else { return 0 }
        let copies = rest.first { $0.id == id }?.count ?? 0
        if left <= randomCount {
            return PoolOdds.withoutReplacement(total: randomCount, matching: copies, draws: left)
        }
        if copies > 0 { return 1 }
        left -= randomCount
        for group in bottom where left > 0 {
            let size = group.reduce(0) { $0 + $1.count }
            if let card = group.first(where: { $0.id == id }) {
                return left > size - card.count ? 1 : nil
            }
            left -= size
        }
        return 0
    }

    func label(_ id: String, draws: Int) -> String? {
        guard let chance = chance(id, draws: draws) else { return nil }
        let high = 0.9999
        let format = FloatingPointFormatStyle<Double>.Percent.percent.precision(.fractionLength(0...2))
        return chance > high && chance < 1 ? ">" + high.formatted(format) : chance.formatted(format)
    }
}
