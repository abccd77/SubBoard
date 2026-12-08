import AppIntents
import Foundation
import SwiftUI
import WidgetKit

// MARK: - Deck & Timeline Entry

enum WidgetCard: Identifiable, Sendable {
    case summary
    case subscription(SubscriptionItem)

    var id: String {
        switch self {
        case .summary: return "summary"
        case .subscription(let item): return item.id
        }
    }
}

struct SubBoardEntry: TimelineEntry, Sendable {
    let date: Date
    let snapshot: SubscriptionSnapshot
    let cardIndex: Int

    var settings: AppSettings { snapshot.settings }
    var lang: String { snapshot.settings.language }
    var baseCurrency: String { snapshot.settings.baseCurrency }

    var deck: [WidgetCard] {
        Self.buildDeck(from: snapshot)
    }

    var normalizedIndex: Int {
        let count = deck.count
        guard count > 0 else { return 0 }
        return ((cardIndex % count) + count) % count
    }

    var topmostStackCard: WidgetCard {
        guard !deck.isEmpty else { return .summary }
        let visibleCount = min(3, deck.count)
        let topDepth = visibleCount - 1
        return deck[(normalizedIndex + topDepth) % deck.count]
    }

    static func buildDeck(from snapshot: SubscriptionSnapshot) -> [WidgetCard] {
        let subCards = snapshot.widgetItems.map { WidgetCard.subscription($0) }
        switch snapshot.settings.defaultFrontMode {
        case .total:
            return [.summary] + subCards
        case .nextDue:
            return subCards.isEmpty ? [.summary] : (subCards + [.summary])
        }
    }
}

// MARK: - Timeline Provider

struct SubBoardProvider: TimelineProvider {
    func placeholder(in context: Context) -> SubBoardEntry {
        let sample = SubscriptionStore.makeSnapshot(from: SubscriptionStore.sampleLedger())
        return SubBoardEntry(date: Date(), snapshot: sample, cardIndex: 0)
    }

    func getSnapshot(in context: Context, completion: @escaping (SubBoardEntry) -> Void) {
        let now = Date()
        let snapshot = SubscriptionStore.loadSnapshot(reference: now)
        let entry = SubBoardEntry(date: now, snapshot: snapshot, cardIndex: 0)
        completion(entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SubBoardEntry>) -> Void) {
        let now = Date()
        let snapshot = SubscriptionStore.loadSnapshot(reference: now)
        let state = SubscriptionStore.loadWidgetFlipState()
        let deck = SubBoardEntry.buildDeck(from: snapshot)
        let autoReset = snapshot.settings.autoResetSeconds

        let effectiveIndex: Int
        if deck.count <= 1 {
            effectiveIndex = 0
        } else if state.currentIndex != 0,
                  autoReset > 0,
                  state.lastFlippedAt > 0,
                  now.timeIntervalSince1970 - state.lastFlippedAt >= Double(autoReset) {
            effectiveIndex = 0
        } else {
            effectiveIndex = ((state.currentIndex % deck.count) + deck.count) % deck.count
        }

        var entries: [SubBoardEntry] = [
            SubBoardEntry(date: now, snapshot: snapshot, cardIndex: effectiveIndex)
        ]

        if effectiveIndex != 0 && autoReset > 0 {
            let elapsed = state.lastFlippedAt > 0
                ? max(0.0, now.timeIntervalSince1970 - state.lastFlippedAt)
                : 0.0
            let remaining = max(1.0, Double(autoReset) - elapsed)
            let resetDate = now.addingTimeInterval(remaining)
            entries.append(SubBoardEntry(date: resetDate, snapshot: snapshot, cardIndex: 0))
        }

        let nextRefresh = now.addingTimeInterval(30 * 60)
        completion(Timeline(entries: entries, policy: .after(nextRefresh)))
    }
}

// MARK: - Entry View Router

struct SubBoardWidgetEntryView: View {
    let entry: SubBoardEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.widgetRenderingMode) private var renderingMode

    private var isVibrant: Bool { renderingMode != .fullColor }

    var body: some View {
        Group {
            switch entry.settings.widgetTheme {
            case .stack:
                StackThemeView(entry: entry, family: family, isVibrant: isVibrant)
            case .dotmatrix:
                DotMatrixThemeView(entry: entry, family: family, isVibrant: isVibrant)
            case .boardingpass:
                BoardingPassThemeView(entry: entry, family: family, isVibrant: isVibrant)
            }
        }
        .clipShape(ContainerRelativeShape())
        .containerBackground(for: .widget) {
            themeContainerBackground
        }
    }

    @ViewBuilder
    private var themeContainerBackground: some View {
        if isVibrant {
            Rectangle().fill(.ultraThinMaterial)
        } else {
            switch entry.settings.widgetTheme {
            case .stack:
                // Stable subtle frosted backdrop — never changes or flashes on card flip
                ZStack {
                    colorScheme == .dark
                        ? Color(hex: "#161922")
                        : Color(hex: "#E5E8F0")
                    Rectangle().fill(.ultraThinMaterial)
                }
            case .dotmatrix:
                colorScheme == .dark
                    ? Color(hex: "#111214")
                    : Color(hex: "#F4F3EE")
            case .boardingpass:
                colorScheme == .dark
                    ? Color(hex: "#1C1D22")
                    : Color(hex: "#FFFFFF")
            }
        }
    }
}

// MARK: - Theme 1: 3D Flipping Card Stack (Top-Down Pull + Specular Bevel)

private struct StackThemeView: View {
    let entry: SubBoardEntry
    let family: WidgetFamily
    let isVibrant: Bool

    private var isCompact: Bool { entry.settings.displayMode == .compact }

    private var deckCards: [WidgetCard] {
        Array(entry.deck.prefix(6))
    }

    private var currentIndex: Int {
        let count = deckCards.count
        guard count > 0 else { return 0 }
        return ((entry.cardIndex % count) + count) % count
    }

    private var visibleSlots: Int {
        min(3, deckCards.count)
    }

    private var peekHeight: CGFloat {
        switch family {
        case .systemSmall: return 26
        case .systemMedium: return 30
        default: return 36
        }
    }

    var body: some View {
        let cards = deckCards
        let count = cards.count
        let backPeekTotal = CGFloat(max(0, visibleSlots - 1)) * peekHeight

        GeometryReader { geo in
            ZStack(alignment: .top) {
                ForEach(Array(cards.enumerated()), id: \.element.id) { idx, card in
                    let rel = count > 0 ? (idx - currentIndex + count) % count : 0
                    let layout = cardLayout(for: rel, backPeekTotal: backPeekTotal)
                    let cardHeight = max(72, geo.size.height - backPeekTotal)

                    Group {
                        if rel == 0 {
                            frontCardContainer(
                                card: card,
                                width: geo.size.width,
                                height: cardHeight
                            )
                            .shadow(
                                color: isVibrant ? Color.black.opacity(0.16) : Color.black.opacity(0.34),
                                radius: 12,
                                x: 0,
                                y: -4
                            )
                        } else {
                            peekingCardView(
                                card: card,
                                rel: rel,
                                width: geo.size.width,
                                height: cardHeight,
                                brightnessDelta: layout.brightness
                            )
                            .shadow(
                                color: rel == 1
                                    ? Color.black.opacity(isVibrant ? 0.12 : 0.26)
                                    : Color.clear,
                                radius: 8,
                                x: 0,
                                y: -3
                            )
                        }
                    }
                    .id(card.id)
                    .scaleEffect(1.0, anchor: .top)
                    .offset(y: layout.yOffset)
                    .opacity(layout.opacity)
                    .zIndex(layout.zIndex)
                    .allowsHitTesting(rel <= 2)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
        }
    }

    private func cardLayout(
        for rel: Int,
        backPeekTotal: CGFloat
    ) -> (yOffset: CGFloat, zIndex: Double, opacity: Double, brightness: Double) {
        switch rel {
        case 0:
            return (backPeekTotal, 100, 1.0, 0.0)
        case 1:
            let y = visibleSlots >= 3 ? peekHeight : 0
            return (y, 90, 1.0, -0.08)
        case 2:
            return (0, 80, 1.0, -0.15)
        default:
            return (0, Double(70 - rel), 0.0, -0.18)
        }
    }

    // MARK: Clickable Peeking Back Card

    @ViewBuilder
    private func peekingCardView(
        card: WidgetCard,
        rel: Int,
        width: CGFloat,
        height: CGFloat,
        brightnessDelta: Double
    ) -> some View {
        let isTopmostVisible = (visibleSlots >= 3 && rel == 2) || (visibleSlots == 2 && rel == 1)
        let topRadius: CGFloat = isTopmostVisible ? 0 : 20
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: topRadius,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: 0,
            topTrailingRadius: topRadius,
            style: .continuous
        )

        ZStack(alignment: .top) {
            cardSurface(for: card, brightnessDelta: brightnessDelta)

            if rel == 2 {
                Button(intent: SelectBackCard2Intent()) {
                    peekingHeaderStrip(for: card)
                        .frame(maxWidth: .infinity)
                        .frame(height: peekHeight)
                        .padding(.horizontal, family == .systemSmall ? 12 : 16)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else {
                Button(intent: SelectBackCard1Intent()) {
                    peekingHeaderStrip(for: card)
                        .frame(maxWidth: .infinity)
                        .frame(height: peekHeight)
                        .padding(.horizontal, family == .systemSmall ? 12 : 16)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(width: width, height: height, alignment: .top)
        .clipShape(shape)
        .overlay {
            if !isTopmostVisible {
                beveledRimBorder(for: shape)
            }
        }
    }

    @ViewBuilder
    private func peekingHeaderStrip(for card: WidgetCard) -> some View {
        let lang = entry.lang
        let iconSize: CGFloat = family == .systemSmall ? 16 : (family == .systemMedium ? 20 : 22)

        switch card {
        case .summary:
            HStack(spacing: 8) {
                Image(systemName: "rectangle.stack.fill")
                    .font(.system(size: iconSize * 0.58, weight: .semibold))
                    .foregroundStyle(isVibrant ? Color.primary : Color.white)
                    .frame(width: iconSize, height: iconSize)
                    .background(Color.white.opacity(isVibrant ? 0.12 : 0.20), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .widgetAccentable()

                if !isCompact {
                    Text(L10n.t("total.summary", lang: lang))
                        .font(.system(size: family == .systemSmall ? 11 : 12.5, weight: .semibold))
                        .foregroundStyle(isVibrant ? Color.primary : Color.white)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Text(SupportedCurrency.format(entry.snapshot.monthlyTotal, currency: entry.baseCurrency) + L10n.cycleShortSuffix(.monthly, lang: lang))
                    .font(.system(size: family == .systemSmall ? 10.5 : 12, weight: .bold, design: .rounded))
                    .foregroundStyle(isVibrant ? Color.primary : Color.white.opacity(0.95))
                    .monospacedDigit()
                    .lineLimit(1)
                    .contentTransition(.numericText())
                    .widgetAccentable()
            }

        case .subscription(let item):
            HStack(spacing: 8) {
                BrandBadgeView(item: item, size: iconSize)

                if !isCompact {
                    Text(item.name)
                        .font(.system(size: family == .systemSmall ? 11 : 12.5, weight: .semibold))
                        .foregroundStyle(isVibrant ? Color.primary : Color.white)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                if isCompact {
                    Text(L10n.dueBadge(days: item.daysUntilBilling(reference: entry.date), lang: lang))
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(isVibrant ? Color.secondary : Color.white.opacity(0.84))
                        .lineLimit(1)
                }

                Text(item.formattedOriginalPrice(lang: lang))
                    .font(.system(size: family == .systemSmall ? 10.5 : 11.5, weight: .bold, design: .rounded))
                    .foregroundStyle(isVibrant ? Color.primary : Color.white.opacity(0.95))
                    .monospacedDigit()
                    .lineLimit(1)
                    .contentTransition(.numericText())
                    .widgetAccentable()
            }
        }
    }

    // MARK: Front Interactive Card (1:1 Liquid Glass Desktop Stack Aesthetic, Edge-to-Edge)

    private func frontCardContainer(
        card: WidgetCard,
        width: CGFloat,
        height: CGFloat
    ) -> some View {
        let topRadius: CGFloat = visibleSlots > 1 ? 20 : 0
        let frontShape = UnevenRoundedRectangle(
            topLeadingRadius: topRadius,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: 0,
            topTrailingRadius: topRadius,
            style: .continuous
        )

        return ZStack(alignment: .bottomTrailing) {
            Button(intent: NextCardIntent()) {
                ZStack(alignment: .topLeading) {
                    cardSurface(for: card, brightnessDelta: 0.0)

                    switch card {
                    case .summary:
                        summaryCardContent
                    case .subscription(let item):
                        subscriptionCardContent(item)
                    }
                }
                .frame(width: width, height: height)
                .clipShape(frontShape)
                .overlay {
                    beveledRimBorder(for: frontShape)
                }
            }
            .buttonStyle(.plain)

            // Bottom-right Liquid Glass quick action buttons + page indicator (outside NextCardIntent button)
            if family != .systemSmall {
                HStack(spacing: 7) {
                    if currentIndex != 0 {
                        Button(intent: ResetFrontCardIntent()) {
                            quickActionIcon("arrow.uturn.backward")
                        }
                        .buttonStyle(.plain)
                    }

                    Link(destination: URL(string: "subboard://stats")!) {
                        quickActionIcon("chart.pie.fill")
                    }

                    Link(destination: URL(string: "subboard://calendar")!) {
                        quickActionIcon("calendar")
                    }

                    pageCounterBadge
                }
                .padding(.trailing, 15)
                .padding(.bottom, 11)
            }
        }
    }

    private func beveledRimBorder<S: InsettableShape>(for shape: S) -> some View {
        shape.strokeBorder(
            LinearGradient(
                colors: [
                    Color.white.opacity(isVibrant ? 0.36 : 0.65),
                    Color.white.opacity(isVibrant ? 0.14 : 0.16),
                    Color.black.opacity(isVibrant ? 0.16 : 0.28)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            lineWidth: 1.1
        )
    }

    private func quickActionIcon(_ systemName: String) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(isVibrant ? Color.primary : Color.white)
            .frame(width: 24, height: 24)
            .background(
                ZStack {
                    Circle().fill(Color.white.opacity(isVibrant ? 0.12 : 0.18))
                    Circle().strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.45), Color.white.opacity(0.12)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.75
                    )
                }
            )
    }

    private func liquidGlassCapsule(opacity: Double = 0.20) -> some View {
        ZStack {
            Capsule().fill(Color.white.opacity(isVibrant ? 0.12 : opacity))
            Capsule().strokeBorder(
                LinearGradient(
                    colors: [Color.white.opacity(isVibrant ? 0.28 : 0.42), Color.white.opacity(0.08)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 0.7
            )
        }
    }

    /// 3D directional lighting surface: luminous brand gradient + top-left specular highlight + bottom-right contrast shade.
    @ViewBuilder
    private func cardSurface(for card: WidgetCard, brightnessDelta: Double) -> some View {
        if isVibrant {
            Rectangle()
                .fill(Color.white.opacity(brightnessDelta < 0 ? 0.06 : 0.11))
        } else {
            ZStack {
                switch card {
                case .summary:
                    LinearGradient(
                        colors: [Color(hex: "#162038"), Color(hex: "#1F3B73"), Color(hex: "#0A84FF")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                case .subscription(let item):
                    item.cardGradient
                }

                // 3D directional specular highlight (top-left) + contrast shade (bottom-right)
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.24),
                        Color.clear,
                        Color.black.opacity(0.26)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
            .brightness(brightnessDelta)
        }
    }

    // MARK: Summary Cover Card

    private var summaryCardContent: some View {
        let lang = entry.lang
        let monthlyText = SupportedCurrency.format(entry.snapshot.monthlyTotal, currency: entry.baseCurrency)
        let yearlyText = SupportedCurrency.format(entry.snapshot.yearlyTotal, currency: entry.baseCurrency)
        let activeCount = entry.snapshot.activeItems.count
        let primaryText: Color = isVibrant ? .primary : .white
        let secondaryText: Color = isVibrant ? .secondary : .white.opacity(0.78)
        let padH: CGFloat = family == .systemSmall ? 12 : 16

        return VStack(alignment: .leading, spacing: 0) {
            // Top bar
            HStack(spacing: 8) {
                Image(systemName: "rectangle.stack.fill")
                    .font(.system(size: family == .systemSmall ? 10.5 : 12.5, weight: .semibold))
                    .foregroundStyle(primaryText)
                    .frame(width: family == .systemSmall ? 18 : 22, height: family == .systemSmall ? 18 : 22)
                    .background(Color.white.opacity(isVibrant ? 0.12 : 0.20), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .widgetAccentable()

                if !isCompact {
                    Text(L10n.t("total.summary", lang: lang))
                        .font(.system(size: family == .systemSmall ? 11 : 12.5, weight: .semibold))
                        .foregroundStyle(primaryText)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Text("\(activeCount) \(L10n.t("total.itemsUnit", lang: lang))")
                    .font(.system(size: family == .systemSmall ? 9.5 : 11, weight: .semibold))
                    .foregroundStyle(primaryText.opacity(0.92))
                    .padding(.horizontal, family == .systemSmall ? 6 : 8)
                    .padding(.vertical, 2.5)
                    .background(liquidGlassCapsule(opacity: 0.18))
            }
            .padding(.horizontal, padH)
            .padding(.top, family == .systemSmall ? 9 : 11)

            Spacer(minLength: 4)

            // Main Hero Spend
            VStack(alignment: .leading, spacing: 2) {
                if !isCompact {
                    Text(L10n.t("total.monthly", lang: lang))
                        .font(.system(size: family == .systemSmall ? 9.5 : 11, weight: .medium))
                        .foregroundStyle(secondaryText)
                }

                Text(monthlyText)
                    .font(.system(size: family == .systemSmall ? 24 : 32, weight: .bold, design: .rounded))
                    .foregroundStyle(primaryText)
                    .monospacedDigit()
                    .minimumScaleFactor(0.68)
                    .lineLimit(1)
                    .contentTransition(.numericText())
                    .widgetAccentable()
            }
            .padding(.horizontal, padH)

            if family == .systemLarge {
                Divider()
                    .overlay(Color.white.opacity(0.16))
                    .padding(.horizontal, padH)
                    .padding(.vertical, 8)

                let previewItems = Array(entry.snapshot.widgetItems.prefix(4))
                if previewItems.isEmpty {
                    Text(L10n.t("widget.addInApp", lang: lang))
                        .font(.system(size: 12))
                        .foregroundStyle(secondaryText)
                        .padding(.horizontal, padH)
                } else {
                    VStack(spacing: 8) {
                        ForEach(previewItems) { item in
                            HStack(spacing: 8) {
                                BrandBadgeView(item: item, size: 22)
                                if !isCompact {
                                    Text(item.name)
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .foregroundStyle(primaryText.opacity(0.94))
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 4)
                                Text(item.formattedOriginalPrice(lang: lang))
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .foregroundStyle(primaryText.opacity(0.92))
                                    .monospacedDigit()
                                Text(L10n.dueBadge(days: item.daysUntilBilling(reference: entry.date), lang: lang))
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(primaryText.opacity(0.86))
                                    .padding(.horizontal, 6.5)
                                    .padding(.vertical, 2)
                                    .background(liquidGlassCapsule(opacity: 0.16))
                            }
                        }
                    }
                    .padding(.horizontal, padH)
                }
            }

            Spacer(minLength: 4)

            // Bottom bar: Yearly total (quick action buttons float on bottom-right for Medium/Large)
            HStack(spacing: 6) {
                if !isCompact {
                    Text("\(L10n.t("total.yearly", lang: lang)) \(yearlyText)")
                        .font(.system(size: family == .systemSmall ? 9.5 : 11, weight: .medium, design: .rounded))
                        .foregroundStyle(secondaryText)
                        .monospacedDigit()
                        .lineLimit(1)
                        .contentTransition(.numericText())
                }

                Spacer(minLength: 4)

                if family == .systemSmall && deckCards.count > 1 {
                    pageCounterBadge
                }
            }
            .padding(.leading, padH)
            .padding(.trailing, family == .systemSmall ? padH : (currentIndex != 0 ? 124 : 96))
            .padding(.bottom, family == .systemSmall ? 9 : 13)
        }
    }

    // MARK: Subscription Card

    private func subscriptionCardContent(_ item: SubscriptionItem) -> some View {
        let lang = entry.lang
        let fg: Color = isVibrant ? .primary : .white
        let fgMuted: Color = isVibrant ? .secondary : .white.opacity(0.80)
        let dueText = L10n.dueBadge(days: item.daysUntilBilling(reference: entry.date), lang: lang)
        let padH: CGFloat = family == .systemSmall ? 12 : 16

        return VStack(alignment: .leading, spacing: 0) {
            // Top bar: Icon + Name (detailed) + Due Badge Capsule
            HStack(spacing: 8) {
                if !isCompact {
                    BrandBadgeView(item: item, size: family == .systemSmall ? 18 : 22)

                    Text(item.name)
                        .font(.system(size: family == .systemSmall ? 11.5 : 13, weight: .semibold))
                        .foregroundStyle(fg)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Text(dueText)
                    .font(.system(size: family == .systemSmall ? 9.5 : 11, weight: .semibold))
                    .foregroundStyle(fg)
                    .padding(.horizontal, family == .systemSmall ? 6 : 8)
                    .padding(.vertical, 2.5)
                    .background(liquidGlassCapsule(opacity: 0.20))
                    .widgetAccentable()
            }
            .padding(.horizontal, padH)
            .padding(.top, family == .systemSmall ? 9 : 11)

            Spacer(minLength: 4)

            // Center: Large Native PNG Icon + Original Price + Next Renewal Date (detailed)
            HStack(alignment: .center, spacing: family == .systemSmall ? 8 : 12) {
                BrandBadgeView(item: item, size: family == .systemSmall ? (isCompact ? 32 : 28) : (isCompact ? 46 : 40))

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.formattedOriginalPrice(lang: lang))
                        .font(.system(size: family == .systemSmall ? 20 : 26, weight: .bold, design: .rounded))
                        .foregroundStyle(fg)
                        .monospacedDigit()
                        .minimumScaleFactor(0.68)
                        .lineLimit(1)
                        .contentTransition(.numericText())
                        .widgetAccentable()

                    if !isCompact, let next = item.nextBilling, !next.isEmpty {
                        Text("\(L10n.t("widget.nextRenewal", lang: lang)) · \(next)")
                            .font(.system(size: family == .systemSmall ? 9 : 11, weight: .medium))
                            .foregroundStyle(fgMuted)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, padH)

            if family == .systemLarge && !isCompact {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 11))
                        Text(item.autoRenew
                             ? L10n.t("calendar.autoRenewOn", lang: lang)
                             : L10n.t("calendar.autoRenewOff", lang: lang))
                            .font(.system(size: 11.5, weight: .medium))
                        Spacer()
                        Text("\(L10n.t("total.monthly", lang: lang)) \(SupportedCurrency.format(entry.snapshot.monthlyTotal, currency: entry.baseCurrency))")
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                    }
                    .foregroundStyle(fg.opacity(0.90))

                    if !item.note.isEmpty {
                        Text(item.note)
                            .font(.system(size: 12))
                            .foregroundStyle(fgMuted)
                            .lineLimit(2)
                    }
                }
                .padding(11)
                .background(
                    (isVibrant ? Color.white.opacity(0.08) : Color.black.opacity(0.16)),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
                .padding(.horizontal, padH)
                .padding(.top, 10)
            }

            Spacer(minLength: 4)

            // Bottom bar: Category Capsule + Channel (detailed only)
            HStack(spacing: 6) {
                if !isCompact {
                    Text(L10n.categoryLabel(item.category, lang: lang))
                        .font(.system(size: family == .systemSmall ? 9.5 : 11, weight: .semibold))
                        .foregroundStyle(fg.opacity(0.90))
                        .padding(.horizontal, family == .systemSmall ? 6 : 8)
                        .padding(.vertical, 2.5)
                        .background(liquidGlassCapsule(opacity: 0.16))

                    if family != .systemSmall, !item.channel.isEmpty {
                        Text(item.channel)
                            .font(.system(size: 11))
                            .foregroundStyle(fgMuted)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 4)

                if family == .systemSmall && deckCards.count > 1 {
                    pageCounterBadge
                }
            }
            .padding(.leading, padH)
            .padding(.trailing, family == .systemSmall ? padH : (currentIndex != 0 ? 124 : 96))
            .padding(.bottom, family == .systemSmall ? 9 : 13)
        }
    }

    private var pageCounterBadge: some View {
        Text("\(currentIndex + 1)/\(max(1, deckCards.count))")
            .font(.system(size: 10, weight: .semibold, design: .rounded))
            .foregroundStyle(isVibrant ? Color.primary : Color.white.opacity(0.84))
            .monospacedDigit()
            .contentTransition(.numericText())
    }
}

// MARK: - Theme 2: Dot-Matrix Billing Calendar (Real Weekday-Aligned Calendar)

private struct DotMatrixThemeView: View {
    let entry: SubBoardEntry
    let family: WidgetFamily
    let isVibrant: Bool

    private var isCompact: Bool { entry.settings.displayMode == .compact }

    private struct MonthCalendarInfo {
        let year: Int
        let month: Int
        let today: Int
        let daysInMonth: Int
        let leadingBlanks: Int
        let billingMap: [Int: SubscriptionItem]
    }

    private var monthCalendarInfo: MonthCalendarInfo {
        let cal = Calendar.current
        let comps = cal.dateComponents([.year, .month, .day], from: entry.date)
        let year = comps.year ?? 2026
        let month = comps.month ?? 1
        let today = comps.day ?? 1
        let firstOfMonth = cal.date(from: DateComponents(year: year, month: month, day: 1)) ?? entry.date
        let daysInMonth = cal.range(of: .day, in: .month, for: firstOfMonth)?.count ?? 30
        let firstWeekday = cal.component(.weekday, from: firstOfMonth) // 1=Sun, 2=Mon...7=Sat
        let leadingBlanks = (firstWeekday + 5) % 7 // Monday-first offset (0...6)

        var map: [Int: SubscriptionItem] = [:]
        for item in entry.snapshot.activeItems {
            for day in item.billingDatesInMonth(year: year, month: month) {
                if map[day] == nil {
                    map[day] = item
                }
            }
        }
        return MonthCalendarInfo(
            year: year,
            month: month,
            today: today,
            daysInMonth: daysInMonth,
            leadingBlanks: leadingBlanks,
            billingMap: map
        )
    }

    private func shortWeekdays(lang: String) -> [String] {
        let headers = L10n.weekdayHeaders(lang: lang)
        if L10n.isChinese(lang) {
            return headers
        }
        return headers.map { String($0.prefix(1)) }
    }

    private func compactMonthLabel(year: Int, month: Int, lang: String) -> String {
        if L10n.isChinese(lang) {
            return "\(month)月"
        }
        let cal = Calendar.current
        if let d = cal.date(from: DateComponents(year: year, month: month, day: 1)) {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = "MMM"
            return f.string(from: d).uppercased()
        }
        return "M\(month)"
    }

    var body: some View {
        let info = monthCalendarInfo
        let lang = entry.lang
        let monthlyText = SupportedCurrency.format(entry.snapshot.monthlyTotal, currency: entry.baseCurrency)

        Group {
            switch family {
            case .systemSmall:
                smallLayout(info: info, lang: lang, monthlyText: monthlyText)
            case .systemMedium:
                mediumLayout(info: info, lang: lang, monthlyText: monthlyText)
            default:
                largeLayout(info: info, lang: lang, monthlyText: monthlyText)
            }
        }
        .widgetURL(URL(string: "subboard://calendar")!)
    }

    private func smallLayout(
        info: MonthCalendarInfo,
        lang: String,
        monthlyText: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            // Compact top bar: Month left, Monthly Total right
            HStack(alignment: .firstTextBaseline) {
                Text(compactMonthLabel(year: info.year, month: info.month, lang: lang))
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(.primary)
                Spacer(minLength: 4)
                Text(monthlyText)
                    .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(.primary)
                    .contentTransition(.numericText())
                    .widgetAccentable()
            }

            alignedCalendarGrid(info: info, lang: lang, cellSize: 16, rowSpacing: 2.5)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .padding(12)
    }

    private func mediumLayout(
        info: MonthCalendarInfo,
        lang: String,
        monthlyText: String
    ) -> some View {
        let upcoming = Array(entry.snapshot.widgetItems.prefix(3))

        return GeometryReader { geo in
            let leftWidth = floor((geo.size.width - 28 - 17) * 0.58)

            HStack(spacing: 10) {
                // Left ~58%: Full aligned 7-column calendar
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(L10n.monthYearTitle(year: info.year, month: info.month, lang: lang))
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Text("\(info.billingMap.count) \(L10n.t("total.itemsUnit", lang: lang))")
                            .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }

                    alignedCalendarGrid(info: info, lang: lang, cellSize: 17, rowSpacing: 2.5)
                        .frame(maxHeight: .infinity, alignment: .top)
                }
                .frame(width: max(145, leftWidth), alignment: .leading)

                Divider()
                    .opacity(0.28)
                    .padding(.vertical, 2)

                // Right ~42%: Monthly total + Top 3 upcoming charges
                VStack(alignment: .leading, spacing: 6) {
                    VStack(alignment: .leading, spacing: 1) {
                        if !isCompact {
                            Text(L10n.t("total.monthly", lang: lang))
                                .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        Text(monthlyText)
                            .font(.system(size: 17, weight: .bold, design: .monospaced))
                            .foregroundStyle(.primary)
                            .minimumScaleFactor(0.7)
                            .lineLimit(1)
                            .contentTransition(.numericText())
                            .widgetAccentable()
                    }

                    if upcoming.isEmpty {
                        Spacer(minLength: 0)
                        Text(L10n.t("widget.noItems", lang: lang))
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                    } else {
                        VStack(spacing: 6) {
                            ForEach(upcoming) { item in
                                HStack(spacing: 6) {
                                    BrandBadgeView(item: item, size: isCompact ? 19 : 17)
                                    VStack(alignment: .leading, spacing: 0.5) {
                                        if !isCompact {
                                            Text(item.name)
                                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                                .foregroundStyle(.primary)
                                                .lineLimit(1)
                                        }
                                        Text(L10n.dueBadge(days: item.daysUntilBilling(reference: entry.date), lang: lang))
                                            .font(.system(size: isCompact ? 9 : 8.5, weight: .medium, design: .monospaced))
                                            .foregroundStyle(isVibrant ? Color.secondary : item.brandAccentColor)
                                            .lineLimit(1)
                                            .widgetAccentable()
                                    }
                                    Spacer(minLength: 2)
                                    Text(item.formattedOriginalPrice(lang: lang))
                                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                }
                            }
                        }
                        Spacer(minLength: 0)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(14)
        }
    }

    private func largeLayout(
        info: MonthCalendarInfo,
        lang: String,
        monthlyText: String
    ) -> some View {
        let upcoming = Array(entry.snapshot.widgetItems.prefix(4))
        let yearlyText = SupportedCurrency.format(entry.snapshot.yearlyTotal, currency: entry.baseCurrency)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.monthYearTitle(year: info.year, month: info.month, lang: lang))
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Text(monthlyText)
                        .font(.system(size: 24, weight: .bold, design: .monospaced))
                        .foregroundStyle(.primary)
                        .contentTransition(.numericText())
                        .widgetAccentable()
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(L10n.t("total.yearly", lang: lang))
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Text(yearlyText)
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(.primary)
                }
            }

            alignedCalendarGrid(info: info, lang: lang, cellSize: 24, rowSpacing: 4)
                .frame(maxWidth: .infinity)

            Divider().opacity(0.28)

            if upcoming.isEmpty {
                Text(L10n.t("widget.addInApp", lang: lang))
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(.secondary)
            } else {
                VStack(spacing: 7) {
                    ForEach(upcoming) { item in
                        HStack(spacing: 8) {
                            BrandBadgeView(item: item, size: 20)
                            if !isCompact {
                                Text(item.name)
                                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 4)
                            Text(L10n.dueBadge(days: item.daysUntilBilling(reference: entry.date), lang: lang))
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(isVibrant ? Color.secondary : item.brandAccentColor)
                                .widgetAccentable()
                            Text(item.formattedOriginalPrice(lang: lang))
                                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                        }
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .padding(16)
    }

    private func alignedCalendarGrid(
        info: MonthCalendarInfo,
        lang: String,
        cellSize: CGFloat,
        rowSpacing: CGFloat
    ) -> some View {
        let weekdays = shortWeekdays(lang: lang)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)
        let fontSize = max(7.5, cellSize * 0.48)
        let totalSlots = info.leadingBlanks + info.daysInMonth

        return VStack(spacing: rowSpacing) {
            // Monday-first weekday headers
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(Array(weekdays.enumerated()), id: \.offset) { _, wd in
                    Text(wd)
                        .font(.system(size: max(7, fontSize * 0.88), weight: .bold, design: .monospaced))
                        .foregroundStyle(.secondary.opacity(0.85))
                        .frame(maxWidth: .infinity)
                }
            }

            // Weekday-aligned day cells (1...daysInMonth)
            LazyVGrid(columns: columns, spacing: rowSpacing) {
                ForEach(0..<totalSlots, id: \.self) { slot in
                    if slot < info.leadingBlanks {
                        Color.clear
                            .frame(height: cellSize)
                    } else {
                        let day = slot - info.leadingBlanks + 1
                        let billedItem = info.billingMap[day]
                        let isToday = day == info.today

                        ZStack {
                            if let billedItem {
                                Circle()
                                    .fill(isVibrant ? Color.primary : billedItem.brandAccentColor)
                                    .frame(width: cellSize, height: cellSize)
                                    .shadow(
                                        color: isVibrant ? .clear : billedItem.brandAccentColor.opacity(0.45),
                                        radius: 2.5
                                    )
                                    .widgetAccentable()
                            }

                            if isToday {
                                Circle()
                                    .strokeBorder(Color.primary, lineWidth: 1.35)
                                    .frame(width: cellSize, height: cellSize)
                            }

                            Text("\(day)")
                                .font(.system(
                                    size: fontSize,
                                    weight: (billedItem != nil || isToday) ? .bold : .medium,
                                    design: .monospaced
                                ))
                                .foregroundStyle(
                                    billedItem != nil
                                        ? (isVibrant ? Color.black : Color.white)
                                        : (isToday ? Color.primary : Color.primary.opacity(0.55))
                                )
                                .minimumScaleFactor(0.75)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: cellSize)
                    }
                }
            }
        }
    }
}

// MARK: - Theme 3: Boarding Pass (订阅登机牌风)

private struct BoardingPassThemeView: View {
    let entry: SubBoardEntry
    let family: WidgetFamily
    let isVibrant: Bool
    @Environment(\.colorScheme) private var colorScheme

    private var isCompact: Bool { entry.settings.displayMode == .compact }

    private var notchFill: Color {
        if isVibrant { return Color.black.opacity(0.25) }
        return colorScheme == .dark ? Color.black.opacity(0.55) : Color.black.opacity(0.10)
    }

    var body: some View {
        let lang = entry.lang
        let cal = Calendar.current
        let year = cal.component(.year, from: entry.date)
        let month = cal.component(.month, from: entry.date)
        let nextItem = entry.snapshot.widgetItems.first ?? entry.snapshot.activeItems.first
        let monthlyText = SupportedCurrency.format(entry.snapshot.monthlyTotal, currency: entry.baseCurrency)
        let activeCount = entry.snapshot.activeItems.count

        return VStack(spacing: 0) {
            // Clean brand-colored header strip: Month/Year + Active Count + Monthly Total
            HStack(spacing: 6) {
                Text(L10n.monthYearTitle(year: year, month: month, lang: lang))
                    .font(.system(size: family == .systemSmall ? 10 : 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(isVibrant ? Color.primary : Color.white)
                    .lineLimit(1)

                Text("\(activeCount) \(L10n.t("total.itemsUnit", lang: lang))")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(isVibrant ? Color.primary : Color.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1.5)
                    .background(Color.white.opacity(0.18), in: Capsule())

                Spacer(minLength: 4)

                Text(monthlyText)
                    .font(.system(size: family == .systemSmall ? 11 : 12.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(isVibrant ? Color.primary : Color.white)
                    .lineLimit(1)
                    .contentTransition(.numericText())
                    .widgetAccentable()
            }
            .padding(.horizontal, 13)
            .padding(.vertical, family == .systemSmall ? 8 : 10)
            .background {
                if isVibrant {
                    Color.white.opacity(0.12)
                } else if let nextItem {
                    nextItem.cardGradient
                } else {
                    LinearGradient(
                        colors: [Color(hex: "#1D3557"), Color(hex: "#457B9D")],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                }
            }

            // Signature left & right semicircular cutouts + dashed perforation line
            ticketPerforationRow

            // Lower boarding-gate section
            VStack(alignment: .leading, spacing: family == .systemSmall ? 6 : 8) {
                if let nextItem {
                    HStack(alignment: .center, spacing: 8) {
                        BrandBadgeView(item: nextItem, size: family == .systemSmall ? (isCompact ? 28 : 24) : (isCompact ? 34 : 30))

                        if !isCompact {
                            VStack(alignment: .leading, spacing: 1.5) {
                                Text(L10n.t("widget.passGate", lang: lang))
                                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                Text(nextItem.name)
                                    .font(.system(size: family == .systemSmall ? 12 : 14, weight: .bold, design: .rounded))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                            }
                        }

                        Spacer(minLength: 4)

                        VStack(alignment: .trailing, spacing: 2) {
                            Text(nextItem.formattedOriginalPrice(lang: lang))
                                .font(.system(size: family == .systemSmall ? 13 : 16, weight: .bold, design: .monospaced))
                                .foregroundStyle(.primary)
                                .contentTransition(.numericText())
                                .widgetAccentable()

                            Text(L10n.dueBadge(days: nextItem.daysUntilBilling(reference: entry.date), lang: lang))
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(isVibrant ? Color.primary : nextItem.brandAccentColor)
                                .widgetAccentable()
                        }
                    }
                } else {
                    Text(L10n.t("widget.addInApp", lang: lang))
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

                if family == .systemLarge {
                    let moreItems = Array(entry.snapshot.widgetItems.dropFirst().prefix(4))
                    if !moreItems.isEmpty {
                        Divider().opacity(0.35)
                        VStack(spacing: 7) {
                            ForEach(moreItems) { item in
                                HStack(spacing: 8) {
                                    BrandBadgeView(item: item, size: 20)
                                    if !isCompact {
                                        Text(item.name)
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                    }
                                    Spacer(minLength: 4)
                                    Text(L10n.dueBadge(days: item.daysUntilBilling(reference: entry.date), lang: lang))
                                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                    Text(item.formattedOriginalPrice(lang: lang))
                                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                        .foregroundStyle(.primary)
                                }
                            }
                        }
                    }
                }

                Spacer(minLength: 0)

                // Footer: Monthly Total + Boarding Barcode Strip
                HStack(alignment: .bottom, spacing: 8) {
                    VStack(alignment: .leading, spacing: 1) {
                        if !isCompact {
                            Text(L10n.t("widget.monthlySpend", lang: lang))
                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        Text(monthlyText)
                            .font(.system(size: family == .systemSmall ? 14 : 17, weight: .bold, design: .monospaced))
                            .foregroundStyle(.primary)
                            .contentTransition(.numericText())
                            .widgetAccentable()
                    }

                    if family != .systemSmall && !isCompact, let nextItem {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(L10n.t("widget.passSeat", lang: lang))
                                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(.secondary)
                            Text(L10n.cycleLabel(nextItem.cycle, lang: lang))
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundStyle(.primary)
                        }
                        .padding(.leading, 8)
                    }

                    Spacer(minLength: 4)

                    boardingBarcode
                        .frame(width: family == .systemSmall ? 54 : (family == .systemMedium ? 84 : 112), height: family == .systemSmall ? 18 : 22)
                }
            }
            .padding(.horizontal, 13)
            .padding(.top, 6)
            .padding(.bottom, 12)
        }
        .widgetURL(URL(string: "subboard://calendar")!)
    }

    private var ticketPerforationRow: some View {
        HStack(spacing: 0) {
            Circle()
                .fill(notchFill)
                .frame(width: 12, height: 12)
                .offset(x: -6)

            GeometryReader { geo in
                Path { p in
                    p.move(to: CGPoint(x: 0, y: 6))
                    p.addLine(to: CGPoint(x: geo.size.width, y: 6))
                }
                .stroke(
                    Color.secondary.opacity(0.45),
                    style: StrokeStyle(lineWidth: 1, dash: [4, 3])
                )
            }
            .frame(height: 12)

            Circle()
                .fill(notchFill)
                .frame(width: 12, height: 12)
                .offset(x: 6)
        }
        .frame(height: 12)
    }

    private var boardingBarcode: some View {
        let widths: [CGFloat] = [2, 1, 3, 1, 2, 1, 1, 3, 2, 1, 2, 1, 3, 1, 1, 2, 1, 2]
        return HStack(spacing: 1.5) {
            ForEach(Array(widths.enumerated()), id: \.offset) { _, w in
                Rectangle()
                    .fill(Color.primary.opacity(isVibrant ? 0.65 : 0.80))
                    .frame(width: w)
            }
        }
    }
}

// MARK: - Widget & Bundle Declaration

struct SubBoardWidget: Widget {
    let kind: String = "SubBoardWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SubBoardProvider()) { entry in
            SubBoardWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("SubBoard")
        .description("Track subscription spend, upcoming renewals, and category breakdown.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

@main
struct SubBoardWidgetBundle: WidgetBundle {
    var body: some Widget {
        SubBoardWidget()
    }
}
