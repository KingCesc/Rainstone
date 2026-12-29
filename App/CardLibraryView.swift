import SwiftUI

private typealias CardLibraryState<Value> = SwiftUI.State<Value>

struct CardLibraryView: View {
    let catalog: Catalog
    let openPool: ((String) -> Void)?
    @CardLibraryState private var filter = CardFilter()
    @CardLibraryState private var results = [Card]()
    @CardLibraryState private var selected: Card?

    private var header: some View {
        HStack(spacing: 12) {
            Text(L("卡牌库", "Card Library")).font(.title2.bold())
            Text(L10n.cardCount(results.count)).font(.callout.monospacedDigit()).foregroundStyle(Color.jade)
            Spacer()
            picker(L("全部扩展包", "All sets"), $filter.series, catalog.series)
                .labelsHidden().pickerStyle(.menu).fixedSize().help(L("按扩展包筛选", "Filter by set"))
            HStack {
                Image(systemName: "magnifyingglass")
                TextField(L("搜索卡名、效果、种族或 ID", "Search by name, text, minion type or ID"), text: $filter.query)
                    .textFieldStyle(.plain)
                if !filter.query.isEmpty {
                    Button { filter.query = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.plain).accessibilityLabel(L("清空搜索", "Clear search"))
                }
            }
            .padding(9).frame(maxWidth: 340).foregroundStyle(Color.mist)
            .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 8))
        }
    }

    private func picker(_ title: String, _ selection: Binding<String>, _ values: [String]) -> some View {
        Picker(title, selection: selection) {
            Text(title).tag("")
            ForEach(values, id: \.self) { Text(L10n.label($0)).tag($0) }
        }
    }

    private var filters: some View {
        HStack(spacing: 8) {
            Picker(L("范围", "Scope"), selection: $filter.scope) {
                ForEach(CardFilter.Scope.allCases, id: \.self) { Text(L10n.label($0.rawValue)).tag($0) }
            }
            picker(L("全部职业", "All classes"), $filter.profession, ["中立"] + Catalog.heroes)
            Picker(L("费用", "Mana cost"), selection: $filter.cost) {
                Text(L("全部费用", "All costs")).tag(nil as Int?)
                ForEach(0...CardFilter.topCost, id: \.self) { cost in
                    Text(cost == CardFilter.topCost ? L("\(cost) 费及以上", "\(cost)+ Mana") : L("\(cost) 费", "\(cost) Mana")).tag(Optional(cost))
                }
            }
            picker(L("全部类型", "All types"), $filter.type, ["随从", "法术", "武器", "地标", "英雄", "英雄技能"])
            picker(L("全部稀有度", "All rarities"), $filter.rarity, ["免费", "普通", "稀有", "史诗", "传说", "无稀有度"])
            let reset = L("重置搜索和筛选", "Reset search and filters")
            Button { filter = CardFilter() } label: { Image(systemName: "arrow.counterclockwise") }
                .disabled(filter == CardFilter()).help(reset).accessibilityLabel(reset)
        }.labelsHidden().pickerStyle(.menu).controlSize(.small)
    }

    var body: some View {
        VStack(spacing: 14) {
            header
            filters
            if results.isEmpty {
                VStack(spacing: 12) {
                    Text(L("没有匹配的卡牌", "No matching cards")).foregroundStyle(Color.mist)
                    Button(L("重置搜索和筛选", "Reset search and filters")) { filter = CardFilter() }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 164), spacing: 12)], spacing: 16) {
                        ForEach(results, id: \.dbf) { card in
                            Button { selected = card } label: {
                                VStack(spacing: 4) {
                                    PoolCard(card: card, publicPool: true)
                                    HStack(spacing: 6) {
                                        Text(L10n.label(card.series)).lineLimit(1)
                                        if let related = catalog.derivatives[card.id] {
                                            Label(String(related.count), systemImage: "square.stack")
                                                .foregroundStyle(Color.jade).fixedSize()
                                                .accessibilityLabel(L("\(related.count) 张衍生牌", "Related cards (\(related.count))"))
                                        }
                                    }.font(.caption).foregroundStyle(Color.mist)
                                }.contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                    }.padding(.vertical, 5)
                }.id(filter)
            }
        }
        .padding(18)
        .onAppear { results = catalog.libraryCards(matching: filter) }
        .onChange(of: catalog.version) { _ in
            results = catalog.libraryCards(matching: filter)
            selected = selected.flatMap { catalog.card(id: $0.id) }
        }
        .onChange(of: catalog.series) { _ in results = catalog.libraryCards(matching: filter) }
        .onChange(of: filter) { results = catalog.libraryCards(matching: $0) }
        .disabled(selected != nil)
        .overlay {
            if let selected {
                LibraryCardDetail(catalog: catalog, primary: selected, openPool: openPool) { self.selected = nil }
            }
        }
    }
}

struct LibraryCardDetail: View {
    let catalog: Catalog
    let primary: Card
    let openPool: ((String) -> Void)?
    let close: () -> Void
    @CardLibraryState private var focused: Card?

    private func variants(_ cards: [Card]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L("衍生牌 (\(cards.count))", "Related cards (\(cards.count))")).font(.headline).foregroundStyle(Color.jade)
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(cards, id: \.id) { child in
                        Button { focused = child } label: {
                            VStack(spacing: 3) {
                                PoolCard(card: child, publicPool: true)
                                Text(child.name).font(.caption).lineLimit(1).minimumScaleFactor(0.75)
                            }
                            .padding(4).contentShape(Rectangle())
                            .background(focused?.id == child.id ? Color.jade.opacity(0.16) : .clear, in: RoundedRectangle(cornerRadius: 9))
                        }.buttonStyle(.plain)
                    }
                }.padding(.trailing, 8)
            }
        }.frame(width: 252, height: 368)
    }

    var body: some View {
        let card = focused ?? primary
        let children = catalog.derivatives[primary.id] ?? []
        let classes = catalog.pools.classes(card).map(L10n.label).joined(separator: " / ")
        let durable = card.type == "武器" || card.type == "地标"
        return ZStack {
            Color.ink.opacity(0.92).onTapGesture(perform: close)
            VStack(spacing: 18) {
                HStack {
                    if focused != nil {
                        Button { focused = nil } label: {
                            Label(L("返回主卡 · \(primary.name)", "Back to \(primary.name)"), systemImage: "chevron.left")
                        }.buttonStyle(.plain).foregroundStyle(Color.brass)
                    }
                    Text(L10n.label(card.series)).font(.headline).foregroundStyle(Color.jade)
                    Spacer()
                    Button(action: close) { Image(systemName: "xmark.circle.fill").font(.title2) }
                        .buttonStyle(.plain).keyboardShortcut(.cancelAction).accessibilityLabel(L("关闭卡牌详情", "Close card details"))
                }
                HStack(spacing: 18) {
                    PoolCard(card: card, publicPool: true).frame(maxWidth: 280).id(card.id)
                    VStack(alignment: .leading, spacing: 12) {
                        Text(card.name).font(.title2.bold())
                        Text("\(classes) · \(L10n.label(card.type))" + (card.subtype.isEmpty ? "" : " · \(L10n.label(card.subtype))"))
                            .foregroundStyle(Color.mist)
                        HStack(spacing: 12) {
                            Text(L("\(card.cost) 费", "\(card.cost) Mana")).foregroundStyle(.cyan)
                            if let attack = card.attack { Text(L("攻击 \(attack)", "\(attack) Attack")) }
                            if let health = card.health {
                                Text(durable ? L("耐久 \(health)", "\(health) Durability") : L("生命 \(health)", "\(health) Health"))
                            }
                        }.font(.headline)
                        Divider()
                        if !card.text.isEmpty {
                            Text(card.text).font(.system(size: 15)).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                        }
                        Text(L10n.label(card.rarityName) + " · " + L10n.label(card.collectible ? "可收集" : "不可收集"))
                            .foregroundStyle(Color.brass)
                        Text("\(card.id)  ·  DBF \(String(card.dbf))").font(.caption).foregroundStyle(Color.mist)
                        if let openPool, catalog.pools.supports(card.id) {
                            Button { openPool(card.id) } label: { Label(L("查看卡池", "View card pool"), systemImage: "square.grid.2x2") }
                        }
                        Text(L("卡图可能为旧版，属性和效果以文字为准。", "Card images may be outdated. Use the stats and text shown here."))
                            .font(.caption).foregroundStyle(Color.mist)
                    }
                    .textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                    if !children.isEmpty {
                        Divider().frame(height: 368)
                        variants(children)
                    }
                }
            }
            .padding(20).frame(maxWidth: children.isEmpty ? 640 : 940)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))
            .padding(18)
        }
    }
}
