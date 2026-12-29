import SwiftUI

let trackerName = L("雨石", "Rainstone")

extension Color {
    static let brass = Color(red: 1, green: 0.77, blue: 0.39)
    static let parchment = Color(red: 1, green: 0.89, blue: 0.73)
    static let ink = Color(red: 0.023, green: 0.028, blue: 0.105)
    static let mist = Color(red: 0.72, green: 0.77, blue: 0.87)
    static let jade = Color(red: 0.42, green: 0.87, blue: 0.73)
}

enum Art {
    static var alternates = [String: String]()
    static let cacheDirectory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        .appendingPathComponent(Bundle.main.bundleIdentifier ?? "local.rainstone.tracker", isDirectory: true)
        .appendingPathComponent("CardArt", isDirectory: true)
    static let cache = NSCache<NSString, NSImage>()
    static let directory = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/HSTracker/tiles")
    private static let illustrations = directory.deletingLastPathComponent().appendingPathComponent("arts")

    static func tile(_ id: String) -> NSImage? {
        guard !id.contains("/") else { return nil }
        if let image = cache.object(forKey: id as NSString) { return image }
        guard let image = localTile(id) ?? alternates[id].flatMap(localTile) else { return nil }
        cache.setObject(image, forKey: id as NSString)
        return image
    }

    private static func localTile(_ id: String) -> NSImage? {
        let name = id + ".jpg"
        let tile = cacheDirectory.appendingPathComponent("tiles").appendingPathComponent(name)
        return NSImage(contentsOf: tile) ?? NSImage(contentsOf: directory.appendingPathComponent(name))
            ?? NSImage(contentsOf: illustrations.appendingPathComponent(name))
    }
}

private struct PoolClickArea: NSViewRepresentable {
    let open: (CGPoint) -> Void

    final class Area: NSView {
        var open: ((CGPoint) -> Void)?
        override var isFlipped: Bool { true }

        override func hitTest(_ point: NSPoint) -> NSView? {
            NSApp.currentEvent?.type == .rightMouseDown ? super.hitTest(point) : nil
        }

        override func rightMouseDown(with event: NSEvent) {
            open?(convert(event.locationInWindow, from: nil))
        }
    }

    func makeNSView(context: Context) -> Area { Area() }
    func updateNSView(_ area: Area, context: Context) { area.open = open }
}

struct Strip: View {
    let card: CardRow
    let height: CGFloat
    let width: CGFloat
    let hover: (String?) -> Void
    let expandedDiscovery: Int?
    let action: (PanelCommand) -> Void

    private var tint: Color {
        switch card.rarity {
        case "LEGENDARY": return Color(red: 0.78, green: 0.51, blue: 0.18)
        case "EPIC": return Color(red: 0.53, green: 0.32, blue: 0.68)
        case "RARE": return Color(red: 0.34, green: 0.57, blue: 0.91)
        default: return Color(red: 0.79, green: 0.79, blue: 0.81)
        }
    }

    private var badge: some View {
        Group {
            if card.count > 1 {
                Text(String(card.count)).font(.system(size: height * 0.56, weight: .bold)).foregroundStyle(Color.mist)
            } else {
                Image(systemName: card.generated ? "gift.fill" : "star.fill")
                    .font(.system(size: height * 0.47)).foregroundStyle(Color.brass)
            }
        }
        .frame(width: height * 0.83, height: height * 0.83)
        .background(Color.ink.opacity(0.91))
        .overlay(Rectangle().strokeBorder(Color.mist.opacity(0.6), lineWidth: 0.8))
    }

    var body: some View {
        HStack(spacing: width * 0.034) {
            Text(card.cost.map(String.init) ?? "?")
                .foregroundStyle(Color.ink)
                .font(.system(size: height * 0.6, weight: .semibold))
                .frame(width: width * 30 / 227, height: height)
                .background(card.costChange == 0 ? tint : (card.costChange < 0 ? Color.jade : .red))
            Text(card.name).font(.system(size: min(14, height * 0.59), weight: .medium))
                .foregroundStyle(card.unselected ? Color.mist : Color.parchment).lineLimit(1).minimumScaleFactor(0.69)
                .shadow(color: .black, radius: 1.5, y: 1)
            Spacer(minLength: 0)
            if let origin = card.origin {
                let generated = origin.hasSuffix(L("生成", "Created")) || origin.contains(L("起手币", "Coin"))
                Text(origin).font(.system(size: height * 0.48, weight: .semibold))
                    .foregroundStyle(card.unselected ? Color.mist : (generated ? Color.brass : Color.jade))
                    .lineLimit(1).minimumScaleFactor(0.69)
                    .padding(.horizontal, 4).frame(height: height * 0.84)
                    .background(Color.ink.opacity(0.92)).fixedSize(horizontal: !L10n.isEnglish, vertical: true)
            }
            if card.count > 1 || (card.origin == nil && (card.rarity == "LEGENDARY" || card.generated)) {
                badge.padding(.trailing, 1)
            }
            if let options = card.options {
                let expanded = expandedDiscovery == options.index
                let label = expanded ? L("收起未选牌", "Hide other options") : L("查看 \(options.cards.count) 张未选牌", "Show other options (\(options.cards.count))")
                Button { action(.discovery(options.index)) } label: {
                    HStack(spacing: 1) {
                        Text(String(options.cards.count))
                        Image(systemName: expanded ? "chevron.up" : "chevron.down").imageScale(.small)
                    }
                    .font(.system(size: min(height * 0.52, 11), weight: .semibold))
                    .frame(width: PanelLayout.rowButtonWidth, height: height)
                    .background(Color.jade.opacity(expanded ? 0.22 : 0.1)).contentShape(Rectangle())
                }.buttonStyle(.plain).foregroundStyle(Color.jade).background(Color.ink.opacity(0.95))
                    .help(label).accessibilityLabel(label)
            }
        }
        .frame(width: width, height: height)
        .background(alignment: .trailing) {
            if let tile = Art.tile(card.id) {
                Image(nsImage: tile).resizable().scaledToFill()
                    .frame(width: width * 0.8, height: height, alignment: .trailing).clipped()
                    .mask(LinearGradient(stops: [.init(color: .clear, location: 0),
                                                 .init(color: .white.opacity(0.24), location: 0.39),
                                                 .init(color: .white, location: 0.86)],
                                         startPoint: .leading, endPoint: .trailing))
                    .allowsHitTesting(false)
            }
        }
        .background(LinearGradient(colors: [.black, tint.opacity(0.27)], startPoint: .leading, endPoint: .trailing))
        .overlay(alignment: .leading) {
            if card.unselected { Rectangle().fill(Color.jade).frame(width: 2) }
        }
        .opacity(card.count == 0 ? 0.47 : 1)
        .contentShape(Rectangle()).onHover { hover($0 ? card.id : nil) }
    }
}

private typealias TrackerStateValue<Value> = SwiftUI.State<Value>

struct DeckPanel: View {
    let side: Side
    let friendly: Bool
    let width: CGFloat
    let limit: CGFloat
    var graveyard = false
    var inlineTurns = false
    var state = PanelState()
    var action: (PanelCommand) -> Void = { _ in }
    var hover: (String?) -> Void = { _ in }
    var handHover: (HandDetail?) -> Void = { _ in }
    var focus: String?
    @TrackerStateValue private var inlineFocus: String?

    var layout: PanelLayout {
        PanelLayout(side: side, friendly: friendly, width: width, limit: limit, graveyard: graveyard,
                    inline: inlineTurns, state: state)
    }

    private func icon(_ symbol: String, _ label: String, _ command: PanelCommand, _ size: CGFloat) -> some View {
        Button { action(command) } label: {
            Image(systemName: symbol).frame(width: size, height: size).contentShape(Rectangle())
        }.buttonStyle(.plain).help(label).accessibilityLabel(label)
    }

    private func title(_ plan: PanelLayout) -> some View {
        let bar = plan.bar
        return HStack(spacing: 0) {
            if plan.showsTabs {
                Image(systemName: "circle.grid.3x3.fill").frame(width: bar)
                ForEach(PanelTab.allCases, id: \.self) { tab in
                    let selected = state.tab == tab
                    Button { action(.tab(tab)) } label: {
                        Text(tab.title).fontWeight(.semibold)
                            .foregroundStyle(selected ? Color.jade : Color.mist)
                            .lineLimit(1).minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity).frame(height: bar)
                            .background(Color.jade.opacity(selected ? 0.12 : 0))
                            .overlay(alignment: .bottom) {
                                if selected { Rectangle().fill(Color.jade).frame(height: 2) }
                            }.contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(tab == .history ? L("坟场和发现记录", "Graveyard and Discover history") : L("牌库和手牌", "Deck and hand"))
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            } else {
                let label = friendly ? trackerName : side.playerName ?? L("对手", "Opponent")
                Image(systemName: "circle.grid.3x3.fill").foregroundStyle(Color.mist).padding(.leading, 6)
                Text(state.message ?? label).padding(.leading, 4).lineLimit(1).minimumScaleFactor(0.7)
                    .foregroundStyle(friendly ? Color.mist : Color.parchment).help(label)
                Spacer(minLength: 0)
            }
            if inlineTurns {
                if let attack = side.attack {
                    Image(systemName: "bolt.fill").foregroundStyle(Color.brass)
                    Text(L("场攻 \(attack)", "Attack \(attack)")).padding(.leading, 3).padding(.trailing, 7)
                        .help(L("随从 \(attack - side.heroAttack)  ·  英雄 \(side.heroAttack)", "Minions \(attack - side.heroAttack)  ·  Hero \(side.heroAttack)"))
                }
            } else {
                icon(state.locked ? "lock.fill" : "lock.open", state.locked ? L("解锁", "Unlock") : L("锁定浮窗", "Lock overlay"), .lock, bar)
                icon("gearshape.fill", L("设置", "Settings"), .settings, bar)
                icon(state.minimized ? "plus" : "minus", state.minimized ? L("展开", "Expand") : L("收起", "Collapse"), .minimize, bar)
                icon("xmark", L("隐藏对局浮窗", "Hide overlays"), .hide, bar)
            }
        }
        .font(.system(size: bar * 0.45)).frame(height: bar)
    }

    private func stat(_ icon: String, _ number: Int?, _ label: String, _ bar: CGFloat) -> some View {
        HStack(spacing: 0) {
            Image(systemName: icon).font(.system(size: bar * 0.59, weight: .light)).frame(width: bar)
            Text(number.map(String.init) ?? "–")
                .font(.system(size: bar * 0.53, weight: .bold)).monospacedDigit()
                .frame(width: bar * 0.85, height: bar * 0.75).background(.white.opacity(0.055))
        }
        .frame(width: width * 60 / 227, height: bar)
        .overlay(Rectangle().strokeBorder(Color.mist.opacity(0.48), lineWidth: 0.65))
        .accessibilityElement(children: .ignore).accessibilityLabel("\(label) \(number.map(String.init) ?? L("未知", "Unknown"))")
    }

    private func recap(_ bar: CGFloat) -> some View {
        HStack(spacing: 0) {
            HStack(spacing: 0) {
                let title = friendly ? side.title : L10n.label(side.title)
                Text(friendly && !graveyard ? state.message ?? title : title)
                    .lineLimit(1).minimumScaleFactor(0.75).padding(.leading, 5)
                Spacer(minLength: 0)
                if friendly && side.code != nil {
                    icon("doc.on.doc", L("复制套牌代码", "Copy deck code"), .copy, bar)
                } else if !friendly && !side.arena {
                    if side.code == nil {
                        icon("doc.on.clipboard", L("粘贴对手套牌代码", "Paste opponent’s deck code"), .paste, bar)
                    } else {
                        icon("xmark.circle", L("移除推测牌库", "Clear estimated deck"), .clear, bar)
                    }
                }
            }.frame(height: bar).help(side.subtitle)
                .overlay(Rectangle().strokeBorder(Color.mist.opacity(0.48), lineWidth: 0.65))
            stat("rectangle.on.rectangle.angled", side.hand, L("手牌", "Hand"), bar)
            stat("square.stack.3d.up", side.remaining, L("牌库", "Deck"), bar)
        }.font(.system(size: bar * 0.48))
    }

    private func drawControls(_ odds: DrawOdds, plan: PanelLayout) -> some View {
        let bar = plan.bar
        return HStack(spacing: 0) {
            if let reason = odds.unavailable {
                Text(reason + L(" · 暂不估算", " · No odds")).padding(.leading, 5).foregroundStyle(Color.brass)
                Spacer(minLength: 0)
            } else {
                icon("minus", L("少抽一张", "One fewer draw"), .draws(plan.draws - 1), bar).disabled(plan.draws == 1)
                Text(L("前 \(plan.draws) 抽命中率", plan.draws == 1 ? "Next draw odds" : "Odds in \(plan.draws) draws"))
                    .monospacedDigit().frame(maxWidth: .infinity)
                    .help(L("普通抽牌至少命中一次的概率，合并该牌在各区的副本。无法确定时标注「顺序未知」。", "Chance of drawing at least one copy in normal draws, counting copies throughout the deck. “Unknown order” indicates uncertain draw order."))
                icon("plus", L("多抽一张", "One more draw"), .draws(plan.draws + 1), bar).disabled(plan.draws == odds.total)
            }
            icon("xmark", L("关闭抽牌概率", "Hide draw odds"), .draws(nil), bar)
        }
        .lineLimit(1).minimumScaleFactor(0.75)
        .font(.system(size: bar * 0.44, weight: .semibold))
        .frame(width: width, height: bar).foregroundStyle(Color.jade).background(Color.jade.opacity(0.12))
    }

    private func displayRow(_ card: CardRow, zone: Zone, plan: PanelLayout) -> CardRow {
        guard zone.inDeck, let odds = plan.odds, odds.unavailable == nil else { return card }
        var row = card
        row.origin = odds.label(card.id, draws: plan.draws) ?? L("顺序未知", "Unknown order")
        return row
    }

    private func groupHeader(_ group: PanelGroup, _ plan: PanelLayout) -> some View {
        let bar = plan.bar
        return Button { action(.fold(group.id)) } label: {
            Text(group.title).font(.system(size: bar * 0.49, weight: .medium))
                .foregroundStyle(group.id == .secrets || group.id == .bottom || group.id == .top || group.id == .effects ? Color.brass : (group.id == .choices || group.id == .discoveries ? Color.jade : Color.mist))
                .lineLimit(1).minimumScaleFactor(0.72).padding(.horizontal, bar * 0.85)
                .frame(maxWidth: .infinity).frame(height: bar)
                .overlay(alignment: .trailing) {
                    if !graveyard {
                        Image(systemName: group.folded ? "chevron.up" : "chevron.down")
                            .font(.system(size: bar * 0.38, weight: .light)).padding(.trailing, bar * 0.34)
                    }
                }.contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(graveyard)
        .overlay(alignment: .leading) {
            if group.id == .choices, let id = side.choicePoolID {
                Button { action(.pool(id)) } label: { Image(systemName: "square.grid.2x2") }
                    .buttonStyle(.plain).foregroundStyle(Color.jade).frame(width: bar)
                    .accessibilityLabel(L("查看本次卡池", "View this card pool"))
            } else if plan.odds == nil, side.hasDeck, group.id.inDeck,
                      group.id == plan.groups.first(where: { $0.id.inDeck })?.id {
                icon("percent", L("查看未来 N 抽命中率", "Show odds over the next N draws"), .draws(plan.draws), bar)
                    .foregroundStyle(Color.jade).font(.system(size: bar * 0.45, weight: .semibold))
            }
        }
    }

    private func effect(_ card: CardRow, _ height: CGFloat) -> some View {
        let color: Color = card.origin == L("我方", "You") ? .orange : .jade
        return HStack(spacing: 5) {
            Image(systemName: card.id == Cthun.card ? "eye.fill" : "sparkles")
                .foregroundStyle(Color.brass).frame(width: 15)
            Text(card.name).fontWeight(.semibold).foregroundStyle(Color.parchment)
            Spacer(minLength: 0)
            if card.count > 1 { Text("×\(card.count)").foregroundStyle(Color.brass) }
            Text(card.origin ?? "").monospacedDigit().fontWeight(.bold).foregroundStyle(color).fixedSize()
        }
        .font(.system(size: min(13, height * 0.57))).lineLimit(1).minimumScaleFactor(0.7)
        .padding(.horizontal, 6).frame(width: width, height: height)
        .background(color.opacity(0.11)).onHover { hover($0 && !card.id.isEmpty ? card.id : nil) }
    }

    private func secret(_ hint: SecretHint, _ height: CGFloat) -> some View {
        let name = Text((hint.known ? "✓ " : "") + hint.name)
            .fontWeight(.semibold).foregroundStyle(hint.known ? Color.jade : Color.parchment)
        return Group {
            if L10n.isEnglish {
                VStack(alignment: .leading, spacing: 0) {
                    name
                    Text(hint.trigger)
                }
                .font(.system(size: min(11, height * 0.41)))
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: 5) {
                    name
                    Spacer(minLength: 0)
                    Text(hint.trigger).font(.system(size: min(11, height * 0.58)))
                }
                .font(.system(size: min(13, height * 0.62)))
            }
        }
        .lineLimit(1).minimumScaleFactor(0.68).padding(.horizontal, 6).frame(height: height)
        .background(Color.purple.opacity(0.18)).onHover { hover($0 ? hint.id : nil) }
    }

    private func cardLine(_ card: CardRow, zone: Zone, plan: PanelLayout, height: CGFloat) -> some View {
        let link = (inlineTurns ? inlineFocus : focus).flatMap { side.targets[$0] }
        let inScope = zone.inDeck ? link?.label.hasPrefix("牌库") : (zone == .grave && link?.label.hasPrefix("已死亡") == true)
        let lit = inScope == true && link?.ids.contains(card.id) == true
        return Strip(card: displayRow(card, zone: zone, plan: plan), height: height, width: width, hover: { id in
            if inlineTurns && (id != nil || inlineFocus == card.id) { inlineFocus = id }
            hover(id)
        }, expandedDiscovery: state.expandedDiscovery, action: action)
        .overlay {
            if lit {
                Rectangle().fill(Color.jade.opacity(0.12))
                    .overlay(Rectangle().strokeBorder(Color.jade, lineWidth: 1.5)).allowsHitTesting(false)
            }
        }
    }

    var body: some View {
        let plan = layout
        let gap = min(1, plan.row * 0.06)
        VStack(spacing: 0) {
            if plan.showsTabs { recap(plan.bar) }
            title(plan)
            if !plan.showsTabs && (!state.minimized || graveyard || inlineTurns) { recap(plan.bar) }
            if let odds = plan.odds { drawControls(odds, plan: plan) }
            if let matchup = plan.matchup {
                Text(matchup).font(.system(size: plan.bar * 0.42, weight: .medium)).lineLimit(1).minimumScaleFactor(0.72)
                    .foregroundStyle(Color.brass).frame(width: width, height: plan.bar).background(Color.brass.opacity(0.09))
            }
            if plan.turns {
                HandTurns(cards: side.handDetails, stride: plan.handStride(width: width, count: side.handDetails.count),
                          diameter: min(20, plan.bar * 0.86), hover: handHover).frame(height: plan.turnHeight)
            }
            if let warning = plan.warning {
                Text(warning).font(.system(size: 11)).foregroundStyle(Color.brass)
                    .lineLimit(1).minimumScaleFactor(0.75).frame(height: plan.bar)
            }
            if plan.pages > 1 {
                HStack {
                    icon("chevron.left", L("上一页", "Previous page"), .page((plan.page + plan.pages - 1) % plan.pages), plan.bar)
                    Text("\(plan.page + 1) / \(plan.pages)").monospacedDigit()
                    icon("chevron.right", L("下一页", "Next page"), .page((plan.page + 1) % plan.pages), plan.bar)
                }.font(.system(size: plan.bar * 0.46)).foregroundStyle(Color.brass)
            }
            ForEach(plan.groups) { group in
                groupHeader(group, plan)
                ForEach(group.cards.indices, id: \.self) { index in
                    let card = group.cards[index]
                    if group.id == .effects {
                        effect(card, plan.row - gap).padding(.bottom, gap)
                    } else if group.id == .evidence {
                        Text(card.name).font(.system(size: min(11, plan.row * 0.43))).lineLimit(2).minimumScaleFactor(0.72)
                            .foregroundStyle(Color.mist).padding(.horizontal, 5)
                            .frame(width: width, height: plan.row - gap, alignment: .leading)
                            .background(Color.purple.opacity(0.15)).padding(.bottom, gap)
                    } else {
                        cardLine(card, zone: group.id, plan: plan, height: plan.row - gap).padding(.bottom, gap)
                    }
                }
                ForEach(group.hints.indices, id: \.self) { index in
                    secret(group.hints[index], plan.row - gap).padding(.bottom, gap)
                }
            }
        }
        .foregroundStyle(Color.mist).frame(width: width, height: plan.height, alignment: .top)
        .overlay {
            PoolClickArea { point in
                if let id = plan.handPool(at: point, width: width, cards: side.handDetails) ?? plan.poolSource(at: point.y) {
                    action(.pool(id))
                }
            }
        }
        .background(Color.ink.opacity(0.96))
        .environment(\.colorScheme, .dark)
    }
}
