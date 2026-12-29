import SwiftUI

private typealias HistoryState<Value> = SwiftUI.State<Value>

private func replayTime(_ seconds: Int) -> String {
    String(format: "%02d:%02d", seconds / 60, seconds % 60)
}

extension ReplaySummary {
    var resultTitle: String { L10n.label(result ?? "未知") }
}

private extension ReplaySummary {
    var mode: String {
        let formatName = ["FT_WILD": "狂野", "FT_STANDARD": "标准", "FT_TWIST": "幻变"]
        let gameName = ["GT_RANKED": L("排位", "Ranked"), "GT_FRIENDLY": L("好友", "Friendly"), "GT_CASUAL": L("休闲", "Casual")]
        let rules = format.flatMap { formatName[$0] }.map(L10n.label)
        let game = gameType.flatMap { gameName[$0] } ?? L("对战", "Game")
        return [rules, game].compactMap { $0 }.joined(separator: L("", " "))
    }

    var order: String? { friendlyFirst.map { $0 ? L("先手", "First") : L("后手", "Second") } }
    var turnCount: String { L("\(turns) 回合", turns == 1 ? "1 turn" : "\(turns) turns") }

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
                Text(L("筛选对局", "Filter Games")).font(.headline)
                Spacer()
                Button(L("清空筛选", "Clear Filters"), action: reset).buttonStyle(.plain).foregroundStyle(Color.brass)
            }
            HStack {
                Button(L("全部日期", "All Dates")) {
                    var updated = filter
                    updated.start = nil
                    updated.end = nil
                    filter = updated
                }
                Button(L("今天", "Today")) { dateRange(1) }
                Button(L("近 7 天", "Last 7 Days")) { dateRange(7) }
                Button(L("近 30 天", "Last 30 Days")) { dateRange(30) }
            }
            if let start = filter.start, let end = filter.end {
                HStack {
                    DatePicker(L("开始日期", "Start Date"), selection: Binding(get: { start }, set: { filter.start = $0 }),
                               in: ...end, displayedComponents: .date)
                    Text(L("至", "to"))
                    DatePicker(L("结束日期", "End Date"), selection: Binding(get: { end }, set: { filter.end = $0 }),
                               in: start..., displayedComponents: .date)
                }.labelsHidden()
            }
            Divider()
            Form {
                Picker(L("赛制", "Format"), selection: $filter.format) {
                    Text(L("全部赛制", "All Formats")).tag("")
                    Text(L10n.label("标准")).tag("FT_STANDARD")
                    Text(L10n.label("狂野")).tag("FT_WILD")
                    Text(L10n.label("幻变")).tag("FT_TWIST")
                }
                Picker(L("战果", "Result"), selection: $filter.result) {
                    Text(L("全部战果", "All Results")).tag("")
                    ForEach(["胜利", "失败", "平局"], id: \.self) { Text(L10n.label($0)).tag($0) }
                }
                Picker(L("我方套牌", "Your Deck"), selection: $filter.deckName) {
                    Text(L("全部套牌", "All Decks")).tag("")
                    ForEach(decks, id: \.self) { Text($0).tag($0) }
                }
                Picker(L("对手职业", "Opponent Class"), selection: $filter.profession) {
                    Text(L("全部职业", "All Classes")).tag("")
                    ForEach(Catalog.heroes, id: \.self) { Text(L10n.label($0)).tag($0) }
                }
                Picker(L("我方顺序", "Play Order"), selection: $filter.friendlyFirst) {
                    Text(L("不限", "Any")).tag(Bool?.none)
                    Text(L("先手", "First")).tag(true as Bool?)
                    Text(L("后手", "Second")).tag(false as Bool?)
                }
            }
            HStack {
                Text(L("对手名与先后手仅匹配有记录的对局", "Opponent and play order filters skip games with missing data.")).font(.caption).foregroundStyle(Color.mist)
                Spacer()
                Button(L("完成", "Done"), action: close).keyboardShortcut(.defaultAction)
            }
        }
        .padding(16).frame(minWidth: 338)
        .foregroundStyle(Color.parchment).background(Color.ink)
        .environment(\.locale, L10n.locale)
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
        L10n.label(hero.flatMap { catalog.card(id: $0)?.playerClass } ?? "未知职业")
    }

    private func item(_ match: ReplaySummary) -> some View {
        let deck = match.deckName ?? profession(match.friendlyHero)
        let opponent = match.opponentName ?? L("未知对手", "Unknown opponent")
        return HStack(spacing: 18) {
            Text(match.resultTitle).fontWeight(.bold).foregroundStyle(match.colors.text)
                .padding(.horizontal, 10).padding(.vertical, 5).background(match.colors.text.opacity(0.12), in: Capsule())
            VStack(alignment: .leading, spacing: 5) {
                Text(deck).fontWeight(.semibold).help(deck)
                Text([match.mode, match.order].compactMap { $0 }.joined(separator: "  ·  "))
                    .font(.caption).foregroundStyle(Color.mist)
            }.frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "arrow.left.arrow.right").foregroundStyle(Color.mist)
            VStack(alignment: .leading, spacing: 5) {
                Text(opponent).fontWeight(.medium).help(opponent)
                Text(L("对阵\(profession(match.opponentHero))", "vs. \(profession(match.opponentHero))")).font(.caption).foregroundStyle(Color.mist)
            }.frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 5) {
                Label(replayTime(match.duration), systemImage: "timer")
                Text(match.turnCount).font(.caption).foregroundStyle(Color.mist)
            }.monospacedDigit()
            VStack(alignment: .trailing, spacing: 5) {
                Text(match.started, format: .dateTime.hour().minute())
                Text(match.started, format: .dateTime.year().month(.twoDigits).day(.twoDigits))
                    .font(.caption).foregroundStyle(Color.mist)
            }.monospacedDigit()
            Button { model.select(match.id) } label: {
                Label(L("回放", "Replay"), systemImage: "play.fill")
            }.buttonStyle(.bordered).tint(Color.brass).accessibilityLabel(L("回放\(deck)对阵\(opponent)", "Replay \(deck) vs. \(opponent)"))
        }
        .lineLimit(1).padding(.horizontal, 16).padding(.vertical, 11)
        .background(match.colors.row, in: RoundedRectangle(cornerRadius: 8))
    }

    private var list: some View {
        let wins = model.matches.filter { $0.result == "胜利" }.count
        let losses = model.matches.filter { $0.result == "失败" }.count
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Label(L("对战历史", "Match History"), systemImage: "clock.arrow.circlepath").font(.title2.bold())
                Text(L("共 \(model.matches.count) 局", model.matches.count == 1 ? "1 game" : "\(model.matches.count) games")).foregroundStyle(Color.mist)
                Text(L("\(wins) 胜", "\(wins) W")).foregroundStyle(Color.jade)
                Text(L("\(losses) 负", "\(losses) L")).foregroundStyle(Color.mist)
                Spacer()
                if model.hasUnassigned {
                    Button(model.showingUnassigned ? L("返回当前账号", "Back to Current Account") : L("查看未归属的旧对局", "Show Unassigned Games")) {
                        filtering = false
                        model.toggleUnassigned()
                    }.buttonStyle(.plain).foregroundStyle(Color.brass)
                }
                if model.loading {
                    ProgressView().controlSize(.small)
                } else {
                    Button(action: model.refresh) { Image(systemName: "arrow.clockwise") }
                        .buttonStyle(.plain).help(L("重新读取日志", "Reload logs")).accessibilityLabel(L("刷新历史", "Refresh history"))
                }
            }
            HStack(spacing: 12) {
                TextField(L("搜索对手昵称", "Search by opponent"), text: filter.opponent).textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 260)
                Button { filtering.toggle() } label: {
                    Label(L("筛选", "Filters"), systemImage: model.filter.hasConditions ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                        .foregroundStyle(model.filter.hasConditions ? Color.jade : Color.mist)
                }.buttonStyle(.plain).help(L("按日期、赛制、胜负、套牌、职业和先后手筛选", "Filter by date, format, result, deck, class or play order")).accessibilityLabel(L("筛选对局", "Filter Games"))
                .popover(isPresented: $filtering) {
                    HistoryConditions(filter: filter, decks: Set(model.scope.compactMap(\.deckName)).filter { !$0.isEmpty }.sorted(),
                                      reset: { model.apply(ReplayFilter()) }, close: { filtering = false })
                }
                if model.filter != ReplayFilter() {
                    Button(L("清空筛选", "Clear Filters")) { model.apply(ReplayFilter()) }.buttonStyle(.plain).foregroundStyle(Color.brass)
                }
            }
            if let message = model.error {
                Text(message).font(.callout).foregroundStyle(Color.brass)
            }
            if model.matches.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "clock.arrow.circlepath").font(.system(size: 38)).foregroundStyle(Color.brass)
                    if model.loading {
                        Text(L("正在整理对战日志…", "Reading game logs…"))
                    } else if model.filter != ReplayFilter() {
                        Text(L("没有符合筛选条件的对局", "No games match these filters"))
                    } else {
                        Text(L("暂无已结束的传统对战", "No completed Constructed games yet"))
                        Text(L("对局结束后自动保存到这台 Mac", "Completed games are saved automatically on this Mac.")).font(.callout).foregroundStyle(Color.mist)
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
        .environment(\.locale, L10n.locale)
    }
}

private struct ReplayPlayer: View {
    @ObservedObject var model: HistoryModel
    let replay: MatchReplay
    let catalog: Catalog
    @HistoryState private var copied = false
    private var frame: ReplayFrame { replay.frames[model.index] }

    private func name(_ id: String?) -> String {
        id.flatMap { catalog.card(id: $0)?.name } ?? id ?? L("未知卡牌", "Unknown card")
    }

    private func description(_ index: Int) -> String {
        let entry = replay.frames[index]
        let action = entry.action
        let who = action.friendly.map { $0 ? L("我方", "You") : L("对手", "Opponent") } ?? ""
        let card = name(action.card)
        switch action.kind {
        case .opening: return L("起手换牌", "Mulligan")
        case .turn: return L("第 \(entry.turn) 回合 · \(who)", "Turn \(entry.turn) · \(who)")
        case .play:
            if action.card == nil, index > 0 {
                let previous = replay.frames[index - 1]
                let secret = action.friendly == true ? entry.friendly.secrets > previous.friendly.secrets
                                                     : entry.opponent.secrets > previous.opponent.secrets
                if secret { return L("挂上奥秘", "Play a Secret") }
            }
            return L("打出 ", "Play ") + card + (action.target.map { " → " + name($0) } ?? "")
        case .attack: return card + " → " + name(action.target)
        case .power:
            let power = action.card.flatMap { catalog.card(id: $0)?.name } ?? action.powerName ?? L("英雄技能", "Hero Power")
            return L("使用 ", "Use ") + power + (action.target.map { " → " + name($0) } ?? "")
        case .choice: return action.card == nil ? L("选择卡牌", "Choose a card") : L("选择 · ", "Choose · ") + card
        case .discover: return L("发现 ", "Discover ") + card
        case .update: return L("场面结算", "Board update")
        case .end: return L("对局结束 · ", "Game over · ") + (replay.summary.result.map(L10n.label) ?? L("结果未知", "Unknown result"))
        }
    }

    private var title: some View {
        let match = replay.summary
        let mine = match.friendlyHero.flatMap { catalog.card(id: $0)?.playerClass }.map(L10n.label) ?? L("我方", "You")
        let profession = match.opponentHero.flatMap { catalog.card(id: $0)?.playerClass }.map(L10n.label) ?? L("对手", "Opponent")
        let other = match.opponentName.map { L("\($0)（\(profession)）", "\($0) (\(profession))") } ?? profession
        let code = match.deck?.code
        return HStack(spacing: 11) {
            Button(action: model.closeReplay) {
                Label(L("返回列表", "Back to List"), systemImage: "chevron.left")
            }.keyboardShortcut(.cancelAction)
            Text(match.resultTitle).fontWeight(.bold).foregroundStyle(match.colors.text)
                .padding(.horizontal, 10).padding(.vertical, 5).background(match.colors.text.opacity(0.12), in: Capsule())
            VStack(alignment: .leading, spacing: 4) {
                Text(L("\(match.deckName ?? mine)  对阵  \(other)", "\(match.deckName ?? mine)  vs.  \(other)")).font(.title3.bold()).lineLimit(1)
                Text([match.mode, match.order, match.turnCount, replayTime(match.duration)].compactMap { $0 }.joined(separator: "  ·  "))
                    .font(.caption).foregroundStyle(Color.mist).monospacedDigit().lineLimit(1)
            }
            Spacer(minLength: 0)
            Button {
                guard let code else { return }
                NSPasteboard.general.clearContents()
                copied = NSPasteboard.general.setString(code, forType: .string)
            } label: {
                Label(copied ? L("已复制", "Copied") : L("复制套牌", "Copy Deck"), systemImage: copied ? "checkmark" : "doc.on.doc")
            }
            .disabled(code == nil).help(code == nil ? L("本局没有记录有效的套牌代码", "No valid deck code was recorded for this game.") : L("复制本局我方套牌代码", "Copy your deck code for this game"))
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
                Text(L("操作记录", "Action Log")).font(.headline)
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
                    .tint(Color.jade).disabled(last == 0).accessibilityLabel(L("回放进度", "Replay position"))
                Text(replayTime(replay.summary.duration))
            }.font(.caption.monospacedDigit()).foregroundStyle(Color.mist)
            HStack(spacing: 9) {
                Menu {
                    Button(L("开局", "Opening")) { model.seek(0) }
                    ForEach(replay.turnIndices, id: \.self) { index in
                        Button(description(index)) { model.seek(index) }
                    }
                    Button(L("结算", "End")) { model.seek(last) }
                } label: {
                    let player = frame.friendlyActive.map { $0 ? L("我方", "You") : L("对手", "Opponent") }
                    Text(player.map { L("第 \(frame.turn) 回合 · \($0)", "Turn \(frame.turn) · \($0)") } ?? (model.index == last ? L("结算", "End") : L("开局", "Opening")))
                }.menuStyle(.borderlessButton).frame(minWidth: 128).fixedSize()
                Spacer(minLength: 0)
                control("backward.end.fill", L("上一回合", "Previous turn"), disabled: model.index == 0) { model.skipTurn(forward: false) }
                control("backward.frame.fill", L("上一步", "Previous action"), disabled: model.index == 0) { model.seek(model.index - 1) }
                    .keyboardShortcut(.leftArrow, modifiers: [])
                Button(action: model.toggle) {
                    Image(systemName: playing ? "pause.fill" : (model.index == last ? "arrow.counterclockwise" : "play.fill"))
                        .foregroundStyle(Color.ink).frame(width: 38, height: 38).background(Color.brass, in: Circle())
                }.buttonStyle(.plain).keyboardShortcut(.space, modifiers: []).disabled(last == 0)
                    .accessibilityLabel(playing ? L("暂停", "Pause") : L("播放", "Play")).help(L("播放或暂停（空格）", "Play or pause (Space)"))
                control("forward.frame.fill", L("下一步", "Next action"), disabled: model.index == last) { model.seek(model.index + 1) }
                    .keyboardShortcut(.rightArrow, modifiers: [])
                control("forward.end.fill", L("下一回合", "Next turn"), disabled: model.index == last) { model.skipTurn(forward: true) }
                Spacer(minLength: 0)
                Button("\(model.speed)×", action: model.changeSpeed).buttonStyle(.bordered)
                    .help(L("切换播放速度", "Change playback speed")).frame(width: 128, alignment: .trailing)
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
                    Text(friendly ? L("我方", "You") : L("对手", "Opponent")).foregroundStyle(friendly ? Color.jade : Color.brass)
                }
                Text(description(model.index)).fontWeight(.medium).lineLimit(1)
                Spacer()
                Text(L("第 \(model.index + 1) / \(replay.frames.count) 步", "Step \(model.index + 1) of \(replay.frames.count)")).foregroundStyle(Color.mist).font(.caption)
            }
            controls
        }.padding(16)
    }
}
