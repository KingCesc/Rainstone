import CoreGraphics
import Foundation

extension Board {
    var allowsCardPools: Bool { !friendly.arena }
    var allowsDeckSelection: Bool { !live || !friendly.arena }
}

extension FrogHint {
    func frame(in bounds: CGRect) -> CGRect {
        let spacing = min(bounds.height * 0.36, bounds.width * 0.27)
        let center = bounds.midX + CGFloat(index - 1) * spacing
        let cardTop = bounds.midY + bounds.height * 0.23
        let height = min(64, max(46, (bounds.height * 0.065).rounded()))
        let width = min(bounds.width / 3, height * 3.6)
        return CGRect(x: center - width / 2, y: cardTop, width: width, height: height)
    }
}

struct SecretNotice: Equatable {
    static let columns = 2
    static let maxItems = columns * 3
    let count: Int
    let candidates: Int
    let emptyText: String
    let hints: [SecretHint]
    let overflow: Int
    let rowHeight: CGFloat
    let frame: CGRect

    init?(opponent: Side, options: OverlayOptions, in bounds: CGRect, leftEdge: CGFloat) {
        guard options.enabled.contains(.secrets), opponent.secretCount > 0 else { return nil }
        count = opponent.secretCount
        candidates = opponent.hints.filter { !$0.known }.count
        emptyText = opponent.arena ? L("未公开", "Unrevealed") : L("候选待确认", "No candidates yet")
        let limit = opponent.hints.count > Self.maxItems ? Self.maxItems - 1 : Self.maxItems
        hints = Array(opponent.hints.prefix(limit))
        overflow = opponent.hints.count - hints.count
        let cells = min(Self.maxItems, opponent.hints.count)
        let rows = max(1, (cells + Self.columns - 1) / Self.columns)
        rowHeight = min(24, max(17, floor(bounds.height * 0.024)))
        let width = min(202, max(148, floor(bounds.height * 0.2)))
        let height = rowHeight * CGFloat(rows + 1) + 8
        let weaponEdge = bounds.midX - bounds.height * 0.26
        let x = max(leftEdge + 6, weaponEdge - width)
        let centerY = bounds.maxY - bounds.height * 0.23
        frame = CGRect(x: x, y: centerY - height / 2, width: width, height: height)
    }
}

struct AttackComponent {
    static let feature = TrackerFeature.attack
    static let title = L("双方场攻", "Board attack")
    private static let sample = (friendly: 9, opponent: 3)
    private static let diameterRange: ClosedRange<CGFloat> = 33...46
    let anchor: OverlayAnchor
    let frame: CGRect
    let input: AttackInput

    init?(attack: Int?, friendly: Bool, options: OverlayOptions, preview: Bool, in bounds: CGRect, rightEdge: CGFloat) {
        guard options.enabled.contains(Self.feature), attack != nil || preview else { return nil }
        let value = attack ?? (friendly ? Self.sample.friendly : Self.sample.opponent)
        let label = L("场攻 \(value)", "Board attack \(value)")
        let diameter = min(Self.diameterRange.upperBound, max(Self.diameterRange.lowerBound, floor(bounds.height * 0.044)))
        let inset = bounds.height * 0.3
        let centerY = friendly ? bounds.minY + inset : bounds.maxY - inset
        anchor = friendly ? .friendlyAttack : .opponentAttack
        frame = CGRect(x: rightEdge - diameter, y: centerY - diameter / 2, width: diameter, height: diameter)
        input = AttackInput(attack: value, diameter: diameter, label: attack == nil ? L("预览 · \(label)", "Preview · \(label)") : label)
    }
}

struct TimerLayout {
    private let center: CGPoint
    private let clearance: CGFloat
    private let width: CGFloat
    let lineHeight: CGFloat

    init(in bounds: CGRect, rightEdge: CGFloat) {
        let height = bounds.height
        width = min(136, max(108, floor(height * 0.14)))
        lineHeight = min(16, max(12, floor(height * 0.021)))
        let buttonX = bounds.midX + height * 0.55
        let buttonY = bounds.midY + height * 0.045
        center = CGPoint(x: min(buttonX, rightEdge - width / 2), y: buttonY)
        clearance = ceil(height * 0.05)
    }

    func frame(friendly: Bool, extraCounters: Bool) -> CGRect {
        let verticalPadding: CGFloat = 3
        let height = lineHeight * (extraCounters ? 3 : 2) + 2 * verticalPadding
        let y = friendly ? center.y - clearance - height : center.y + clearance
        return CGRect(x: (center.x - width / 2).rounded(), y: y.rounded(), width: width, height: height)
    }
}

enum Zone {
    case top, deck, bottom, revealed, hand, known, field, other, grave
    case secrets, evidence, effects, expected, choices, extras, discoveries

    var title: String {
        switch self {
        case .top: return L("牌库顶", "Top of deck")
        case .deck: return L("牌库", "Deck")
        case .bottom: return L("牌库底", "Bottom of deck")
        case .revealed: return L("已公开", "Revealed")
        case .hand: return L("手牌", "Hand")
        case .known: return L("已知手牌", "Known hand")
        case .field: return L("场上", "Board")
        case .other: return L("已用完", "Depleted")
        case .grave: return L("坟场", "Graveyard")
        case .secrets: return L("奥秘", "Secrets")
        case .evidence: return L("排除依据", "Ruled out")
        case .effects: return L("效果与进度", "Effects & progress")
        case .expected: return L("推测牌库", "Estimated deck")
        case .choices: return L("发现与选择", "Choices")
        case .extras: return L("额外获得", "Extra cards")
        case .discoveries: return L("发现记录", "Discover history")
        }
    }

    var inDeck: Bool { self == .deck || self == .top || self == .bottom }
}

enum PanelTab: CaseIterable {
    case deck, history

    var title: String { self == .deck ? L("牌表", "Deck") : L("记录", "History") }
}

enum CardRowSize: Int, CaseIterable {
    case small = 18
    case normal = 24
    case large = 30

    var maximumWidth: CGFloat { self == .large ? 260 : 227 }

    func panelWidth(in bounds: CGRect) -> CGFloat {
        let reference = Self.normal.maximumWidth
        let base = min(reference, max(164, floor(bounds.width * 0.114)))
        return (base * maximumWidth / reference).rounded()
    }

    var title: String {
        switch self {
        case .small: return L("偏小", "Small")
        case .normal: return L("正常", "Normal")
        case .large: return L("偏大", "Large")
        }
    }
}

struct PanelState: Equatable {
    static let opponent = PanelState(folded: [.evidence])
    var folded: Set<Zone> = [.field]
    var minimized = false
    var locked = false
    var message: String?
    var page = 0
    var expandedDiscovery: Int?
    var draws: Int?
    var features = OverlayOptions().enabled
    var matchup: String?
    var rowSize: CardRowSize = .normal {
        didSet { page = 0 }
    }
    var tab: PanelTab = .deck {
        didSet { page = 0 }
    }

    func needsRightClickMonitor(groups: [PanelGroup], markers: [HandDetail]) -> Bool {
        guard !locked else { return false }
        return groups.contains { $0.cards.contains { $0.hasPool && !$0.id.isEmpty } }
            || markers.contains { $0.poolSource != nil }
    }
}

enum PanelCommand {
    case fold(Zone), page(Int), minimize, lock, settings, hide, copy, paste, clear
    case pool(String?), tab(PanelTab), discovery(Int), rowSize(CardRowSize), frogHints(Bool), draws(Int?)
    case options(OverlayOptions), move(OverlayAnchor, CGPoint, CGRect)
}

struct PanelGroup: Identifiable {
    let id: Zone
    let title: String
    let folded: Bool
    var cards: [CardRow]
    let hints: [SecretHint]

    var lines: Int { cards.count + hints.count }
}

struct PanelLayout {
    static let rowButtonWidth: CGFloat = 24
    static let barHeight: CGFloat = 30
    let groups: [PanelGroup]
    let bar: CGFloat
    let row: CGFloat
    let height: CGFloat
    let header: CGFloat
    let showsTabs: Bool
    var titleOffset: CGFloat { showsTabs ? bar : 0 }
    let turns: Bool
    let turnHeight: CGFloat
    let warning: String?
    let odds: DrawOdds?
    let matchup: String?
    let draws: Int
    let page: Int
    let pages: Int
    private let acceptsRightClick: Bool

    init(side: Side, friendly: Bool, width: CGFloat, limit: CGFloat, graveyard: Bool,
         inline: Bool, state: PanelState) {
        var sections = [PanelGroup]()
        acceptsRightClick = inline || !state.locked
        func add(_ zone: Zone, _ cards: [CardRow], count: Int? = nil, always: Bool = false) {
            guard always || !cards.isEmpty else { return }
            let total = count ?? cards.reduce(0) { $0 + $1.count }
            let folded = !graveyard && state.folded.contains(zone)
            var label = zone == .choices ? side.choiceTitle ?? zone.title : zone.title
            if zone == .deck && (!side.top.isEmpty || !side.bottomGroups.isEmpty) { label = L("牌库 · 其余", "Rest of deck") }
            sections.append(PanelGroup(id: zone, title: "\(label) (\(total))", folded: folded,
                                       cards: folded ? [] : cards, hints: []))
        }

        let minimized = state.minimized && !graveyard && !inline
        showsTabs = friendly && !minimized && !graveyard
        let history = friendly && state.tab == .history
        let deck = showsTabs && !history && side.hasDeck ? DrawOdds(side: side) : nil
        odds = state.draws == nil ? nil : deck
        matchup = deck == nil ? nil : state.matchup
        draws = max(1, min(state.draws ?? DrawOdds.initialDraws, side.remaining ?? 0))
        turns = inline && !graveyard && !side.handDetails.isEmpty
        warning = graveyard || minimized || history ? nil : side.warning
        if graveyard {
            add(.grave, side.graveyard, always: true)
        } else if history && !minimized {
            add(.choices, side.choices)
            add(.grave, side.graveyard, always: true)
            add(.discoveries, side.discoveries, always: true)
        } else if !minimized {
            if side.secretCount > 0 && state.features.contains(.secrets) {
                let folded = state.folded.contains(.secrets)
                let count = side.hints.filter { !$0.known }.count
                let removed = side.excluded > 0 ? L(" · 排除 \(side.excluded)", " · \(side.excluded) out") : ""
                let title = side.arena ? L("奥秘 (\(side.secretCount))", "Secrets (\(side.secretCount))")
                    : L("奥秘 (\(side.secretCount)) · 候选 \(count)", "Secrets (\(side.secretCount)) · \(count) possible") + removed
                sections.append(PanelGroup(id: .secrets, title: title, folded: folded,
                                           cards: [], hints: folded ? [] : side.hints))
                if !folded {
                    add(.evidence, side.secretReasons.map {
                        CardRow(id: "", name: $0, cost: nil, rarity: "", count: 1, generated: false)
                    })
                }
            }
            let effects = side.effects.filter { state.features.contains($0.id.isEmpty ? .resources : .effects) }
            if friendly {
                add(.choices, side.choices)
                add(.effects, effects, count: effects.count)
                add(.top, side.top)
                if let deck {
                    let split = !side.top.isEmpty || !side.bottomGroups.isEmpty
                    add(.deck, deck.rest + side.unrevealedShuffles, count: split ? nil : side.remaining, always: !split)
                } else {
                    add(.revealed, side.cards.filter { $0.count > 0 }, always: true)
                }
                add(.bottom, side.bottom)
                add(.hand, side.handCards, count: side.hand)
                add(.extras, side.extras)
                add(.field, side.field)
                let empty = side.cards.filter { $0.count == 0 }
                add(.other, empty, count: empty.count)
            } else {
                add(.effects, effects, count: effects.count)
                if state.features.contains(.opponentDetails) {
                    add(.revealed, side.cards.filter { $0.count > 0 }, always: true)
                    add(.known, side.handCards)
                }
                add(.expected, side.expected)
                add(.field, side.field, always: true)
                add(.grave, side.graveyard, always: true)
            }
        }
        if let expanded = state.expandedDiscovery,
           let section = sections.firstIndex(where: { $0.id == .discoveries }),
           let index = sections[section].cards.firstIndex(where: { $0.options?.index == expanded }),
           let options = sections[section].cards[index].options {
            sections[section].cards.insert(contentsOf: options.cards, at: index + 1)
        }
        let scale = min(1, width / CardRowSize.normal.maximumWidth)
        let barHeight = floor(Self.barHeight * scale)
        let turnBars = turns ? (side.handDetails.contains { $0.sourceName != nil } ? 2 : 1) : 0
        let headerBars = (minimized ? 1 : 2) + turnBars + (warning == nil ? 0 : 1)
            + (odds == nil ? 0 : 1) + (matchup == nil ? 0 : 1)
        let lines = sections.reduce(0) { $0 + $1.lines }
        let bars = headerBars + sections.count
        row = CGFloat((inline ? CardRowSize.large : state.rowSize).rawValue)
        bar = min(barHeight, floor((limit - row) / CGFloat(bars + 1)))
        turnHeight = CGFloat(turnBars) * bar
        let available = limit - bar * CGFloat(bars)
        let paginate = row * CGFloat(lines) > available
        let pager: CGFloat = paginate ? bar : 0
        let capacity = max(1, Int((available - pager) / row))
        pages = max(1, (lines + capacity - 1) / capacity)
        page = min(state.page, pages - 1)
        if paginate {
            var skip = page * capacity
            var left = capacity
            sections = sections.compactMap { section in
                guard section.lines > 0 else { return section }
                defer { skip = max(0, skip - section.lines) }
                guard skip < section.lines, left > 0 else { return nil }
                let cards = Array(section.cards.dropFirst(skip).prefix(left))
                let hints = Array(section.hints.dropFirst(skip).prefix(left))
                left -= cards.count + hints.count
                return PanelGroup(id: section.id, title: section.title, folded: false, cards: cards, hints: hints)
            }
        }
        groups = sections
        header = bar * CGFloat(headerBars) + pager
        let shown = sections.reduce(0) { $0 + $1.lines }
        let fixed = header + bar * CGFloat(sections.count)
        height = fixed + row * CGFloat(shown)
    }

    enum Target: Equatable {
        case control, card(String), none
    }

    func poolSource(at y: CGFloat) -> String? {
        guard acceptsRightClick, case .card(let id) = target(at: y),
              groups.contains(where: { $0.cards.contains { $0.hasPool && $0.id == id } }) else { return nil }
        return id
    }

    func handStride(width: CGFloat, count: Int) -> CGFloat {
        min(turnHeight > bar ? 64 : 28, (width - 12) / CGFloat(count))
    }

    func handPool(at point: CGPoint, width: CGFloat, cards: [HandDetail]) -> String? {
        guard turns, !cards.isEmpty, point.y >= 2 * bar, point.y < 2 * bar + turnHeight else { return nil }
        let stride = handStride(width: width, count: cards.count)
        let index = Int(floor((point.x - width / 2) / stride + CGFloat(cards.count) / 2))
        return cards.indices.contains(index) ? cards[index].poolSource : nil
    }

    func target(at y: CGFloat, fromRight: CGFloat = .infinity) -> Target {
        guard y >= 0 && y < height else { return .none }
        if y < bar * (odds == nil ? 2 : 3) { return .control }
        var offset = header
        if pages > 1 && y >= header - bar && y < header { return .control }
        if y < offset { return .none }
        for section in groups {
            offset += bar
            if y < offset { return .control }
            let end = offset + row * CGFloat(section.lines)
            if y < end {
                let index = Int((y - offset) / row)
                if !section.hints.isEmpty { return .card(section.hints[index].id) }
                let card = section.cards[index]
                if card.id.isEmpty { return .none }
                if card.options != nil && fromRight < Self.rowButtonWidth { return .control }
                return .card(card.id)
            }
            offset = end
        }
        return .none
    }
}
