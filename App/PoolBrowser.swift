import SwiftUI

private typealias BrowserState<Value> = SwiftUI.State<Value>

struct PoolCard: View {
    let card: Card
    let publicPool: Bool
    @BrowserState private var downloaded: NSImage?
    @BrowserState private var hovering = false

    private var summary: some View {
        VStack(spacing: 6) {
            Color.blue.opacity(0.12).frame(height: 58).overlay {
                if let art = Art.tile(card.id) {
                    Image(nsImage: art).resizable().scaledToFill()
                } else {
                    Image(systemName: card.type == "随从" ? "shield.fill" : "sparkles")
                        .font(.title).foregroundStyle(Color.brass.opacity(0.75)).frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }.clipped().overlay(alignment: .topLeading) {
                Text(String(card.cost)).font(.system(size: 16, weight: .bold, design: .rounded))
                    .frame(width: 28, height: 28).background(.blue, in: Circle()).padding(4)
            }
            Text(card.name).font(.system(size: 14, weight: .bold)).foregroundStyle(Color.parchment)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(card.text).font(.system(size: 12)).multilineTextAlignment(.center).minimumScaleFactor(0.8)
                .foregroundStyle(Color.mist).padding(.horizontal, 8)
            Spacer(minLength: 0)
            HStack {
                if let attack = card.attack { Text(String(attack)).foregroundStyle(Color.brass) }
                Spacer()
                Text("\(L10n.label(card.playerClass)) · \(L10n.label(card.type))").font(.caption).foregroundStyle(Color.mist)
                    .lineLimit(1).minimumScaleFactor(0.75)
                Spacer()
                if let health = card.health { Text(String(health)).foregroundStyle(.red) }
            }.font(.headline).padding(.horizontal, 8).padding(.bottom, 7)
        }
        .background(LinearGradient(colors: [Color.indigo.opacity(0.4), Color.ink], startPoint: .top, endPoint: .bottom))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.brass.opacity(0.55)))
        .padding(5)
    }

    var body: some View {
        Color.clear.aspectRatio(0.76, contentMode: .fit)
            .overlay {
                if let image = downloaded ?? Art.face(card.id) {
                    Image(nsImage: image).resizable().scaledToFill()
                } else {
                    summary
                }
            }
            .clipped()
            .scaleEffect(hovering ? 1.04 : 1)
            .background(hovering ? Color.jade.opacity(0.12) : Color.clear, in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(card.cost) \(L("费", "Mana")) \(card.name) \(L10n.label(card.playerClass)) \(L10n.label(card.type)) \(card.text)")
            .task(id: card.id) {
                guard publicPool, let image = await Art.refreshFace(card.id) else { return }
                downloaded = image
            }
    }
}

struct PoolBrowser: View {
    var catalog: Catalog
    var context: PoolContext
    let close: () -> Void
    @BrowserState private var sourceID: String?
    @BrowserState private var bodyID: String?
    @BrowserState private var category = "全部"
    @BrowserState private var search = ""
    @BrowserState private var mana = -1
    @BrowserState private var tab = 0
    @BrowserState private var page = 0
    @BrowserState private var hero = ""
    @BrowserState private var standard: Bool?
    @BrowserState private var enlarged: Card?
    private let pageSize = 24
    private let heroes = Catalog.heroes
    private var source: Card? { sourceID.flatMap { catalog.card(id: $0) } }
    private var assembling: Bool { sourceID.map(catalog.pools.assemble.contains) == true }
    private var live: Bool {
        guard let sourceID else { return false }
        return catalog.pools.dynamic.contains(sourceID) || (context.followup && context.source == sourceID)
    }

    init(catalog: Catalog, context: PoolContext, close: @escaping () -> Void, sourceID: String?) {
        self.catalog = catalog
        self.context = context
        self.close = close
        _sourceID = State(initialValue: sourceID)
    }

    private var settings: PoolContext {
        var selected = context
        if !hero.isEmpty { selected.profession = hero }
        if !heroes.contains(selected.profession ?? "") { selected.profession = nil }
        if let standard { selected.standard = standard }
        return selected
    }

    private var groups: [PoolGroup] {
        if let source {
            return catalog.pools.groups(for: source, context: settings, catalog: catalog, bodyID: bodyID)
        }
        var names = Set<String>()
        let cards = catalog.pools.sources.sorted().compactMap { id -> Card? in
            let type: String
            if catalog.pools.assemble.contains(id) { type = "拼装" }
            else if catalog.pools.dynamic.contains(id) { type = "本局" }
            else { type = catalog.pools.isRandom(id) ? "随机" : "发现" }
            guard category == "全部" || category == type,
                  let card = catalog.card(id: id), names.insert(card.ruleName + card.ruleText).inserted else { return nil }
            return card
        }
        return [PoolGroup(title: "来源卡牌", cards: cards.sorted { ($0.cost, $0.name) < ($1.cost, $1.name) })]
    }

    private func select(_ card: Card?) {
        sourceID = card?.id
        bodyID = nil
        if let card, !catalog.pools.isRandom(card.id), !catalog.pools.classes(card).contains("中立"),
           let first = catalog.pools.classes(card).first, first != "未知" { hero = first }
        else { hero = "" }
        search = ""
        mana = -1
        tab = 0
        page = 0
    }

    private func percent(_ value: Double) -> String {
        value.formatted(.percent.precision(.fractionLength(2)).locale(L10n.locale))
    }

    private func chances(_ odds: PoolOdds) -> some View {
        HStack(spacing: 7) {
            if odds.discovery {
                Image(systemName: "sparkles").foregroundStyle(Color.jade)
                Text(L("每次发现", "Discover"))
                Text(L("\(odds.total) 种中展示 \(odds.draws) 种", "\(odds.draws) of \(odds.total)")).foregroundStyle(Color.jade)
                Text(L("·  指定牌出现 ", "·  Specific card ") + percent(odds.atLeastOne())).foregroundStyle(Color.brass)
            } else {
                Image(systemName: "dice.fill").foregroundStyle(Color.jade)
                Text(L("指定一张牌", "Specific card"))
                Text(L("单次 \(percent(odds.single))", "\(percent(odds.single)) per roll")).foregroundStyle(Color.jade)
                if odds.draws > 1 {
                    Text(L("·  \(odds.draws) 张中至少一次 ", "·  At least once in \(odds.draws) rolls ") + percent(odds.atLeastOne()))
                        .foregroundStyle(Color.brass)
                }
            }
        }.font(.system(size: 13, weight: .semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
    }

    var body: some View {
        let sections = groups
        let pickingBody = sections.count > 1 && tab == 0
        let selected = sections[min(tab, sections.count - 1)]
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let cards = selected.cards.filter { card in
            (mana < 0 || min(card.cost, 7) == mana) &&
            (query.isEmpty || card.name.localizedCaseInsensitiveContains(query) || card.text.localizedCaseInsensitiveContains(query)
                || catalog.pools.classes(card).contains { L10n.label($0).caseInsensitiveCompare(query) == .orderedSame })
        }
        let pages = max(1, (cards.count + pageSize - 1) / pageSize)
        let current = min(page, pages - 1)
        VStack(spacing: 9) {
            HStack {
                if source != nil {
                    Button { select(nil) } label: { Image(systemName: "chevron.left") }.accessibilityLabel(L("全部卡池", "All card pools"))
                }
                Image(systemName: assembling ? "puzzlepiece.extension.fill" : "square.grid.2x2.fill").foregroundStyle(Color.jade)
                Text((context.viewingOpponent ? L("对手参考池 · ", "Opponent’s pool · ") : "") + (source?.name ?? L("查看卡池", "Card pools")))
                    .font(.system(size: 17, weight: .bold)).foregroundStyle(Color.parchment)
                    .lineLimit(1).minimumScaleFactor(0.7)
                Spacer()
                if let source, !live {
                    if catalog.pools.usesProfession(source.id) {
                        Picker(L("职业", "Class"), selection: Binding(get: { settings.profession ?? "" }, set: { hero = $0; page = 0; bodyID = nil })) {
                            if settings.profession == nil { Text(L("全部职业", "All classes")).tag("") }
                            ForEach(heroes, id: \.self) { Text(L10n.label($0)).tag($0) }
                        }.labelsHidden().fixedSize()
                    }
                    if !assembling {
                        Picker(L("模式", "Format"), selection: Binding(get: { settings.standard }, set: { standard = $0; page = 0 })) {
                            Text(L("标准", "Standard")).tag(true)
                            Text(L("狂野", "Wild")).tag(false)
                        }.labelsHidden().fixedSize()
                    }
                }
                Button(action: close) { Image(systemName: "xmark") }.accessibilityLabel(L("关闭卡池", "Close card pool"))
            }.buttonStyle(.plain)
            if let source {
                Text(source.text).font(.system(size: 12)).foregroundStyle(Color.mist)
                    .frame(maxWidth: .infinity, alignment: .leading).lineLimit(3)
                if let odds = selected.odds {
                    chances(odds).padding(.vertical, 7).frame(maxWidth: .infinity)
                        .background(Color.jade.opacity(0.09), in: RoundedRectangle(cornerRadius: 7))
                }
                if context.source == source.id && !context.options.isEmpty {
                    Text(L("当前选项  ", "Current choices  ") + context.options.map { catalog.card(id: $0)?.name ?? $0 }.joined(separator: L("、", ", ")))
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(Color.brass)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if sections.count > 1 {
                    Picker(L("拼装范围", "Assemble"), selection: $tab) {
                        ForEach(sections.indices, id: \.self) { i in
                            Text("\(L10n.poolLabel(sections[i].title))  \(sections[i].cards.count)").tag(i)
                        }
                    }.pickerStyle(.segmented).labelsHidden().onChange(of: tab) { value in
                        if value == 0 { bodyID = nil }
                        page = 0; mana = -1; search = ""
                    }
                    if let bodyID, let card = catalog.card(id: bodyID) {
                        HStack {
                            Text(L("主体  \(card.cost) 费 · \(card.name)", "Base  \(card.cost) Mana · \(card.name)")).foregroundStyle(Color.brass)
                            Spacer()
                            Button(L("全部组件", "All parts")) { self.bodyID = nil; page = 0 }
                        }.font(.system(size: 12))
                    }
                }
            } else {
                Picker(L("卡池类型", "Pool type"), selection: $category) {
                    ForEach(["全部", "发现", "拼装", "随机", "本局"], id: \.self) { Text(L10n.poolLabel($0)).tag($0) }
                }.pickerStyle(.segmented).labelsHidden().onChange(of: category) { _ in page = 0; search = ""; mana = -1 }
            }
            HStack {
                TextField(source == nil ? L("搜索来源牌、职业或关键词", "Search by source card, class or keyword")
                          : L("搜索候选牌名、职业或效果", "Search by card name, class or text"), text: $search)
                    .textFieldStyle(.roundedBorder).onChange(of: search) { _ in page = 0 }
                if !search.isEmpty { Button(L("清除", "Clear")) { search = "" }.buttonStyle(.plain) }
                Picker(L("费用", "Mana cost"), selection: $mana) {
                    Text(L("全部费用", "All costs")).tag(-1)
                    ForEach(0...7, id: \.self) { Text($0 == 7 ? L("7 费以上", "7+ Mana") : L("\($0) 费", "\($0) Mana")).tag($0) }
                }.labelsHidden().frame(width: 104).onChange(of: mana) { _ in page = 0 }
            }
            HStack {
                if let odds = selected.odds, mana >= 0 || !query.isEmpty {
                    let count = odds.discovery ? Set(cards.map(\.ruleName)).count : cards.count
                    let chance = percent(odds.atLeastOne(matching: count))
                    Text(L("筛选 \(count)/\(odds.total) · 至少命中一张 \(chance)", "\(count)/\(odds.total) match · Chance of at least one \(chance)"))
                        .foregroundStyle(Color.brass).lineLimit(1).minimumScaleFactor(0.8)
                } else {
                    Text("\(L10n.poolLabel(selected.title)) · \(L10n.cardCount(cards.count))")
                        .foregroundStyle(Color.jade)
                }
                Spacer()
                Button { page = current - 1 } label: { Image(systemName: "chevron.left") }
                    .disabled(current == 0).accessibilityLabel(L("卡池上一页", "Previous page"))
                Text("\(current + 1) / \(pages)").monospacedDigit().frame(minWidth: 62)
                Button { page = current + 1 } label: { Image(systemName: "chevron.right") }
                    .disabled(current + 1 >= pages).accessibilityLabel(L("卡池下一页", "Next page"))
            }.font(.system(size: 12, weight: .semibold))
            ScrollView {
                if cards.isEmpty {
                    Text(live && selected.cards.isEmpty ? L("当前对局没有符合条件的已知牌", "No known cards match in this game") : L("没有匹配的卡牌", "No matching cards"))
                        .foregroundStyle(Color.mist).padding(.top, 32)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 144), spacing: 9)], spacing: 10) {
                    ForEach(Array(cards.dropFirst(current * pageSize).prefix(pageSize).enumerated()), id: \.offset) { _, card in
                        Button {
                            if source == nil { select(card) }
                            else if pickingBody { bodyID = card.id; tab = 1 }
                            else { enlarged = card }
                        } label: {
                            PoolCard(card: card, publicPool: !live).id(card.id)
                        }.buttonStyle(.plain)
                    }
                }.padding(.vertical, 6)
            }.id(current).id(sourceID).id(tab)
            Group {
                if let odds = selected.odds {
                    if odds.discovery {
                        Text(L("按揭晓前等权、不重复展示估算 · 同名牌计一种 · 实际选项以游戏为准",
                               "Estimates assume equal odds and no repeats by name. Actual choices may vary."))
                    } else {
                        Text(L("按等权、独立、可重复生成估算 · 未计手牌上限 · 仅含已知解锁的星际阵营",
                               "Assumes independent, equally likely rolls. Ignores hand size. Only known unlocked StarCraft factions count."))
                    }
                } else if source == nil {
                    Text(L("选择一张来源牌查看卡池", "Select a source card to see its pool"))
                } else if assembling {
                    Text(pickingBody ? L("点击主体，按费用筛选备选组件", "Choose a base minion to filter parts by cost.")
                         : L("点击卡牌放大 · 实际组合还受效果兼容性限制", "Click to enlarge. Some effects cannot be combined."))
                } else {
                    Text(live ? L("仅列出已知记录，保留重复副本", "Only known cards are shown, including duplicates.")
                         : L("点击卡牌放大 · 本次实际选项以游戏为准", "Click to enlarge. Actual options may vary."))
                }
            }.font(.system(size: 11)).foregroundStyle(Color.mist)
        }
        .padding(14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(LinearGradient(colors: [Color(red: 0.11, green: 0.13, blue: 0.21), Color.ink],
                                   startPoint: .top, endPoint: .bottom))
        .overlay {
            if let enlarged {
                Button { self.enlarged = nil } label: {
                    VStack(spacing: 8) {
                        PoolCard(card: enlarged, publicPool: !live).frame(maxWidth: 290, maxHeight: 390)
                        Text(enlarged.name).font(.title3.bold()).foregroundStyle(Color.parchment)
                        if let odds = selected.odds { chances(odds) }
                        Text(enlarged.text).font(.body).multilineTextAlignment(.center).frame(maxWidth: 460)
                        Text(L("点击返回卡池", "Click to return to the pool")).font(.caption).foregroundStyle(Color.jade)
                    }.padding(18).frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.ink.opacity(0.96)).contentShape(Rectangle())
                }.buttonStyle(.plain).keyboardShortcut(.cancelAction)
            }
        }
        .foregroundStyle(Color.parchment).environment(\.colorScheme, .dark)
    }
}
