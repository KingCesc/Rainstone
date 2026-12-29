import SwiftUI

private typealias HistoryState<Value> = SwiftUI.State<Value>

private func replayTime(_ seconds: Int) -> String {
    String(format: "%02d:%02d", seconds / 60, seconds % 60)
}

private extension ReplaySummary {
    var mode: String {
        let formatName = ["FT_WILD": "狂野", "FT_STANDARD": "标准", "FT_TWIST": "幻变"]
        let gameName = ["GT_RANKED": "排位", "GT_FRIENDLY": "好友", "GT_CASUAL": "休闲"]
        return (format.flatMap { formatName[$0] } ?? "") + (gameType.flatMap { gameName[$0] } ?? "对战")
    }

    var colors: (text: Color, row: Color) {
        let resultTint = 0.16
        switch result {
        case "胜利": return (.jade, .green.opacity(resultTint))
        case "失败": return (Color(red: 1, green: 0.57, blue: 0.53), .red.opacity(resultTint))
        default: return (.mist, .white.opacity(0.045))
        }
    }
}

private struct HistoryConditions: View {
    @Binding var filter: ReplayFilter
    let decks: [String]
    let reset: () -> Void
    let close: () -> Void

    private func dateRange(_ days: Int) {
        let today = Calendar.current.startOfDay(for: Date())
        var updated = filter
        updated.start = Calendar.current.date(byAdding: .day, value: 1 - days, to: today)
        updated.end = today
        filter = updated
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("筛选对局").font(.headline)
                Spacer()
                Button("清空筛选", action: reset).buttonStyle(.plain).foregroundStyle(Color.brass)
            }
            HStack {
                Button("全部日期") {
                    var updated = filter
                    updated.start = nil
                    updated.end = nil
                    filter = updated
                }
                Button("今天") { dateRange(1) }
                Button("近 7 天") { dateRange(7) }
                Button("近 30 天") { dateRange(30) }
            }
            if let start = filter.start, let end = filter.end {
                HStack {
                    DatePicker("开始日期", selection: Binding(get: { start }, set: { filter.start = $0 }),
                               in: ...end, displayedComponents: .date)
                    Text("至")
                    DatePicker("结束日期", selection: Binding(get: { end }, set: { filter.end = $0 }),
                               in: start..., displayedComponents: .date)
                }.labelsHidden()
            }
            Divider()
            Form {
                Picker("赛制", selection: $filter.format) {
                    Text("全部赛制").tag("")
                    Text("标准").tag("FT_STANDARD")
                    Text("狂野").tag("FT_WILD")
                    Text("幻变").tag("FT_TWIST")
                }
                Picker("战果", selection: $filter.result) {
                    Text("全部战果").tag("")
                    ForEach(["胜利", "失败", "平局"], id: \.self) { Text($0).tag($0) }
                }
                Picker("我方套牌", selection: $filter.deckName) {
                    Text("全部套牌").tag("")
                    ForEach(decks, id: \.self) { Text($0).tag($0) }
                }
                Picker("对手职业", selection: $filter.profession) {
                    Text("全部职业").tag("")
                    ForEach(Catalog.heroes, id: \.self) { Text($0).tag($0) }
                }
                Picker("我方顺序", selection: $filter.friendlyFirst) {
                    Text("不限").tag(Bool?.none)
                    Text("先手").tag(true as Bool?)
                    Text("后手").tag(false as Bool?)
                }
            }
            HStack {
                Text("对手名与先后手仅匹配有记录的对局").font(.caption).foregroundStyle(Color.mist)
                Spacer()
                Button("完成", action: close).keyboardShortcut(.defaultAction)
            }
        }
        .padding(16).frame(width: 338)
        .foregroundStyle(Color.parchment).background(Color.ink)
        .environment(\.locale, Locale(identifier: "zh_CN"))
    }
}

struct HistoryView: View {
    @ObservedObject var model: HistoryModel
    let catalog: Catalog
    @HistoryState private var filtering = false

    private var filter: Binding<ReplayFilter> {
        Binding(get: { model.filter }, set: model.apply)
    }

    private func profession(_ hero: String?) -> String {
        hero.flatMap { catalog.card(id: $0)?.playerClass } ?? "未知职业"
    }

    private func item(_ match: ReplaySummary) -> some View {
        let deck = match.deckName ?? profession(match.friendlyHero)
        let opponent = match.opponentName ?? "未知对手"
        let order = match.friendlyFirst.map { $0 ? "先手" : "后手" }
        return HStack(spacing: 18) {
            Text(match.result ?? "未知").fontWeight(.bold).foregroundStyle(match.colors.text)
                .padding(.horizontal, 10).padding(.vertical, 5).background(match.colors.text.opacity(0.12), in: Capsule())
            VStack(alignment: .leading, spacing: 5) {
                Text(deck).fontWeight(.semibold).help(deck)
                Text([match.mode, order].compactMap { $0 }.joined(separator: "  ·  "))
                    .font(.caption).foregroundStyle(Color.mist)
            }.frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "arrow.left.arrow.right").foregroundStyle(Color.mist)
            VStack(alignment: .leading, spacing: 5) {
                Text(opponent).fontWeight(.medium).help(opponent)
                Text("对阵\(profession(match.opponentHero))").font(.caption).foregroundStyle(Color.mist)
            }.frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 5) {
                Label(replayTime(match.duration), systemImage: "timer")
                Text("\(match.turns) 回合").font(.caption).foregroundStyle(Color.mist)
            }.monospacedDigit()
            VStack(alignment: .trailing, spacing: 5) {
                Text(match.started, format: .dateTime.hour().minute())
                Text(match.started, format: .dateTime.year().month(.twoDigits).day(.twoDigits))
                    .font(.caption).foregroundStyle(Color.mist)
            }.monospacedDigit()
            Button { model.select(match.id) } label: {
                Label("回放", systemImage: "play.fill")
            }.buttonStyle(.bordered).tint(Color.brass).accessibilityLabel("回放\(deck)对阵\(opponent)")
        }
        .lineLimit(1).padding(.horizontal, 16).padding(.vertical, 11)
        .background(match.colors.row, in: RoundedRectangle(cornerRadius: 8))
    }

    private var list: some View {
        let wins = model.matches.filter { $0.result == "胜利" }.count
        let losses = model.matches.filter { $0.result == "失败" }.count
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Label("对战历史", systemImage: "clock.arrow.circlepath").font(.title2.bold())
                Text("共 \(model.matches.count) 局").foregroundStyle(Color.mist)
                Text("\(wins) 胜").foregroundStyle(Color.jade)
                Text("\(losses) 负").foregroundStyle(Color.mist)
                Spacer()
                if model.hasUnassigned {
                    Button(model.showingUnassigned ? "返回当前账号" : "查看未归属的旧对局") {
                        filtering = false
                        model.toggleUnassigned()
                    }.buttonStyle(.plain).foregroundStyle(Color.brass)
                }
                if model.loading {
                    ProgressView().controlSize(.small)
                } else {
                    Button(action: model.refresh) { Image(systemName: "arrow.clockwise") }
                        .buttonStyle(.plain).help("重新读取日志").accessibilityLabel("刷新历史")
                }
            }
            HStack(spacing: 12) {
                TextField("搜索对手昵称", text: filter.opponent).textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 260)
                Button { filtering.toggle() } label: {
                    Label("筛选", systemImage: model.filter.hasConditions ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                        .foregroundStyle(model.filter.hasConditions ? Color.jade : Color.mist)
                }.buttonStyle(.plain).help("按日期、赛制、胜负、套牌、职业和先后手筛选").accessibilityLabel("筛选对局")
                .popover(isPresented: $filtering) {
                    HistoryConditions(filter: filter, decks: Set(model.scope.compactMap(\.deckName)).filter { !$0.isEmpty }.sorted(),
                                      reset: { model.apply(ReplayFilter()) }, close: { filtering = false })
                }
                if model.filter != ReplayFilter() {
                    Button("清空筛选") { model.apply(ReplayFilter()) }.buttonStyle(.plain).foregroundStyle(Color.brass)
                }
            }
            if let message = model.error {
                Text(message).font(.callout).foregroundStyle(Color.brass)
            }
            if model.matches.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "clock.arrow.circlepath").font(.system(size: 38)).foregroundStyle(Color.brass)
                    if model.loading {
                        Text("正在整理对战日志…")
                    } else if model.filter != ReplayFilter() {
                        Text("没有符合筛选条件的对局")
                    } else {
                        Text("暂无已结束的传统对战")
                        Text("对局结束后自动保存到这台 Mac").font(.callout).foregroundStyle(Color.mist)
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 6) {
                            ForEach(model.matches) { item($0).id($0.id) }
                        }
                    }
                    .onAppear { if let id = model.selected { proxy.scrollTo(id) } }
                }
            }
        }.padding(20)
    }

    var body: some View {
        Group {
            if let replay = model.replay {
                ReplayPlayer(model: model, replay: replay, catalog: catalog).id(replay.summary.id)
            } else {
                list
            }
        }
        .background(LinearGradient(colors: [Color(red: 0.095, green: 0.12, blue: 0.17), .ink],
                                   startPoint: .topLeading, endPoint: .bottomTrailing))
        .foregroundStyle(Color.parchment)
        .environment(\.colorScheme, .dark)
        .environment(\.locale, Locale(identifier: "zh_CN"))
    }
}

private struct ReplayPlayer: View {
    @ObservedObject var model: HistoryModel
    let replay: MatchReplay
    let catalog: Catalog
    @HistoryState private var copied = false
    private var frame: ReplayFrame { replay.frames[model.index] }

    private func name(_ id: String?) -> String {
        id.flatMap { catalog.card(id: $0)?.name } ?? id ?? "未知卡牌"
    }

    private func description(_ index: Int) -> String {
        let entry = replay.frames[index]
        let action = entry.action
        let who = action.friendly.map { $0 ? "我方" : "对手" } ?? ""
        let card = name(action.card)
        switch action.kind {
        case .opening: return "起手换牌"
        case .turn: return "第 \(entry.turn) 回合 · \(who)"
        case .play:
            if action.card == nil, index > 0 {
                let previous = replay.frames[index - 1]
                let secret = action.friendly == true ? entry.friendly.secrets > previous.friendly.secrets
                                                     : entry.opponent.secrets > previous.opponent.secrets
                if secret { return "挂上奥秘" }
            }
            return "打出 " + card + (action.target.map { " → " + name($0) } ?? "")
        case .attack: return card + " → " + name(action.target)
        case .power:
            let power = action.powerName ?? action.card.flatMap { catalog.card(id: $0)?.name } ?? "英雄技能"
            return "使用 " + power + (action.target.map { " → " + name($0) } ?? "")
        case .choice: return action.card == nil ? "选择卡牌" : "选择 · " + card
        case .discover: return "发现 " + card
        case .update: return "场面结算"
        case .end: return "对局结束 · " + (replay.summary.result ?? "结果未知")
        }
    }

    private var title: some View {
        let match = replay.summary
        let mine = match.friendlyHero.flatMap { catalog.card(id: $0)?.playerClass } ?? "我方"
        let profession = match.opponentHero.flatMap { catalog.card(id: $0)?.playerClass } ?? "对手"
        let other = match.opponentName.map { "\($0)（\(profession)）" } ?? profession
        let code = match.deck?.code
        return HStack(spacing: 11) {
            Button(action: model.closeReplay) {
                Label("返回列表", systemImage: "chevron.left")
            }.keyboardShortcut(.cancelAction)
            Text(match.result ?? "未知").fontWeight(.bold).foregroundStyle(match.colors.text)
                .padding(.horizontal, 10).padding(.vertical, 5).background(match.colors.text.opacity(0.12), in: Capsule())
            VStack(alignment: .leading, spacing: 4) {
                Text("\(match.deckName ?? mine)  对阵  \(other)").font(.title3.bold()).lineLimit(1)
                let order = match.friendlyFirst.map { $0 ? "先手" : "后手" }
                Text([match.mode, order, "\(match.turns) 回合", replayTime(match.duration)].compactMap { $0 }.joined(separator: "  ·  "))
                    .font(.caption).foregroundStyle(Color.mist).monospacedDigit().lineLimit(1)
            }
            Spacer(minLength: 0)
            Button {
                guard let code else { return }
                NSPasteboard.general.clearContents()
                copied = NSPasteboard.general.setString(code, forType: .string)
            } label: {
                Label(copied ? "已复制" : "复制套牌", systemImage: copied ? "checkmark" : "doc.on.doc")
            }
            .disabled(code == nil).help(code == nil ? "本局没有记录有效的套牌代码" : "复制本局我方套牌代码")
            .task(id: copied) {
                guard copied else { return }
                try? await Task.sleep(for: .seconds(2))
                if !Task.isCancelled { copied = false }
            }
        }
    }

    private var timeline: some View {
        VStack(spacing: 9) {
            HStack {
                Text("操作记录").font(.headline)
                Spacer()
                Text("\(model.index + 1) / \(replay.frames.count)").font(.caption).foregroundStyle(Color.mist)
            }.padding(.horizontal, 6)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 3) {
                        ForEach(replay.frames.indices, id: \.self) { index in
                            let entry = replay.frames[index]
                            let turn = entry.action.kind == .turn
                            let active = index == model.index
                            Button { model.seek(index) } label: {
                                HStack(spacing: 6) {
                                    Text(replayTime(entry.elapsed)).font(.system(size: 10)).monospacedDigit()
                                        .foregroundStyle(Color.mist)
                                    Circle().fill(entry.action.friendly == false ? Color.brass : Color.jade).frame(width: 5, height: 5)
                                    Text(description(index)).font(.system(size: 11, weight: turn ? .bold : .medium))
                                        .foregroundStyle(turn ? Color.brass : Color.parchment).lineLimit(2)
                                }
                                .padding(7).frame(maxWidth: .infinity, alignment: .leading)
                                .background(active ? Color.jade.opacity(0.18) : Color.white.opacity(turn ? 0.05 : 0),
                                            in: RoundedRectangle(cornerRadius: 5))
                                .contentShape(Rectangle())
                            }.buttonStyle(.plain).id(index)
                        }
                    }
                }
                .onAppear { proxy.scrollTo(model.index, anchor: .center) }
                .onChange(of: model.index) { index in proxy.scrollTo(index, anchor: .center) }
            }
        }.frame(width: 204)
    }

    private func control(_ symbol: String, _ title: String, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).frame(width: 25, height: 28).contentShape(Rectangle())
        }.buttonStyle(.plain).help(title).accessibilityLabel(title).disabled(disabled).opacity(disabled ? 0.28 : 1)
    }

    private var controls: some View {
        let last = replay.frames.count - 1
        let playing = model.playing
        return VStack(spacing: 7) {
            HStack(spacing: 12) {
                Text(replayTime(frame.elapsed))
                Slider(value: Binding(get: { Double(model.index) }, set: { model.seek(Int($0)) }),
                       in: 0...Double(max(1, last)), step: 1)
                    .tint(Color.jade).disabled(last == 0).accessibilityLabel("回放进度")
                Text(replayTime(replay.summary.duration))
            }.font(.caption.monospacedDigit()).foregroundStyle(Color.mist)
            HStack(spacing: 9) {
                Menu {
                    Button("开局") { model.seek(0) }
                    ForEach(replay.turnIndices, id: \.self) { index in
                        Button(description(index)) { model.seek(index) }
                    }
                    Button("结算") { model.seek(last) }
                } label: {
                    let player = frame.friendlyActive.map { $0 ? "我方" : "对手" }
                    Text(player.map { "第 \(frame.turn) 回合 · \($0)" } ?? (model.index == last ? "结算" : "开局"))
                }.menuStyle(.borderlessButton).frame(width: 128)
                Spacer(minLength: 0)
                control("backward.end.fill", "上一回合", disabled: model.index == 0) { model.skipTurn(forward: false) }
                control("backward.frame.fill", "上一步", disabled: model.index == 0) { model.seek(model.index - 1) }
                    .keyboardShortcut(.leftArrow, modifiers: [])
                Button(action: model.toggle) {
                    Image(systemName: playing ? "pause.fill" : (model.index == last ? "arrow.counterclockwise" : "play.fill"))
                        .foregroundStyle(Color.ink).frame(width: 38, height: 38).background(Color.brass, in: Circle())
                }.buttonStyle(.plain).keyboardShortcut(.space, modifiers: []).disabled(last == 0)
                    .accessibilityLabel(playing ? "暂停" : "播放").help("播放或暂停（空格）")
                control("forward.frame.fill", "下一步", disabled: model.index == last) { model.seek(model.index + 1) }
                    .keyboardShortcut(.rightArrow, modifiers: [])
                control("forward.end.fill", "下一回合", disabled: model.index == last) { model.skipTurn(forward: true) }
                Spacer(minLength: 0)
                Button("\(model.speed)×", action: model.changeSpeed).buttonStyle(.bordered)
                    .help("切换播放速度").frame(width: 128, alignment: .trailing)
            }
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            title
            GeometryReader { geometry in
                HStack(spacing: 14) {
                    ReplayBoard(frame: frame, catalog: catalog, opponentOpeningIDs: replay.opponentOpeningIDs,
                                opponentCoinID: replay.opponentCoinID)
                    if geometry.size.width >= 860 { timeline }
                }
            }
            HStack(spacing: 8) {
                if frame.action.kind != .turn, let friendly = frame.action.friendly {
                    Text(friendly ? "我方" : "对手").foregroundStyle(friendly ? Color.jade : Color.brass)
                }
                Text(description(model.index)).fontWeight(.medium).lineLimit(1)
                Spacer()
                Text("第 \(model.index + 1) / \(replay.frames.count) 步").foregroundStyle(Color.mist).font(.caption)
            }
            controls
        }.padding(16)
    }
}
