import SwiftUI

struct AttackCounter: View {
    let attack: Int
    let diameter: CGFloat

    var body: some View {
        VStack(spacing: -diameter * 0.05) {
            Image(systemName: "bolt.fill").font(.system(size: diameter * 0.3)).foregroundStyle(Color.brass)
            Text(String(attack)).font(.system(size: diameter * 0.46, weight: .bold, design: .rounded))
                .foregroundStyle(Color.parchment)
        }
        .frame(width: diameter, height: diameter)
        .background(Color.ink.opacity(0.92), in: Circle())
        .overlay(Circle().strokeBorder(Color.mist.opacity(0.58), lineWidth: 1))
        .accessibilityElement(children: .ignore).accessibilityLabel(L("场攻 \(attack)", "Board attack \(attack)"))
    }
}

struct SecretCallout: View {
    let notice: SecretNotice

    var body: some View {
        let row = notice.rowHeight
        let shape = RoundedRectangle(cornerRadius: 8)
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Image(systemName: "questionmark.circle.fill")
                Text(L("奥秘 ×\(notice.count)", "Secrets ×\(notice.count)"))
                Spacer(minLength: 2)
                if notice.candidates > 0 {
                    Text(L("候选 \(notice.candidates)", "\(notice.candidates) possible")).foregroundStyle(Color.parchment)
                } else if !notice.hints.isEmpty {
                    Text(L("已公开", "Revealed")).foregroundStyle(Color.jade)
                }
            }
            .font(.system(size: row * 0.61, weight: .bold)).foregroundStyle(Color.brass)
            .padding(.horizontal, 7).frame(height: row + 3).background(Color.purple.opacity(0.34))
            if notice.hints.isEmpty {
                Text(L("候选待确认", "No candidates yet")).foregroundStyle(Color.mist)
            } else {
                let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: SecretNotice.columns)
                LazyVGrid(columns: columns, alignment: .leading, spacing: 0) {
                    ForEach(notice.hints, id: \.id) { hint in
                        HStack(spacing: 3) {
                            if hint.known {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.jade)
                            } else if let art = Art.tile(hint.id) {
                                Image(nsImage: art).resizable().scaledToFill()
                                    .frame(width: row * 0.76, height: row * 0.76).clipShape(Circle())
                            }
                            Text(hint.name).foregroundStyle(hint.known ? Color.jade : Color.parchment)
                        }.frame(height: row)
                    }
                    if notice.overflow > 0 {
                        Text(L("另 \(notice.overflow) 种", "+\(notice.overflow) more")).foregroundStyle(Color.mist).frame(height: row)
                    }
                }.padding(.horizontal, 6)
            }
        }
        .font(.system(size: row * 0.56, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.68)
        .frame(width: notice.frame.width, height: notice.frame.height, alignment: .top)
        .background(Color.ink.opacity(0.95)).clipShape(shape)
        .overlay(shape.strokeBorder(Color.purple.opacity(0.85)))
    }
}

struct MatchTimer: View, Equatable {
    let friendly: Bool
    let active: Bool
    let seconds: Int
    let turn: Int?
    let detailSeconds: Int?
    let counters: PlayerCounters
    let size: CGSize
    let lineHeight: CGFloat

    private func time(_ seconds: Int) -> String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 3) {
                Text(friendly ? L("我方", "You") : L("对手", "Foe")).fontWeight(.semibold)
                if let mana = counters.mana {
                    Image(systemName: "diamond.fill").imageScale(.small).foregroundStyle(Color.cyan)
                    Text(String(mana)).foregroundStyle(Color.cyan)
                }
                Spacer(minLength: 1)
                Text(time(seconds)).fontWeight(.semibold)
            }
            .foregroundStyle(active ? Color.brass : Color.parchment)
            .frame(height: lineHeight)
            HStack(spacing: 0) {
                Text(turn.map { L("第 \($0) 回合", "Turn \($0)") } ?? L("对局总时长", "Total time"))
                Spacer(minLength: 2)
                if active { Image(systemName: "arrow.down").imageScale(.small) }
                Text(detailSeconds.map(time) ?? "--:--").fontWeight(.bold)
            }
            .foregroundStyle(active ? Color.brass : Color.mist)
            .frame(height: lineHeight)
            if counters.corpses != nil || counters.fatigue != nil {
                HStack {
                    if let corpses = counters.corpses { Text(L("尸体 \(corpses)", "Corpses \(corpses)")).foregroundStyle(Color.jade) }
                    if let damage = counters.nextFatigue { Text(L("下次疲劳 \(damage)", "Fatigue \(damage)")).foregroundStyle(Color.orange) }
                }.frame(height: lineHeight)
            }
        }
        .font(.system(size: lineHeight * 0.72)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
        .padding(.horizontal, 7).frame(width: size.width, height: size.height)
        .background(Color.ink.opacity(0.91), in: RoundedRectangle(cornerRadius: 5))
        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(active ? Color.brass.opacity(0.7) : .clear))
    }
}

struct FrogCallout: View {
    let hint: FrogHint
    let size: CGSize

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 2) {
                Text(L("第 \(hint.index + 1) 张 · \(hint.name)", "#\(hint.index + 1) · \(hint.name)"))
                    .font(.system(size: size.height * 0.24, weight: .bold)).foregroundStyle(Color.brass)
                Text(hint.reason)
                    .font(.system(size: size.height * 0.22, weight: .semibold)).foregroundStyle(Color.parchment)
            }
            .lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 6)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.ink.opacity(0.96), in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Color.brass, lineWidth: 1.5))
            Image(systemName: "arrowtriangle.down.fill").font(.system(size: size.height * 0.17))
                .foregroundStyle(Color.brass)
        }
        .frame(width: size.width, height: size.height)
    }
}

final class Widgets {
    private let secrets = OverlayPanel()
    private var lastSecrets: SecretNotice?
    private let frog = OverlayPanel()
    private var lastFrog: FrogHint?
    private let attacks = [OverlayPanel(), OverlayPanel()]
    private let timers = [OverlayPanel(), OverlayPanel()]
    private let orderPanels = [OverlayPanel(), OverlayPanel()]
    private var lastOrder: [[Int?]] = [[], []]
    var moved: (OverlayAnchor, CGPoint, CGRect) -> Void = { _, _, _ in }
    private var lastTimers: [MatchTimer?] = [nil, nil]
    private var lastAttack: [Int?] = [nil, nil]

    private func showOrder(_ slots: [Int?], index: Int, in bounds: CGRect, opacity: Double) {
        let panel = orderPanels[index]
        guard slots.contains(where: { $0 != nil }) else { panel.dismiss(); return }
        let stride = floor(bounds.height * 0.135)
        let diameter = min(25, max(17, floor(bounds.height * 0.023)))
        let width = stride * CGFloat(slots.count)
        let x = bounds.midX - bounds.height * 0.04 - width / 2
        let y = bounds.midY + bounds.height * (index == 0 ? 0.145 : -0.145)
        let frame = CGRect(x: x, y: y - diameter / 2, width: width, height: diameter)
        if lastOrder[index] != slots || panel.frame.size != frame.size {
            let tint = index == 0 ? Color.brass : Color.jade
            panel.render(HStack(spacing: 0) {
                ForEach(slots.indices, id: \.self) { i in
                    Text(slots[i].map(String.init) ?? "")
                        .font(.system(size: diameter * 0.55, weight: .bold, design: .rounded))
                        .foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.65)
                        .frame(width: diameter, height: diameter)
                        .background(Color.ink.opacity(0.94), in: Circle()).overlay(Circle().strokeBorder(tint))
                        .opacity(slots[i] == nil ? 0 : 1).frame(width: stride)
                }
            })
            lastOrder[index] = slots
        }
        panel.alphaValue = opacity
        panel.present(frame)
    }

    func show(_ board: Board, in bounds: CGRect, panelWidth: CGFloat, at date: Date = Date(), options: OverlayOptions = OverlayOptions(),
              preview: Bool = false) {
        func place(_ panel: OverlayPanel, _ anchor: OverlayAnchor, _ frame: CGRect) {
            let canMove = preview && NSEvent.modifierFlags.contains(.shift)
            panel.ignoresMouseEvents = !canMove
            panel.dragHeader = canMove ? CGRect(origin: .zero, size: frame.size) : .zero
            panel.moved = { [weak self] point in self?.moved(anchor, point, bounds) }
            panel.alphaValue = options.opacity
            panel.present(options.frame(anchor, default: frame, in: bounds))
        }
        if let hint = board.frogHint {
            let frame = hint.frame(in: bounds)
            if hint != lastFrog || frame.size != frog.frame.size {
                frog.render(FrogCallout(hint: hint, size: frame.size))
                lastFrog = hint
            }
            frog.alphaValue = options.opacity
            frog.present(frame)
        } else {
            frog.dismiss()
        }
        let inset = Overlay.inset + panelWidth
        if let notice = SecretNotice(opponent: board.opponent, options: options, in: bounds, leftEdge: bounds.minX + inset) {
            if notice != lastSecrets {
                secrets.render(SecretCallout(notice: notice))
                lastSecrets = notice
            }
            place(secrets, .opponentSecrets, notice.frame)
        } else {
            secrets.dismiss()
        }
        let diameter = min(46, max(33, floor(bounds.height * 0.044)))
        let outer = bounds.maxX - inset - 9
        let lowerAttack = bounds.minY + bounds.height * 0.3
        for (index, side) in [board.opponent, board.friendly].enumerated() {
            showOrder(options.enabled.contains(.entryOrder) ? side.entryOrder : [], index: index, in: bounds, opacity: options.opacity)
            let panel = attacks[index]
            guard options.enabled.contains(.attack), let attack = side.attack else { panel.dismiss(); continue }
            let y = index == 0 ? bounds.maxY - bounds.height * 0.3 : lowerAttack
            let frame = CGRect(x: outer - diameter, y: y - diameter / 2, width: diameter, height: diameter)
            if attack != lastAttack[index] || diameter != panel.frame.width {
                panel.render(AttackCounter(attack: attack, diameter: diameter))
                lastAttack[index] = attack
            }
            place(panel, index == 0 ? .opponentAttack : .friendlyAttack, frame)
        }
        guard options.enabled.contains(.timer), let clock = board.clock else {
            for panel in timers { panel.dismiss() }
            return
        }
        let layout = TimerLayout(in: bounds, rightEdge: outer)
        let times = clock.times(at: date)
        for (index, side) in [board.opponent, board.friendly].enumerated() {
            let friendly = index == 1
            var counters = clock.counters(friendly: friendly)
            let resources = options.enabled.contains(.resources)
            if !resources || !side.deathKnight { counters.corpses = nil }
            if !resources || (side.remaining != 0 && (counters.fatigue ?? 0) <= 0) {
                counters.fatigue = nil
            } else if counters.fatigue == nil { counters.fatigue = 0 }
            let frame = layout.frame(friendly: friendly, extraCounters: counters.corpses != nil || counters.fatigue != nil)
            let showsTurn = (clock.friendlyActive ?? false) == friendly
            let timer = MatchTimer(friendly: friendly, active: clock.friendlyActive == friendly,
                                   seconds: friendly ? times.friendly : times.opponent,
                                   turn: showsTurn ? board.turn : nil,
                                   detailSeconds: showsTurn ? clock.remaining(after: times.current) : times.elapsed,
                                   counters: counters, size: frame.size, lineHeight: layout.lineHeight)
            if lastTimers[index] != timer {
                timers[index].render(timer)
                lastTimers[index] = timer
            }
            place(timers[index], friendly ? .friendlyTimer : .opponentTimer, frame)
        }
    }

    func hide() {
        frog.dismiss()
        secrets.dismiss()
        for panel in attacks + timers + orderPanels { panel.dismiss() }
    }
}
