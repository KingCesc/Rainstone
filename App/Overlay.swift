import SwiftUI

private final class PanelContent<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class OverlayPanel: NSPanel {
    var dragHeader = CGRect.zero
    var moved: ((CGPoint) -> Void)?

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        ignoresMouseEvents = true
        hidesOnDeactivate = false
        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown && dragHeader.contains(event.locationInWindow) {
            performDrag(with: event)
            moved?(CGPoint(x: frame.minX, y: frame.maxY))
        } else {
            super.sendEvent(event)
        }
    }

    func render<V: View>(_ view: V) {
        if let hosting = contentView as? PanelContent<V> {
            hosting.rootView = view
        } else {
            let hosting = PanelContent(rootView: view)
            hosting.sizingOptions = [.intrinsicContentSize]
            contentView = hosting
        }
    }

    func present(_ rect: CGRect) {
        let target = CGRect(x: rect.minX.rounded(), y: rect.minY.rounded(), width: ceil(rect.width), height: ceil(rect.height))
        if frame != target { setFrame(target, display: true) }
        if !isVisible { orderFrontRegardless() }
    }

    func dismiss() {
        if isVisible { orderOut(nil) }
    }
}

final class CardPreview {
    private let panel = OverlayPanel()
    private var lastCard: Card?
    private var lastRelated = [String]()
    private var lastHand: HandDetail?
    private var lastTargets: CardTargets?
    private var showedLinks = false

    func showHand(_ hand: HandDetail?, catalog: Catalog, near rect: CGRect, in bounds: CGRect) {
        show(hand?.sourceID.flatMap { catalog.card(id: $0) }, near: rect, in: bounds,
             friendly: false, hand: hand, catalog: catalog)
    }

    func show(_ card: Card?, near rect: CGRect, in bounds: CGRect, friendly: Bool, related: [String] = [],
              hand: HandDetail? = nil, catalog: Catalog? = nil, targets: CardTargets? = nil) {
        guard let card else { hide(); return }
        let showLinks = catalog != nil && hand == nil
        if lastCard != card || lastRelated != related || lastHand != hand || targets != lastTargets || showedLinks != showLinks {
            let examples = hand?.candidates.prefix(CardTip.exampleCount).compactMap { catalog?.card(id: $0) } ?? []
            let derivatives = showLinks ? catalog?.derivatives[card.id]?.map(\.name) ?? [] : []
            let matches = targets.map { group in
                let names = group.ids.compactMap { catalog?.card(id: $0)?.name }.sorted()
                let label = L10n.poolLabel(group.label)
                return L("\(label)（\(names.count) 种）", "\(label) (\(names.count)) ") + names.joined(separator: L("、", ", "))
            }
            panel.render(CardTip(card: card, related: related, hand: hand, examples: examples,
                                 derivatives: derivatives, matches: matches))
            lastCard = card
            lastRelated = related
            lastHand = hand
            lastTargets = targets
            showedLinks = showLinks
        }
        let size = panel.contentView!.intrinsicContentSize
        let x = friendly ? rect.minX - size.width - 8 : rect.maxX + 8
        let y = NSEvent.mouseLocation.y - size.height / 2
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1)
        panel.present(CGRect(x: max(bounds.minX, min(x, bounds.maxX - size.width)),
                             y: max(bounds.minY, min(y, bounds.maxY - size.height)), width: size.width, height: size.height))
    }

    func hide() { panel.dismiss() }
}

final class Overlay {
    private let panel = OverlayPanel()
    private lazy var hand = OverlayPanel()
    private let tip = CardPreview()
    private let friendly: Bool
    private var lastSide: Side?
    private var lastState: PanelState?
    private var layout: PanelLayout?
    private var showingGraveyard = false
    private var lastFocus: String?
    var state: PanelState
    var action: (PanelCommand) -> Void = { _ in }
    static let inset: CGFloat = 10

    init(friendly: Bool) {
        self.friendly = friendly
        state = friendly ? PanelState() : .opponent
    }

    func reset() {
        hide()
        state = friendly ? PanelState() : .opponent
        lastSide = nil
    }

    func hide() {
        panel.dismiss()
        layout = nil
        tip.hide()
        if !friendly { hand.dismiss() }
    }

    var needsRightClickMonitor: Bool {
        state.needsRightClickMonitor(groups: panel.isVisible ? layout?.groups ?? [] : [],
                                     markers: !friendly && hand.isVisible ? lastSide?.handDetails ?? [] : [])
    }

    func poolSource(at point: CGPoint) -> String? {
        guard !state.locked else { return nil }
        if panel.isVisible, panel.frame.contains(point) { return layout?.poolSource(at: panel.frame.maxY - point.y) }
        return handDetail(at: point, cards: lastSide?.handDetails ?? [])?.poolSource
    }

    func show(side: Side, in bounds: CGRect, graveyard: Bool = false, catalog: Catalog? = nil,
              options: OverlayOptions = OverlayOptions()) {
        let mouse = NSEvent.mouseLocation
        if !friendly {
            hand.alphaValue = options.opacity
            showTurns(options.enabled.contains(.markers) ? side.handDetails : [], in: bounds)
        }
        guard options.enabled.contains(friendly ? .friendly : .opponent) else {
            panel.dismiss()
            layout = nil
            lastSide = side
            lastState = nil
            if !state.locked, let catalog, NSEvent.pressedMouseButtons == 0,
               let detail = handDetail(at: mouse, cards: side.handDetails) {
                tip.showHand(detail, catalog: catalog, near: hand.frame, in: bounds)
            } else { tip.hide() }
            return
        }
        panel.alphaValue = options.opacity
        let width = state.rowSize.panelWidth(in: bounds)
        let top = bounds.maxY - (friendly ? Self.inset : floor(bounds.height * 0.046))
        var view = DeckPanel(side: side, friendly: friendly, width: width,
                             limit: bounds.height * (friendly || graveyard ? 0.93 : 0.85),
                             graveyard: graveyard, state: state, action: action)
        let plan = view.layout
        layout = plan
        let height = ceil(plan.height)
        let x = friendly ? bounds.maxX - Self.inset - width : bounds.minX + Self.inset
        let anchor: OverlayAnchor = friendly ? .friendly : .opponent
        let frame = options.frame(anchor, default: CGRect(x: x, y: top - height, width: width, height: height), in: bounds)
        let dy = frame.maxY.rounded() - mouse.y
        let target = frame.contains(mouse) ? plan.target(at: dy, fromRight: frame.maxX - mouse.x) : .none
        if case .card(let id) = target, !state.locked, side.targets[id] != nil { view.focus = id }
        if lastSide != side || lastState != state || lastFocus != view.focus || panel.frame.size != frame.size || showingGraveyard != graveyard {
            panel.render(view)
            lastSide = side
            lastState = state
            lastFocus = view.focus
            showingGraveyard = graveyard
        }
        panel.present(frame)
        let lockX = width - 4 * plan.bar
        let dragWidth = plan.showsTabs ? plan.bar : lockX
        panel.dragHeader = state.locked ? .zero : CGRect(x: 0, y: height - plan.titleOffset - plan.bar, width: dragWidth, height: plan.bar)
        panel.moved = { [weak self] point in self?.action(.move(anchor, point, bounds)) }

        let onLock = (plan.titleOffset..<(plan.titleOffset + plan.bar)).contains(dy)
            && (lockX..<(lockX + plan.bar)).contains(mouse.x - panel.frame.minX)
        let intercept = target == .control && (!state.locked || onLock)
        if panel.ignoresMouseEvents == intercept { panel.ignoresMouseEvents = !intercept }
        if case .card(let id) = target, !state.locked, NSEvent.pressedMouseButtons == 0 {
            tip.show(side.zombeasts[id] ?? catalog?.card(id: id), near: panel.frame, in: bounds, friendly: friendly, related: side.related[id] ?? [],
                     catalog: options.enabled.contains(.links) ? catalog : nil, targets: side.targets[id])
        } else if !state.locked, NSEvent.pressedMouseButtons == 0, let catalog,
                  let detail = handDetail(at: mouse, cards: side.handDetails) {
            tip.showHand(detail, catalog: catalog, near: hand.frame, in: bounds)
        } else {
            tip.hide()
        }
    }

    private func handDetail(at point: CGPoint, cards: [HandDetail]) -> HandDetail? {
        guard !friendly, hand.isVisible, hand.frame.contains(point) else { return nil }
        let index = Int((point.x - hand.frame.minX) * CGFloat(cards.count) / hand.frame.width)
        return cards.indices.contains(index) ? cards[index] : nil
    }

    private func showTurns(_ cards: [HandDetail], in bounds: CGRect) {
        guard !cards.isEmpty else { hand.dismiss(); return }
        let count = CGFloat(cards.count)
        let diameter = min(30, max(20, floor(bounds.height * 0.025)))
        let spans: [CGFloat] = [0, 0.108, 0.196, 0.268, 0.282, 0.296, 0.304, 0.304, 0.31, 0.316, 0.318, 0.325]
        let span = spans[min(cards.count, spans.count) - 1] * bounds.height
        let spacing = count == 1 ? diameter * 2 : span / (count - 1)
        let width = spacing * count
        let x = bounds.midX - bounds.height * 0.058 + diameter / 2
        let turns = HandTurns(cards: cards, stride: spacing, diameter: diameter, gameHeight: bounds.height)
        let y = bounds.maxY - turns.markerTop - diameter / 2
        let bottom = floor(y - diameter / 2 - 3 - turns.sourceHeight)
        let frame = CGRect(x: x - width / 2, y: bottom, width: ceil(width), height: floor(bounds.maxY - bottom))
        if !hand.isVisible || lastSide?.handDetails != cards || hand.frame.size != frame.size {
            hand.render(turns.padding(.bottom, 3).frame(height: frame.height, alignment: .bottom))
        }
        hand.present(frame)
    }

    static func gameBounds() -> CGRect? {
        guard let front = NSWorkspace.shared.frontmostApplication,
              front.bundleIdentifier == "unity.Blizzard Entertainment.Hearthstone" ||
              front.executableURL?.lastPathComponent == "Hearthstone",
              let screen = NSScreen.screens.first else { return nil }
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements],
                                                 kCGNullWindowID) as? [[String: Any]] ?? []
        for window in windows {
            guard window[kCGWindowOwnerPID as String] as? pid_t == front.processIdentifier,
                  window[kCGWindowLayer as String] as? Int == 0,
                  let rect = window[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: rect), frame.width > 600, frame.height > 400 else { continue }
            let outer = CGRect(x: frame.minX, y: screen.frame.maxY - frame.maxY, width: frame.width, height: frame.height)
            if NSScreen.screens.contains(where: { $0.frame == outer }) { return outer }
            return NSWindow.contentRect(forFrameRect: outer, styleMask: [.titled, .closable, .miniaturizable])
        }
        return NSScreen.main?.visibleFrame
    }
}
