import SwiftUI
import AppKit

// MARK: - Desktop Widget Size Layout Metrics

extension DesktopWidgetSize {
    var panelSize: CGSize {
        switch self {
        case .small:  return CGSize(width: 196, height: 196)
        case .medium: return CGSize(width: 344, height: 214)
        case .large:  return CGSize(width: 344, height: 344)
        }
    }
}

// MARK: - First-Mouse NSHostingView for Non-Activating Panel

private final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }
}

// MARK: - Ticket Cutout Shape (True Transparent Semicircular Notches)

private struct TicketNotchShape: Shape {
    let cornerRadius: CGFloat
    let notchYRatio: CGFloat
    let notchRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let cr = min(cornerRadius, min(rect.width, rect.height) / 2)
        let nr = notchRadius
        let ny = rect.minY + rect.height * notchYRatio

        var p = Path()
        // Top-left corner
        p.move(to: CGPoint(x: rect.minX + cr, y: rect.minY))
        // Top edge -> top-right corner
        p.addLine(to: CGPoint(x: rect.maxX - cr, y: rect.minY))
        p.addArc(
            center: CGPoint(x: rect.maxX - cr, y: rect.minY + cr),
            radius: cr,
            startAngle: .degrees(-90),
            endAngle: .degrees(0),
            clockwise: false
        )
        // Right edge down to right notch
        p.addLine(to: CGPoint(x: rect.maxX, y: ny - nr))
        p.addArc(
            center: CGPoint(x: rect.maxX, y: ny),
            radius: nr,
            startAngle: .degrees(-90),
            endAngle: .degrees(90),
            clockwise: true
        )
        // Right edge down to bottom-right corner
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - cr))
        p.addArc(
            center: CGPoint(x: rect.maxX - cr, y: rect.maxY - cr),
            radius: cr,
            startAngle: .degrees(0),
            endAngle: .degrees(90),
            clockwise: false
        )
        // Bottom edge -> bottom-left corner
        p.addLine(to: CGPoint(x: rect.minX + cr, y: rect.maxY))
        p.addArc(
            center: CGPoint(x: rect.minX + cr, y: rect.maxY - cr),
            radius: cr,
            startAngle: .degrees(90),
            endAngle: .degrees(180),
            clockwise: false
        )
        // Left edge up to left notch
        p.addLine(to: CGPoint(x: rect.minX, y: ny + nr))
        p.addArc(
            center: CGPoint(x: rect.minX, y: ny),
            radius: nr,
            startAngle: .degrees(90),
            endAngle: .degrees(-90),
            clockwise: true
        )
        // Left edge up to top-left corner
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + cr))
        p.addArc(
            center: CGPoint(x: rect.minX + cr, y: rect.minY + cr),
            radius: cr,
            startAngle: .degrees(180),
            endAngle: .degrees(270),
            clockwise: false
        )
        p.closeSubpath()
        return p
    }
}

// MARK: - Borderless Transparent Desktop Stack Panel Controller

@MainActor
final class DesktopStackWindowController {
    nonisolated private static let originXKey = "subboard.desktopStack.originX"
    nonisolated private static let originYKey = "subboard.desktopStack.originY"

    private var panel: NSPanel?
    private var moveObserver: NSObjectProtocol?

    func setVisible(_ visible: Bool, viewModel: AppViewModel) {
        if visible {
            show(viewModel: viewModel)
        } else {
            hide()
        }
    }

    func show(viewModel: AppViewModel) {
        let size = viewModel.ledger.settings.desktopWidgetSize
        if let existing = panel {
            resize(to: size)
            setPositionLocked(viewModel.lockDesktopStackPosition)
            existing.orderFront(nil)
            return
        }

        let targetSize = size.panelSize
        let origin = savedOrDefaultOrigin(for: targetSize)
        let rect = NSRect(origin: origin, size: targetSize)

        let newPanel = NSPanel(
            contentRect: rect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        newPanel.isOpaque = false
        newPanel.backgroundColor = .clear
        newPanel.hasShadow = false
        newPanel.isMovableByWindowBackground = !viewModel.lockDesktopStackPosition
        newPanel.isMovable = !viewModel.lockDesktopStackPosition
        newPanel.becomesKeyOnlyIfNeeded = true
        newPanel.hidesOnDeactivate = false
        newPanel.isReleasedWhenClosed = false
        newPanel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        newPanel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)

        let hosting = FirstMouseHostingView(rootView: DesktopStackWidgetView(viewModel: viewModel))
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        newPanel.contentView = hosting

        moveObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didMoveNotification,
            object: newPanel,
            queue: .main
        ) { [weak newPanel] _ in
            MainActor.assumeIsolated {
                guard let frame = newPanel?.frame else { return }
                UserDefaults.standard.set(Double(frame.origin.x), forKey: Self.originXKey)
                UserDefaults.standard.set(Double(frame.origin.y), forKey: Self.originYKey)
            }
        }

        self.panel = newPanel
        newPanel.orderFront(nil)
    }

    func setPositionLocked(_ locked: Bool) {
        panel?.isMovableByWindowBackground = !locked
        panel?.isMovable = !locked
    }

    func hide() {
        if let observer = moveObserver {
            NotificationCenter.default.removeObserver(observer)
            moveObserver = nil
        }
        panel?.orderOut(nil)
        panel?.close()
        panel = nil
    }

    func resize(to size: DesktopWidgetSize) {
        guard let panel else { return }
        let newSize = size.panelSize
        let oldFrame = panel.frame
        guard abs(oldFrame.width - newSize.width) > 0.5 || abs(oldFrame.height - newSize.height) > 0.5 else {
            return
        }
        let newOrigin = CGPoint(
            x: oldFrame.minX,
            y: oldFrame.maxY - newSize.height
        )
        let newFrame = NSRect(origin: newOrigin, size: newSize)
        panel.setFrame(newFrame, display: true, animate: true)
        UserDefaults.standard.set(Double(newOrigin.x), forKey: Self.originXKey)
        UserDefaults.standard.set(Double(newOrigin.y), forKey: Self.originYKey)
    }

    func resetPosition(size: DesktopWidgetSize) {
        UserDefaults.standard.removeObject(forKey: Self.originXKey)
        UserDefaults.standard.removeObject(forKey: Self.originYKey)
        let targetSize = size.panelSize
        let origin = savedOrDefaultOrigin(for: targetSize)
        panel?.setFrame(NSRect(origin: origin, size: targetSize), display: true, animate: true)
    }

    private func savedOrDefaultOrigin(for targetSize: CGSize) -> CGPoint {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: Self.originXKey) != nil,
           defaults.object(forKey: Self.originYKey) != nil {
            let x = defaults.double(forKey: Self.originXKey)
            let y = defaults.double(forKey: Self.originYKey)
            return CGPoint(x: x, y: y)
        }

        let visible = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return CGPoint(
            x: visible.maxX - targetSize.width - 28,
            y: visible.maxY - targetSize.height - 32
        )
    }
}

// MARK: - Scroll-Wheel Catcher (Local Event Monitor Scoped to Panel)

private struct ScrollWheelCatcher: NSViewRepresentable {
    let onStep: (Int) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onStep: onStep)
    }

    func makeNSView(context: Context) -> ScrollAnchorView {
        let view = ScrollAnchorView()
        view.onAttachWindow = { [weak coordinator = context.coordinator] window in
            coordinator?.attach(to: window)
        }
        return view
    }

    func updateNSView(_ nsView: ScrollAnchorView, context: Context) {
        context.coordinator.onStep = onStep
        if let window = nsView.window {
            context.coordinator.attach(to: window)
        }
    }

    static func dismantleNSView(_ nsView: ScrollAnchorView, coordinator: Coordinator) {
        coordinator.detach()
    }

    final class ScrollAnchorView: NSView {
        var onAttachWindow: ((NSWindow?) -> Void)?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            onAttachWindow?(window)
        }

        override func hitTest(_ point: NSPoint) -> NSView? {
            nil
        }
    }

    @MainActor
    final class Coordinator {
        var onStep: (Int) -> Void
        private weak var targetWindow: NSWindow?
        private var monitor: Any?
        private var accumulatedDelta: CGFloat = 0
        private var lastStepTime: TimeInterval = 0

        init(onStep: @escaping (Int) -> Void) {
            self.onStep = onStep
        }

        func attach(to window: NSWindow?) {
            guard targetWindow !== window else { return }
            detach()
            targetWindow = window
            guard window != nil else { return }

            monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
                guard let self, let win = self.targetWindow, event.window === win else {
                    return event
                }
                self.handleScroll(event)
                return event
            }
        }

        func detach() {
            if let monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
            }
            targetWindow = nil
        }

        private func handleScroll(_ event: NSEvent) {
            let now = Date().timeIntervalSinceReferenceDate
            if event.phase == .began || event.phase == .ended || event.phase == .cancelled {
                accumulatedDelta = 0
            }

            let delta = event.scrollingDeltaY
            guard abs(delta) > 0.01 else { return }

            let threshold: CGFloat = event.hasPreciseScrollingDeltas ? 26.0 : 1.0
            let cooldown: TimeInterval = 0.19

            if now - lastStepTime < cooldown {
                return
            }

            accumulatedDelta += delta
            if abs(accumulatedDelta) >= threshold {
                let direction = accumulatedDelta > 0 ? -1 : 1
                accumulatedDelta = 0
                lastStepTime = now
                onStep(direction)
            }
        }
    }
}

// MARK: - Desktop Stack Card Model

private enum DesktopStackCard: Identifiable, Equatable {
    case summary(monthly: Double, yearly: Double, activeCount: Int, currency: String)
    case item(SubscriptionItem)

    var id: String {
        switch self {
        case .summary: return "desktop_summary"
        case .item(let sub): return sub.id
        }
    }
}

// MARK: - Floating Zero-Border Liquid Glass Desktop Widget View (All 3 Curated Themes)

struct DesktopStackWidgetView: View {
    @ObservedObject var viewModel: AppViewModel

    @State private var currentIndex: Int = 0
    @State private var isHovering: Bool = false
    @State private var autoResetTask: Task<Void, Never>? = nil

    private var lang: String { viewModel.lang }
    private var settings: AppSettings { viewModel.ledger.settings }
    private var baseCurrency: String { viewModel.baseCurrency }
    private var widgetSize: DesktopWidgetSize { settings.desktopWidgetSize }
    private var isCompact: Bool { settings.displayMode == .compact }
    private var theme: WidgetTheme { settings.widgetTheme }

    private var deck: [DesktopStackCard] {
        let snap = viewModel.snapshot
        let summaryCard = DesktopStackCard.summary(
            monthly: snap.monthlyTotal,
            yearly: snap.yearlyTotal,
            activeCount: snap.activeItems.count,
            currency: baseCurrency
        )
        let maxItems = widgetSize == .large ? 8 : 6
        let itemCards = snap.widgetItems.prefix(maxItems).map { DesktopStackCard.item($0) }
        switch settings.defaultFrontMode {
        case .total:
            return [summaryCard] + itemCards
        case .nextDue:
            if itemCards.isEmpty {
                return [summaryCard]
            }
            return itemCards + [summaryCard]
        }
    }

    var body: some View {
        let panelSz = widgetSize.panelSize
        let isSmall = widgetSize == .small
        let hPad: CGFloat = isSmall ? 10 : 14
        let topPad: CGFloat = isSmall ? 8 : 10
        let bottomPad: CGFloat = isSmall ? 12 : 16
        let cardPadH: CGFloat = isSmall ? 12 : 16
        let isLightBottomSurface = (theme == .boardingpass)

        ZStack {
            switch theme {
            case .stack:
                stackThemeBody(
                    panelSz: panelSz,
                    hPad: hPad,
                    topPad: topPad,
                    bottomPad: bottomPad
                )
                .transition(.opacity.combined(with: .scale(scale: 0.97)))

            case .dotmatrix:
                dotMatrixThemeBody(
                    panelSz: panelSz,
                    hPad: hPad,
                    topPad: topPad,
                    bottomPad: bottomPad
                )
                .transition(.opacity.combined(with: .scale(scale: 0.97)))

            case .boardingpass:
                boardingPassThemeBody(
                    panelSz: panelSz,
                    hPad: hPad,
                    topPad: topPad,
                    bottomPad: bottomPad
                )
                .transition(.opacity.combined(with: .scale(scale: 0.97)))
            }
        }
        .frame(width: panelSz.width, height: panelSz.height, alignment: .top)
        .background(Color.clear)
        .background(
            ScrollWheelCatcher { delta in
                if theme == .stack || theme == .boardingpass {
                    stepDeck(by: delta)
                }
            }
        )
        .overlay(alignment: .bottomTrailing) {
            HStack(spacing: 6) {
                quickActionButton(
                    symbol: "chart.pie.fill",
                    compact: isSmall,
                    darkInk: isLightBottomSurface
                ) {
                    openMainApp(section: .stats)
                }
                quickActionButton(
                    symbol: "calendar",
                    compact: isSmall,
                    darkInk: isLightBottomSurface
                ) {
                    openMainApp(section: .calendar)
                }
            }
            .padding(.trailing, hPad + cardPadH + (theme == .stack ? 28 : 0))
            .padding(.bottom, bottomPad + (isSmall ? 7 : 9))
        }
        .animation(.spring(response: 0.38, dampingFraction: 0.84), value: theme)
        .onHover { hovering in
            isHovering = hovering
            if hovering {
                autoResetTask?.cancel()
            } else {
                scheduleAutoResetIfNeeded()
            }
        }
        .onChange(of: deck.count) { _, newCount in
            if newCount > 0 && currentIndex >= newCount {
                currentIndex = 0
            }
        }
        .onDisappear {
            autoResetTask?.cancel()
        }
    }

    // MARK: - Theme 1: Liquid Glass 3D Scroll-Wheel Stack

    private func stackThemeBody(
        panelSz: CGSize,
        hPad: CGFloat,
        topPad: CGFloat,
        bottomPad: CGFloat
    ) -> some View {
        let cardWidth = panelSz.width - hPad * 2
        let cards = deck
        let count = max(1, cards.count)
        let safeIndex = ((currentIndex % count) + count) % count
        let maxVisibleBacks = widgetSize == .large ? 4 : 2
        let visibleBackCount = min(maxVisibleBacks, max(0, count - 1))
        let peekStep: CGFloat = {
            switch widgetSize {
            case .small:  return 22
            case .medium: return 26
            case .large:  return 30
            }
        }()
        let backPeekTotal = CGFloat(visibleBackCount) * peekStep
        let cardHeight = max(108, panelSz.height - topPad - bottomPad - backPeekTotal)
        let cornerRadius: CGFloat = widgetSize == .small ? 20 : 24

        return ZStack(alignment: .top) {
            ForEach(Array(cards.enumerated()), id: \.element.id) { idx, card in
                let rel = (idx - safeIndex + count) % count
                let isVisible = rel <= visibleBackCount
                let yOffset: CGFloat = {
                    if rel == 0 {
                        return backPeekTotal
                    } else if rel <= visibleBackCount {
                        return CGFloat(visibleBackCount - rel) * peekStep
                    } else {
                        return -6
                    }
                }()
                let scale: CGFloat = {
                    if rel == 0 { return 1.0 }
                    if rel <= visibleBackCount {
                        return max(0.80, 1.0 - CGFloat(rel) * 0.046)
                    }
                    return 0.78
                }()
                let zOrder: Double = Double(100 - min(rel, 90))
                let opacity: Double = isVisible ? 1.0 : 0.0
                let brightness: Double = {
                    if rel == 0 { return 0.02 }
                    return max(-0.34, -Double(rel) * 0.095)
                }()
                let backTiltDegrees: Double = rel == 0 ? 0 : Double(min(rel, 3)) * 4.5
                let backScrimOpacity: Double = rel == 0 ? 0 : min(0.36, Double(rel) * 0.13)

                cardSurface(
                    card: card,
                    isFront: rel == 0,
                    depth: rel,
                    indexInDeck: idx,
                    totalCount: count,
                    cornerRadius: cornerRadius,
                    scrimOpacity: backScrimOpacity
                )
                .frame(width: cardWidth, height: cardHeight)
                .rotation3DEffect(
                    .degrees(backTiltDegrees),
                    axis: (x: 1, y: 0, z: 0),
                    anchor: .top,
                    perspective: 0.55
                )
                .scaleEffect(scale, anchor: .top)
                .brightness(brightness)
                .offset(y: yOffset)
                .opacity(opacity)
                .zIndex(zOrder)
                .shadow(
                    color: Color.black.opacity(rel == 0 ? 0.46 : 0.24),
                    radius: rel == 0 ? 5 : 4,
                    x: 0,
                    y: rel == 0 ? 2 : 2
                )
                .shadow(
                    color: Color.black.opacity(rel == 0 ? 0.36 : 0.14),
                    radius: rel == 0 ? 18 : 9,
                    x: 0,
                    y: rel == 0 ? 10 : 5
                )
                .shadow(
                    color: Color.black.opacity(rel == 0 ? 0.26 : 0),
                    radius: 7,
                    x: 0,
                    y: -3
                )
                .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .onTapGesture {
                    if rel == 0 {
                        stepDeck(by: 1)
                    } else {
                        jumpToCard(index: idx)
                    }
                }
                .id(card.id)
            }
        }
        .padding(.horizontal, hPad)
        .padding(.top, topPad)
        .padding(.bottom, bottomPad)
    }

    // MARK: - Theme 2: Borderless Liquid Glass Dated Billing Calendar (.dotmatrix)

    private func dotMatrixThemeBody(
        panelSz: CGSize,
        hPad: CGFloat,
        topPad: CGFloat,
        bottomPad: CGFloat
    ) -> some View {
        let isSmall = widgetSize == .small
        let cornerRadius: CGFloat = isSmall ? 20 : 24
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let cardW = panelSz.width - hPad * 2
        let cardH = panelSz.height - topPad - bottomPad

        let snap = viewModel.snapshot
        let now = Date()
        let cal = Calendar.current
        let comps = cal.dateComponents([.year, .month, .day], from: now)
        let year = comps.year ?? 2026
        let month = comps.month ?? 1
        let today = comps.day ?? 1

        let firstOfMonth = cal.date(from: DateComponents(year: year, month: month, day: 1)) ?? now
        let daysInMonth = cal.range(of: .day, in: .month, for: firstOfMonth)?.count ?? 30
        let firstWeekday = cal.component(.weekday, from: firstOfMonth) // 1=Sun..7=Sat
        let leadingBlanks = (firstWeekday + 5) % 7 // Monday-first 0..6

        var billingColorByDay: [Int: Color] = [:]
        for item in snap.activeItems {
            for day in item.billingDatesInMonth(year: year, month: month) {
                if billingColorByDay[day] == nil {
                    billingColorByDay[day] = item.brandAccentColor
                }
            }
        }

        let headers = L10n.weekdayHeaders(lang: lang)

        return ZStack {
            // Deep obsidian translucent Liquid Glass surface with 3D sculpted lighting
            shape.fill(
                LinearGradient(
                    colors: [
                        Color(hex: "#191C26").opacity(0.95),
                        Color(hex: "#12141C").opacity(0.92),
                        Color(hex: "#0B0D12").opacity(0.96)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            shape.fill(
                RadialGradient(
                    colors: [Color.white.opacity(0.20), Color.white.opacity(0.04), Color.clear],
                    center: .topLeading,
                    startRadius: 8,
                    endRadius: max(cardW, cardH) * 0.78
                )
            )
            shape.fill(
                LinearGradient(
                    colors: [Color.clear, Color.clear, Color.black.opacity(0.38)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            Group {
                if isSmall {
                    VStack(spacing: 5) {
                        HStack {
                            Text(L10n.isChinese(lang) ? "\(month)月" : L10n.monthYearTitle(year: year, month: month, lang: lang))
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Spacer()
                            Text(SupportedCurrency.format(snap.monthlyTotal, currency: baseCurrency))
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(Color(hex: "#60A5FA"))
                                .monospacedDigit()
                        }

                        dotMatrixCalendarGrid(
                            headers: headers,
                            leadingBlanks: leadingBlanks,
                            daysInMonth: daysInMonth,
                            today: today,
                            billingColorByDay: billingColorByDay,
                            cellSize: 16,
                            fontSize: 8.5
                        )
                        Spacer(minLength: 18)
                    }
                    .padding(11)
                } else if widgetSize == .medium {
                    HStack(spacing: 10) {
                        // Left ~58%: Aligned 7-column calendar
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(L10n.monthYearTitle(year: year, month: month, lang: lang))
                                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                                Spacer()
                                if !isCompact {
                                    Text("\(billingColorByDay.count)\(L10n.isChinese(lang) ? "日" : "d")")
                                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                                        .foregroundStyle(.white.opacity(0.65))
                                }
                            }

                            dotMatrixCalendarGrid(
                                headers: headers,
                                leadingBlanks: leadingBlanks,
                                daysInMonth: daysInMonth,
                                today: today,
                                billingColorByDay: billingColorByDay,
                                cellSize: 19,
                                fontSize: 9.5
                            )
                            Spacer(minLength: 0)
                        }
                        .frame(maxWidth: .infinity)

                        Rectangle()
                            .fill(Color.white.opacity(0.12))
                            .frame(width: 1)
                            .padding(.vertical, 4)

                        // Right ~42%: Monthly total + upcoming charges
                        VStack(alignment: .leading, spacing: 6) {
                            VStack(alignment: .leading, spacing: 1) {
                                if !isCompact {
                                    Text(L10n.t("total.monthly", lang: lang))
                                        .font(.system(size: 9.5, weight: .medium))
                                        .foregroundStyle(.white.opacity(0.6))
                                }
                                Text(SupportedCurrency.format(snap.monthlyTotal, currency: baseCurrency))
                                    .font(.system(size: 17, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                                    .monospacedDigit()
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                            }

                            VStack(spacing: 5) {
                                ForEach(snap.widgetItems.prefix(3)) { item in
                                    HStack(spacing: 6) {
                                        BrandBadgeView(item: item, size: 17)
                                        if !isCompact {
                                            Text(item.name)
                                                .font(.system(size: 10.5, weight: .medium))
                                                .foregroundStyle(.white.opacity(0.9))
                                                .lineLimit(1)
                                        }
                                        Spacer(minLength: 2)
                                        Text(SupportedCurrency.format(item.price, currency: item.currency))
                                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                            .foregroundStyle(.white.opacity(0.85))
                                            .monospacedDigit()
                                    }
                                }
                            }
                            Spacer(minLength: 24)
                        }
                        .frame(width: 112)
                    }
                    .padding(14)
                } else {
                    // Large: Spacious calendar top + upcoming list bottom
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(L10n.monthYearTitle(year: year, month: month, lang: lang))
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                            Spacer()
                            Text(SupportedCurrency.format(snap.monthlyTotal, currency: baseCurrency) + L10n.cycleShortSuffix(.monthly, lang: lang))
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundStyle(Color(hex: "#60A5FA"))
                                .monospacedDigit()
                        }

                        dotMatrixCalendarGrid(
                            headers: headers,
                            leadingBlanks: leadingBlanks,
                            daysInMonth: daysInMonth,
                            today: today,
                            billingColorByDay: billingColorByDay,
                            cellSize: 22,
                            fontSize: 10.5
                        )

                        Rectangle()
                            .fill(Color.white.opacity(0.12))
                            .frame(height: 1)

                        VStack(spacing: 6) {
                            ForEach(snap.widgetItems.prefix(3)) { item in
                                HStack(spacing: 8) {
                                    BrandBadgeView(item: item, size: 22)
                                    if !isCompact {
                                        Text(item.name)
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(.white)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    Text(L10n.dueBadge(days: item.daysUntilBilling(), lang: lang))
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundStyle(.white.opacity(0.85))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(item.brandAccentColor.opacity(0.32), in: Capsule())
                                    Text(item.formattedOriginalPrice(lang: lang))
                                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                        .foregroundStyle(.white)
                                        .monospacedDigit()
                                }
                            }
                        }
                        Spacer(minLength: 24)
                    }
                    .padding(16)
                }
            }
        }
        .frame(width: cardW, height: cardH)
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(
                LinearGradient(
                    colors: [Color.white.opacity(0.75), Color.white.opacity(0.20), Color.black.opacity(0.45)],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: 1.25
            )
        )
        .shadow(color: Color.black.opacity(0.48), radius: 5, x: 0, y: 2)
        .shadow(color: Color.black.opacity(0.36), radius: 18, x: 0, y: 10)
        .padding(.horizontal, hPad)
        .padding(.top, topPad)
        .padding(.bottom, bottomPad)
    }

    private func dotMatrixCalendarGrid(
        headers: [String],
        leadingBlanks: Int,
        daysInMonth: Int,
        today: Int,
        billingColorByDay: [Int: Color],
        cellSize: CGFloat,
        fontSize: CGFloat
    ) -> some View {
        let cols = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)
        let totalCells = leadingBlanks + daysInMonth

        return VStack(spacing: 3) {
            LazyVGrid(columns: cols, spacing: 2) {
                ForEach(Array(headers.enumerated()), id: \.offset) { _, h in
                    Text(String(h.prefix(1)))
                        .font(.system(size: max(7.5, fontSize - 1.5), weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.45))
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: cols, spacing: 3) {
                ForEach(0..<totalCells, id: \.self) { idx in
                    if idx < leadingBlanks {
                        Color.clear.frame(height: cellSize)
                    } else {
                        let day = idx - leadingBlanks + 1
                        let billingColor = billingColorByDay[day]
                        let isToday = (day == today)

                        ZStack {
                            if let billingColor {
                                Circle()
                                    .fill(billingColor)
                                    .frame(width: cellSize, height: cellSize)
                                    .shadow(color: billingColor.opacity(0.55), radius: 3, x: 0, y: 0)
                            }
                            if isToday {
                                Circle()
                                    .strokeBorder(Color.white, lineWidth: 1.3)
                                    .frame(width: cellSize, height: cellSize)
                            }
                            Text("\(day)")
                                .font(.system(size: fontSize, weight: (billingColor != nil || isToday) ? .bold : .medium, design: .rounded))
                                .foregroundStyle(
                                    billingColor != nil || isToday
                                        ? Color.white
                                        : Color.white.opacity(0.55)
                                )
                                .monospacedDigit()
                        }
                        .frame(maxWidth: .infinity, minHeight: cellSize, maxHeight: cellSize)
                    }
                }
            }
        }
    }

    // MARK: - Theme 3: Borderless Ticket Pass (.boardingpass) — Supports Scroll & Tap Flip

    private func boardingPassThemeBody(
        panelSz: CGSize,
        hPad: CGFloat,
        topPad: CGFloat,
        bottomPad: CGFloat
    ) -> some View {
        let isSmall = widgetSize == .small
        let cornerRadius: CGFloat = isSmall ? 20 : 24
        let cardW = panelSz.width - hPad * 2
        let cardH = panelSz.height - topPad - bottomPad

        let snap = viewModel.snapshot
        let items = snap.widgetItems
        let itemCount = max(1, items.count)
        let safeIdx = ((currentIndex % itemCount) + itemCount) % itemCount
        let activeItem: SubscriptionItem? = items.isEmpty ? nil : items[safeIdx]

        let headerGradient: LinearGradient = activeItem?.cardGradient ?? LinearGradient(
            colors: [Color(hex: "#162038"), Color(hex: "#0A84FF")],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        let notchRatio: CGFloat = isSmall ? 0.34 : (widgetSize == .large ? 0.28 : 0.33)
        let ticketShape = TicketNotchShape(
            cornerRadius: cornerRadius,
            notchYRatio: notchRatio,
            notchRadius: isSmall ? 7 : 9
        )

        let now = Date()
        let comps = Calendar.current.dateComponents([.year, .month], from: now)
        let monthTitle = L10n.monthYearTitle(year: comps.year ?? 2026, month: comps.month ?? 1, lang: lang)

        return ZStack {
            VStack(spacing: 0) {
                // Top Brand-Colored Header (Month + Active Count + Monthly Total — NO "SUB PASS" / "登机牌")
                ZStack {
                    headerGradient
                    LinearGradient(
                        colors: [Color.white.opacity(0.20), Color.clear, Color.black.opacity(0.20)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )

                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(monthTitle)
                                .font(.system(size: isSmall ? 11 : 13, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            if !isCompact && !isSmall {
                                Text("\(snap.activeItems.count) \(L10n.t("total.itemsUnit", lang: lang))")
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.8))
                            }
                        }
                        Spacer()
                        Text(SupportedCurrency.format(snap.monthlyTotal, currency: baseCurrency))
                            .font(.system(size: isSmall ? 14 : 18, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .monospacedDigit()
                            .lineLimit(1)
                    }
                    .padding(.horizontal, isSmall ? 12 : 16)
                }
                .frame(height: cardH * notchRatio)

                // Lower Warm Paper Ticket Body
                ZStack(alignment: .top) {
                    Color(hex: "#FAF8F3")

                    // Dashed perforation line right at the notch seam
                    Path { path in
                        path.move(to: CGPoint(x: 12, y: 0.5))
                        path.addLine(to: CGPoint(x: cardW - 12, y: 0.5))
                    }
                    .stroke(
                        Color(hex: "#1C1B1A").opacity(0.22),
                        style: StrokeStyle(lineWidth: 1, dash: [4, 3])
                    )

                    VStack(alignment: .leading, spacing: isSmall ? 6 : 8) {
                        if let item = activeItem {
                            HStack(spacing: isSmall ? 8 : 11) {
                                BrandBadgeView(item: item, size: isSmall ? 28 : (widgetSize == .large ? 44 : 36))
                                VStack(alignment: .leading, spacing: 2) {
                                    if !isCompact {
                                        Text(item.name)
                                            .font(.system(size: isSmall ? 11.5 : 13.5, weight: .bold))
                                            .foregroundStyle(Color(hex: "#1C1B1A"))
                                            .lineLimit(1)
                                    }
                                    Text(item.formattedOriginalPrice(lang: lang))
                                        .font(.system(size: isSmall ? 15 : (widgetSize == .large ? 22 : 18), weight: .bold, design: .rounded))
                                        .foregroundStyle(Color(hex: "#1C1B1A"))
                                        .monospacedDigit()
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.75)
                                }
                                Spacer(minLength: 4)
                                Text(L10n.dueBadge(days: item.daysUntilBilling(), lang: lang))
                                    .font(.system(size: isSmall ? 9.5 : 10.5, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, isSmall ? 6 : 8)
                                    .padding(.vertical, 3)
                                    .background(item.brandAccentColor, in: Capsule())
                            }

                            if widgetSize == .large && !isCompact {
                                Divider().opacity(0.35)
                                VStack(spacing: 6) {
                                    ForEach(items.prefix(3)) { sub in
                                        HStack(spacing: 8) {
                                            BrandBadgeView(item: sub, size: 18)
                                            Text(sub.name)
                                                .font(.system(size: 11.5, weight: .medium))
                                                .foregroundStyle(Color(hex: "#1C1B1A").opacity(0.85))
                                                .lineLimit(1)
                                            Spacer()
                                            Text(sub.formattedOriginalPrice(lang: lang))
                                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                                .foregroundStyle(Color(hex: "#1C1B1A"))
                                                .monospacedDigit()
                                        }
                                    }
                                }
                            } else if !isCompact && !isSmall, let next = item.nextBilling, !next.isEmpty {
                                Text("\(L10n.t("widget.nextRenewal", lang: lang)) · \(next)")
                                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                    .foregroundStyle(Color(hex: "#1C1B1A").opacity(0.58))
                            }
                        } else {
                            Text(L10n.t("widget.noItems", lang: lang))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Color(hex: "#1C1B1A").opacity(0.6))
                        }

                        Spacer(minLength: 0)

                        // Minimalist barcode strip + index (leaving space on right for overlay buttons)
                        HStack(alignment: .bottom, spacing: 6) {
                            HStack(spacing: 1.8) {
                                let bars: [CGFloat] = isSmall
                                    ? [2, 1, 3, 1, 2, 1.5, 2.5, 1, 2, 1, 3, 1]
                                    : [2, 1, 3, 1, 2, 1.5, 3, 1, 2, 1.5, 2.5, 1, 2, 1, 3, 1.5, 2, 1, 2.5, 1]
                                ForEach(Array(bars.enumerated()), id: \.offset) { _, w in
                                    Rectangle()
                                        .fill(Color(hex: "#1C1B1A").opacity(0.75))
                                        .frame(width: w, height: isSmall ? 12 : 15)
                                }
                            }
                            if items.count > 1 && !isSmall {
                                Text("\(safeIdx + 1)/\(items.count)")
                                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(Color(hex: "#1C1B1A").opacity(0.5))
                            }
                            Spacer()
                            Color.clear.frame(width: isSmall ? 52 : 60, height: 1)
                        }
                    }
                    .padding(.horizontal, isSmall ? 12 : 16)
                    .padding(.top, isSmall ? 10 : 12)
                    .padding(.bottom, isSmall ? 10 : 12)
                }
                .frame(maxHeight: .infinity)
            }
        }
        .frame(width: cardW, height: cardH)
        .clipShape(ticketShape)
        .overlay(
            ticketShape.stroke(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.82),
                        Color.white.opacity(0.26),
                        Color.black.opacity(0.32)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 1.25
            )
        )
        .shadow(color: Color.black.opacity(0.42), radius: 5, x: 0, y: 2)
        .shadow(color: Color.black.opacity(0.30), radius: 18, x: 0, y: 10)
        .contentShape(ticketShape)
        .onTapGesture {
            if items.count > 1 {
                stepDeck(by: 1)
            }
        }
        .padding(.horizontal, hPad)
        .padding(.top, topPad)
        .padding(.bottom, bottomPad)
    }

    // MARK: - Stack Card Visual Surface (3D Light/Dark Gradient + Liquid Glass Rim)

    @ViewBuilder
    private func cardSurface(
        card: DesktopStackCard,
        isFront: Bool,
        depth: Int,
        indexInDeck: Int,
        totalCount: Int,
        cornerRadius: CGFloat,
        scrimOpacity: Double
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        ZStack(alignment: .topLeading) {
            cardGradient(for: card)

            // 1. Studio key-light radial sheen from top-leading for sculpted 3D volume
            RadialGradient(
                colors: [
                    Color.white.opacity(isFront ? 0.34 : 0.14),
                    Color.white.opacity(isFront ? 0.08 : 0.02),
                    Color.clear
                ],
                center: .topLeading,
                startRadius: 6,
                endRadius: 240
            )

            // 2. Top-bright / bottom-dark directional shading
            LinearGradient(
                colors: [
                    Color.white.opacity(isFront ? 0.16 : 0.04),
                    Color.clear,
                    Color.black.opacity(isFront ? 0.38 : 0.48)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            // 3. Ambient occlusion scrim on receding back cards so front card pops
            if scrimOpacity > 0 {
                Color.black.opacity(scrimOpacity)
            }

            switch card {
            case .summary(let monthly, let yearly, let activeCount, let currency):
                summaryCardBody(
                    monthly: monthly,
                    yearly: yearly,
                    activeCount: activeCount,
                    currency: currency,
                    isFront: isFront,
                    index: indexInDeck,
                    total: totalCount
                )
            case .item(let sub):
                itemCardBody(
                    item: sub,
                    isFront: isFront,
                    index: indexInDeck,
                    total: totalCount
                )
            }
        }
        .clipShape(shape)
        .overlay(
            // Crisp 3D bevel rim: luminous top edge fading into dark underside
            shape.strokeBorder(
                LinearGradient(
                    colors: [
                        Color.white.opacity(isFront ? 0.82 : (depth == 1 ? 0.42 : 0.24)),
                        Color.white.opacity(isFront ? 0.22 : 0.08),
                        Color.black.opacity(isFront ? 0.48 : 0.55)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: isFront ? 1.3 : 1.0
            )
        )
        .overlay(
            // Subtle inner top specular highlight line for glass thickness
            shape
                .inset(by: 1.2)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(isFront ? 0.28 : 0.08),
                            Color.clear,
                            Color.clear
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.75
                )
        )
    }

    private func cardGradient(for card: DesktopStackCard) -> LinearGradient {
        switch card {
        case .summary:
            return LinearGradient(
                colors: [Color(hex: "#162038"), Color(hex: "#1F3B73"), Color(hex: "#0A84FF")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .item(let sub):
            return sub.cardGradient
        }
    }

    // MARK: - Summary Card Body

    private func summaryCardBody(
        monthly: Double,
        yearly: Double,
        activeCount: Int,
        currency: String,
        isFront: Bool,
        index: Int,
        total: Int
    ) -> some View {
        let isSmall = widgetSize == .small
        let padH: CGFloat = isSmall ? 12 : 16
        let topInset: CGFloat = isSmall ? 8 : 10

        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: isSmall ? 6 : 8) {
                Image(systemName: "rectangle.stack.fill")
                    .font(.system(size: isSmall ? 10.5 : 12.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: isSmall ? 18 : 22, height: isSmall ? 18 : 22)
                    .background(Color.white.opacity(0.20), in: RoundedRectangle(cornerRadius: 6, style: .continuous))

                if !isCompact {
                    Text(L10n.t("total.summary", lang: lang))
                        .font(.system(size: isSmall ? 11 : 12.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }

                Spacer()

                if !isFront {
                    Text(SupportedCurrency.format(monthly, currency: currency) + (isSmall ? "" : L10n.cycleShortSuffix(.monthly, lang: lang)))
                        .font(.system(size: isSmall ? 10.5 : 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.95))
                        .monospacedDigit()
                } else {
                    Text("\(activeCount)" + (isCompact ? "" : " \(L10n.t("total.itemsUnit", lang: lang))"))
                        .font(.system(size: isSmall ? 10 : 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.92))
                        .padding(.horizontal, isSmall ? 6 : 8)
                        .padding(.vertical, 2.5)
                        .background(Color.white.opacity(0.18), in: Capsule())
                }
            }
            .padding(.horizontal, padH)
            .padding(.top, topInset)

            Spacer(minLength: 4)

            VStack(alignment: .leading, spacing: 2) {
                if !isCompact && !isSmall {
                    Text(L10n.t("total.monthly", lang: lang))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.75))
                }

                Text(SupportedCurrency.format(monthly, currency: currency))
                    .font(.system(size: isSmall ? 24 : (widgetSize == .large ? 34 : 29), weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
            }
            .padding(.horizontal, padH)

            Spacer(minLength: 4)

            HStack(spacing: 6) {
                if !isCompact && !isSmall {
                    Text("\(L10n.t("total.yearly", lang: lang)) \(SupportedCurrency.format(yearly, currency: currency))")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.82))
                        .monospacedDigit()
                        .lineLimit(1)
                }

                Spacer()

                Color.clear
                    .frame(width: isSmall ? 50 : 60, height: 1)
                pageIndicator(index: index, total: total)
            }
            .padding(.horizontal, padH)
            .padding(.bottom, isSmall ? 10 : 12)
        }
    }

    // MARK: - Subscription Item Card Body

    private func itemCardBody(
        item: SubscriptionItem,
        isFront: Bool,
        index: Int,
        total: Int
    ) -> some View {
        let isSmall = widgetSize == .small
        let padH: CGFloat = isSmall ? 12 : 16
        let topInset: CGFloat = isSmall ? 8 : 10
        let days = item.daysUntilBilling()

        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: isSmall ? 6 : 8) {
                BrandBadgeView(item: item, size: isSmall ? 16 : 20)

                if !isCompact {
                    Text(item.name)
                        .font(.system(size: isSmall ? 11 : 12.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }

                Spacer()

                if !isFront {
                    Text(item.formattedOriginalPrice(lang: lang))
                        .font(.system(size: isSmall ? 10 : 11.5, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.95))
                        .monospacedDigit()
                } else {
                    Text(L10n.dueBadge(days: days, lang: lang))
                        .font(.system(size: isSmall ? 9.5 : 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, isSmall ? 6 : 8)
                        .padding(.vertical, 2.5)
                        .background(Color.white.opacity(0.20), in: Capsule())
                }
            }
            .padding(.horizontal, padH)
            .padding(.top, topInset)

            Spacer(minLength: 4)

            HStack(alignment: .center, spacing: isSmall ? 8 : 12) {
                BrandBadgeView(item: item, size: isSmall ? 30 : (widgetSize == .large ? 46 : 38))
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.formattedOriginalPrice(lang: lang))
                        .font(.system(size: isSmall ? 19 : (widgetSize == .large ? 28 : 24), weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)

                    if !isCompact && !isSmall, let next = item.nextBilling, !next.isEmpty {
                        Text("\(L10n.t("widget.nextRenewal", lang: lang)) · \(next)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white.opacity(0.80))
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, padH)

            Spacer(minLength: 4)

            HStack(spacing: 6) {
                if !isCompact && !isSmall {
                    Text(L10n.categoryLabel(item.category, lang: lang))
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.88))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2.5)
                        .background(Color.white.opacity(0.16), in: Capsule())

                    if !item.channel.isEmpty {
                        Text(item.channel)
                            .font(.system(size: 10.5))
                            .foregroundStyle(.white.opacity(0.72))
                            .lineLimit(1)
                    }
                }

                Spacer()

                Color.clear
                    .frame(width: isSmall ? 50 : 60, height: 1)
                pageIndicator(index: index, total: total)
            }
            .padding(.horizontal, padH)
            .padding(.bottom, isSmall ? 10 : 12)
        }
    }

    // MARK: - Top-Level Overlay Quick Action Button

    private func quickActionButton(
        symbol: String,
        compact: Bool = false,
        darkInk: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        let dim: CGFloat = compact ? 22 : 26
        return Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: compact ? 9.5 : 11, weight: .semibold))
                .foregroundStyle(darkInk ? Color(hex: "#1C1B1A") : .white)
                .frame(width: dim, height: dim)
                .background(
                    darkInk ? Color(hex: "#1C1B1A").opacity(0.10) : Color.white.opacity(0.22),
                    in: Circle()
                )
                .overlay(
                    Circle().strokeBorder(
                        darkInk ? Color(hex: "#1C1B1A").opacity(0.22) : Color.white.opacity(0.40),
                        lineWidth: 0.8
                    )
                )
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
    }

    private func pageIndicator(index: Int, total: Int) -> some View {
        Text("\(index + 1)/\(total)")
            .font(.system(size: 10, weight: .semibold, design: .rounded))
            .foregroundStyle(.white.opacity(0.78))
            .monospacedDigit()
    }

    // MARK: - Deck Navigation & Auto-Reset

    private func stepDeck(by delta: Int) {
        let count = theme == .boardingpass ? max(1, viewModel.snapshot.widgetItems.count) : deck.count
        guard count > 1 else { return }
        withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) {
            currentIndex = (currentIndex + delta + count) % count
        }
        if !isHovering {
            scheduleAutoResetIfNeeded()
        }
    }

    private func jumpToCard(index: Int) {
        let count = deck.count
        guard count > 1 else { return }
        withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) {
            currentIndex = index % count
        }
        if !isHovering {
            scheduleAutoResetIfNeeded()
        }
    }

    private func scheduleAutoResetIfNeeded() {
        autoResetTask?.cancel()
        let seconds = settings.autoResetSeconds
        guard seconds > 0, currentIndex != 0 else { return }
        autoResetTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(seconds) * 1_000_000_000)
            guard !Task.isCancelled, !isHovering else { return }
            withAnimation(.spring(response: 0.48, dampingFraction: 0.80)) {
                currentIndex = 0
            }
        }
    }

    private func openMainApp(section: AppSection) {
        viewModel.openMainWindow(section: section)
    }
}
