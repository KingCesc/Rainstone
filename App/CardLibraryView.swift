import SwiftUI

private typealias CardLibraryState<Value> = SwiftUI.State<Value>

struct CardLibraryView: View {
    let catalog: Catalog
    let openPool: (String) -> Void
    @CardLibraryState private var filter = CardFilter()
    @CardLibraryState private var results = [Card]()
    @CardLibraryState private var selected: Card?

    private var header: some View {
        HStack(spacing: 12) {
            Text("卡牌库").font(.title2.bold())
            Text("\(results.count) 张").font(.callout.monospacedDigit()).foregroundStyle(Color.jade)
            Spacer()
            picker("扩展包", $filter.series, catalog.series)
                .labelsHidden().pickerStyle(.menu).fixedSize().help("按扩展包筛选")
            HStack {
                Image(systemName: "magnifyingglass")
                TextField("搜索卡名、效果、种族或 ID", text: $filter.query)
                    .textFieldStyle(.plain)
                if !filter.query.isEmpty {
                    Button { filter.query = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.plain).accessibilityLabel("清空搜索")
                }
            }
            .padding(9).frame(maxWidth: 340).foregroundStyle(Color.mist)
            .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 8))
        }
    }

    private func picker(_ title: String, _ selection: Binding<String>, _ values: [String]) -> some View {
        Picker(title, selection: selection) {
            Text("全部" + title).tag("")
            ForEach(values, id: \.self) { Text($0).tag($0) }
        }
    }

    private var filters: some View {
        HStack(spacing: 8) {
            Picker("范围", selection: $filter.scope) {
                ForEach(CardFilter.Scope.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            picker("职业", $filter.profession, ["中立"] + Catalog.heroes)
            Picker("费用", selection: $filter.cost) {
                Text("全部费用").tag(nil as Int?)
                ForEach(0...CardFilter.topCost, id: \.self) { cost in
                    Text(cost == CardFilter.topCost ? "\(cost) 费及以上" : "\(cost) 费").tag(Optional(cost))
                }
            }
            picker("类型", $filter.type, ["随从", "法术", "武器", "地标", "英雄", "英雄技能"])
            picker("稀有度", $filter.rarity, ["免费", "普通", "稀有", "史诗", "传说", "无稀有度"])
            Button { filter = CardFilter() } label: { Image(systemName: "arrow.counterclockwise") }
                .disabled(filter == CardFilter()).help("重置搜索和筛选").accessibilityLabel("重置搜索和筛选")
        }.labelsHidden().pickerStyle(.menu).controlSize(.small)
    }

    var body: some View {
        VStack(spacing: 14) {
            header
            filters
            if results.isEmpty {
                VStack(spacing: 12) {
                    Text("没有匹配的卡牌").foregroundStyle(Color.mist)
                    Button("重置搜索和筛选") { filter = CardFilter() }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 164), spacing: 12)], spacing: 16) {
                        ForEach(results, id: \.dbf) { card in
                            Button { selected = card } label: {
                                VStack(spacing: 4) {
                                    PoolCard(card: card, publicPool: true)
                                    HStack(spacing: 6) {
                                        Text(card.series).lineLimit(1)
                                        if let related = catalog.derivatives[card.id] {
                                            Label(String(related.count), systemImage: "square.stack")
                                                .foregroundStyle(Color.jade).fixedSize()
                                                .accessibilityLabel("\(related.count) 张衍生牌")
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
    let openPool: (String) -> Void
    let close: () -> Void
    @CardLibraryState private var focused: Card?

    private func variants(_ cards: [Card]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("衍生牌 (\(cards.count))").font(.headline).foregroundStyle(Color.jade)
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
        let classes = catalog.pools.classes(card).joined(separator: " / ")
        let durable = card.type == "武器" || card.type == "地标"
        return ZStack {
            Color.ink.opacity(0.92).onTapGesture(perform: close)
            VStack(spacing: 18) {
                HStack {
                    if focused != nil {
                        Button { focused = nil } label: {
                            Label("返回主卡 · \(primary.name)", systemImage: "chevron.left")
                        }.buttonStyle(.plain).foregroundStyle(Color.brass)
                    }
                    Text(card.series).font(.headline).foregroundStyle(Color.jade)
                    Spacer()
                    Button(action: close) { Image(systemName: "xmark.circle.fill").font(.title2) }
                        .buttonStyle(.plain).keyboardShortcut(.cancelAction).accessibilityLabel("关闭卡牌详情")
                }
                HStack(spacing: 18) {
                    PoolCard(card: card, publicPool: true).frame(maxWidth: 280).id(card.id)
                    VStack(alignment: .leading, spacing: 12) {
                        Text(card.name).font(.title2.bold())
                        Text("\(classes) · \(card.type)" + (card.subtype.isEmpty ? "" : " · \(card.subtype)"))
                            .foregroundStyle(Color.mist)
                        HStack(spacing: 12) {
                            Text("\(card.cost) 费").foregroundStyle(.cyan)
                            if let attack = card.attack { Text("攻击 \(attack)") }
                            if let health = card.health { Text("\(durable ? "耐久" : "生命") \(health)") }
                        }.font(.headline)
                        Divider()
                        if !card.text.isEmpty {
                            Text(card.text).font(.system(size: 15)).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                        }
                        Text(card.rarityName + (card.collectible ? " · 可收集" : " · 不可收集")).foregroundStyle(Color.brass)
                        Text("\(card.id)  ·  DBF \(String(card.dbf))").font(.caption).foregroundStyle(Color.mist)
                        if catalog.pools.supports(card.id) {
                            Button { openPool(card.id) } label: { Label("查看卡池", systemImage: "square.grid.2x2") }
                        }
                        Text("卡图可能为旧版，属性和效果以文字为准。").font(.caption).foregroundStyle(Color.mist)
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
