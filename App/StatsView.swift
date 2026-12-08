import SwiftUI

private enum StatsPeriod: String, CaseIterable, Identifiable {
    case monthly
    case yearly

    var id: String { rawValue }

    var multiplier: Double {
        switch self {
        case .monthly: return 1.0
        case .yearly: return 12.0
        }
    }

    func label(lang: String) -> String {
        switch self {
        case .monthly: return L10n.isChinese(lang) ? "月均" : "Monthly"
        case .yearly: return L10n.isChinese(lang) ? "年度" : "Yearly"
        }
    }

    func shortSuffix(lang: String) -> String {
        switch self {
        case .monthly: return L10n.cycleShortSuffix(.monthly, lang: lang)
        case .yearly: return L10n.cycleShortSuffix(.yearly, lang: lang)
        }
    }
}

struct StatsView: View {
    @ObservedObject var viewModel: AppViewModel

    @State private var chartProgress: CGFloat = 0
    @State private var selectedCategory: String? = nil
    @State private var hoveredCategory: String? = nil
    @State private var period: StatsPeriod = .monthly
    @State private var showAllRanked: Bool = false
    @State private var hoveredRankedID: String? = nil

    private var lang: String { viewModel.lang }
    private var baseCurrency: String { viewModel.baseCurrency }
    private var rates: [String: Double] { viewModel.rates }

    private var highlightedCategory: String? {
        hoveredCategory ?? selectedCategory
    }

    private static let appleDecelCurve = Animation.timingCurve(0.16, 1.0, 0.3, 1.0, duration: 1.15)

    var body: some View {
        let snap = viewModel.snapshot
        let activeCount = snap.activeItems.count
        let avgMonthly = activeCount > 0 ? snap.monthlyTotal / Double(activeCount) : 0.0

        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Header
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.t("stats.title", lang: lang))
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                        Text(
                            L10n.isChinese(lang)
                                ? "基于 \(baseCurrency) 汇率换算的月度与年度支出透视"
                                : "Monthly & yearly spend insights converted to \(baseCurrency)"
                        )
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                    }
                    Spacer()

                    Picker("", selection: $period) {
                        ForEach(StatsPeriod.allCases) { p in
                            Text(p.label(lang: lang)).tag(p)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 132)

                    Button {
                        withAnimation(.spring(response: 0.36, dampingFraction: 0.85)) {
                            viewModel.selectedSection = .calendar
                        }
                    } label: {
                        Label(L10n.t("action.viewCalendar", lang: lang), systemImage: "calendar")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                }

                // Top 3 KPI Cards — airy macOS Screen Time style
                HStack(spacing: 16) {
                    kpiCard(
                        title: L10n.t("total.monthly", lang: lang),
                        value: SupportedCurrency.format(snap.monthlyTotal, currency: baseCurrency),
                        subtitle: L10n.t("total.perMonth", lang: lang),
                        symbol: "chart.line.uptrend.xyaxis",
                        accent: Color(hex: "#0A84FF")
                    )
                    kpiCard(
                        title: L10n.t("total.yearly", lang: lang),
                        value: SupportedCurrency.format(snap.yearlyTotal, currency: baseCurrency),
                        subtitle: L10n.t("total.perYear", lang: lang),
                        symbol: "calendar.badge.clock",
                        accent: Color(hex: "#5E5CE6")
                    )
                    kpiCard(
                        title: "\(L10n.t("total.activeCount", lang: lang)) · \(L10n.t("total.avgPerSub", lang: lang))",
                        value: "\(activeCount) \(L10n.t("total.itemsUnit", lang: lang))",
                        subtitle: "\(L10n.t("total.avgPerSub", lang: lang)) \(SupportedCurrency.format(avgMonthly, currency: baseCurrency))",
                        symbol: "square.stack.3d.up.fill",
                        accent: Color(hex: "#10A37F")
                    )
                }

                // Category Breakdown (Interactive Donut + Horizontal Bars)
                categoryBreakdownCard(snap: snap)

                // Billing Cycle Split
                cycleSplitCard(snap: snap)

                // Top Subscriptions Ranking (Real Native PNG Icons)
                topSubscriptionsCard(snap: snap)
            }
            .padding(26)
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.86), value: period)
        .onAppear {
            chartProgress = 0
            DispatchQueue.main.async {
                withAnimation(Self.appleDecelCurve) {
                    chartProgress = 1.0
                }
            }
        }
        .onDisappear {
            chartProgress = 0
        }
    }

    // MARK: - KPI Card

    private func kpiCard(
        title: String,
        value: String,
        subtitle: String,
        symbol: String,
        accent: Color
    ) -> some View {
        LiquidGlassCard(cornerRadius: 16, tint: accent, hoverSwell: true, padding: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Image(systemName: symbol)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(accent)
                        .frame(width: 28, height: 28)
                        .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                Text(value)
                    .font(.system(size: 27, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .minimumScaleFactor(0.75)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Category Breakdown Card

    private func categoryBreakdownCard(snap: SubscriptionSnapshot) -> some View {
        let mult = period.multiplier
        let periodTotal = period == .monthly ? snap.monthlyTotal : snap.yearlyTotal
        let altTotal = period == .monthly ? snap.yearlyTotal : snap.monthlyTotal
        let altSuffix = period == .monthly
            ? L10n.cycleShortSuffix(.yearly, lang: lang)
            : L10n.cycleShortSuffix(.monthly, lang: lang)

        let activeBreakdown = highlightedCategory.flatMap { cat in
            snap.categoryBreakdowns.first { $0.category == cat }
        }
        let centerTitle = activeBreakdown.map { L10n.categoryLabel($0.category, lang: lang) }
            ?? (period == .monthly ? L10n.t("total.monthly", lang: lang) : L10n.t("total.yearly", lang: lang))
        let centerValue = activeBreakdown.map { SupportedCurrency.format($0.monthlyAmount * mult, currency: baseCurrency) }
            ?? SupportedCurrency.format(periodTotal, currency: baseCurrency)
        let centerSub: String = {
            if let active = activeBreakdown {
                return String(format: "%.0f%% · %d %@", active.share * 100, active.count, L10n.t("total.itemsUnit", lang: lang))
            }
            return "\(SupportedCurrency.format(altTotal, currency: baseCurrency))\(altSuffix) · \(snap.activeItems.count)\(L10n.t("total.itemsUnit", lang: lang))"
        }()
        let centerAccent: Color = activeBreakdown.map { Color(hex: $0.colorHex) } ?? Color(hex: "#0A84FF")

        return LiquidGlassCard(cornerRadius: 16, tint: nil, hoverSwell: false, padding: 22) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .firstTextBaseline) {
                    Text(L10n.t("stats.categoryDistribution", lang: lang))
                        .font(.system(size: 16, weight: .semibold))
                    Spacer()
                    if selectedCategory != nil {
                        Button(L10n.isChinese(lang) ? "显示全部" : "Show All") {
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.84)) {
                                selectedCategory = nil
                            }
                        }
                        .font(.system(size: 12))
                        .buttonStyle(.link)
                    } else {
                        Text(SupportedCurrency.format(periodTotal, currency: baseCurrency) + period.shortSuffix(lang: lang))
                            .font(.system(size: 12.5, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                    }
                }

                if snap.categoryBreakdowns.isEmpty {
                    Text(L10n.t("widget.noItems", lang: lang))
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 16)
                } else {
                    HStack(alignment: .center, spacing: 32) {
                        DonutChartView(
                            breakdowns: snap.categoryBreakdowns,
                            highlightedCategory: highlightedCategory,
                            progress: chartProgress,
                            centerTitle: centerTitle,
                            centerValue: centerValue,
                            centerSubtitle: centerSub,
                            centerAccent: centerAccent,
                            onHoverCategory: { cat in
                                withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                                    hoveredCategory = cat
                                }
                            },
                            onSelectCategory: { cat in
                                withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
                                    if let cat {
                                        selectedCategory = (selectedCategory == cat) ? nil : cat
                                    } else {
                                        selectedCategory = nil
                                    }
                                }
                            }
                        )
                        .frame(width: 214, height: 214)
                        .animation(.spring(response: 0.38, dampingFraction: 0.82), value: highlightedCategory)

                        VStack(spacing: 8) {
                            ForEach(Array(snap.categoryBreakdowns.enumerated()), id: \.element.id) { idx, entry in
                                let color = Color(hex: entry.colorHex)
                                let isHighlighted = highlightedCategory == entry.category
                                let isDimmed = highlightedCategory != nil && !isHighlighted
                                let displayAmount = entry.monthlyAmount * mult

                                VStack(spacing: 6) {
                                    HStack(spacing: 8) {
                                        Circle()
                                            .fill(
                                                LinearGradient(
                                                    colors: [color.opacity(0.85), color],
                                                    startPoint: .topLeading,
                                                    endPoint: .bottomTrailing
                                                )
                                            )
                                            .frame(width: 10, height: 10)
                                            .shadow(color: color.opacity(0.45), radius: 3, x: 0, y: 1)

                                        Text(L10n.categoryLabel(entry.category, lang: lang))
                                            .font(.system(size: 13, weight: isHighlighted ? .semibold : .medium))

                                        Text("\(entry.count)")
                                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                            .foregroundStyle(color)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 1.5)
                                            .background(color.opacity(0.12), in: Capsule())

                                        Spacer()

                                        Text(SupportedCurrency.format(displayAmount, currency: baseCurrency))
                                            .font(.system(size: 13, weight: .bold, design: .rounded))
                                            .monospacedDigit()
                                            .contentTransition(.numericText())

                                        Text(String(format: "%.0f%%", entry.share * 100))
                                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                            .monospacedDigit()
                                            .foregroundStyle(isHighlighted ? .white : color)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2)
                                            .background(
                                                isHighlighted ? color : color.opacity(0.12),
                                                in: Capsule()
                                            )
                                            .frame(minWidth: 42, alignment: .trailing)
                                    }

                                    GeometryReader { geo in
                                        ZStack(alignment: .leading) {
                                            Capsule()
                                                .fill(Color.primary.opacity(0.06))
                                            Capsule()
                                                .fill(
                                                    LinearGradient(
                                                        colors: [color.opacity(0.72), color],
                                                        startPoint: .leading,
                                                        endPoint: .trailing
                                                    )
                                                )
                                                .frame(
                                                    width: chartProgress > 0
                                                        ? max(6, geo.size.width * CGFloat(entry.share) * chartProgress)
                                                        : 0
                                                )
                                                .animation(
                                                    .timingCurve(0.16, 1.0, 0.3, 1.0, duration: 0.95).delay(Double(idx) * 0.045),
                                                    value: chartProgress
                                                )
                                        }
                                    }
                                    .frame(height: isHighlighted ? 8 : 6)
                                }
                                .padding(.horizontal, 11)
                                .padding(.vertical, 8)
                                .background(
                                    LinearGradient(
                                        colors: isHighlighted
                                            ? [color.opacity(0.13), color.opacity(0.05)]
                                            : [Color.clear, Color.clear],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    ),
                                    in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .strokeBorder(isHighlighted ? color.opacity(0.28) : Color.clear, lineWidth: 1)
                                )
                                .opacity(isDimmed ? 0.45 : 1.0)
                                .contentShape(Rectangle())
                                .onHover { hovering in
                                    withAnimation(.spring(response: 0.35, dampingFraction: 0.84)) {
                                        hoveredCategory = hovering ? entry.category : (hoveredCategory == entry.category ? nil : hoveredCategory)
                                    }
                                }
                                .onTapGesture {
                                    withAnimation(.spring(response: 0.4, dampingFraction: 0.84)) {
                                        selectedCategory = (selectedCategory == entry.category) ? nil : entry.category
                                    }
                                }
                                .animation(.spring(response: 0.38, dampingFraction: 0.84), value: highlightedCategory)
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }

    // MARK: - Billing Cycle Split Card

    private func cycleSplitCard(snap: SubscriptionSnapshot) -> some View {
        let mult = period.multiplier
        let monthlyItems = snap.activeItems.filter { $0.cycle == .monthly }
        let yearlyItems = snap.activeItems.filter { $0.cycle == .yearly }
        let otherItems = snap.activeItems.filter { $0.cycle != .monthly && $0.cycle != .yearly }

        let monthlySum = monthlyItems.reduce(0.0) { $0 + $1.monthlyPrice(in: baseCurrency, rates: rates) }
        let yearlySum = yearlyItems.reduce(0.0) { $0 + $1.monthlyPrice(in: baseCurrency, rates: rates) }
        let otherSum = otherItems.reduce(0.0) { $0 + $1.monthlyPrice(in: baseCurrency, rates: rates) }
        let total = max(0.0001, monthlySum + yearlySum + otherSum)

        let segments: [(label: String, count: Int, amount: Double, share: Double, color: Color)] = [
            (L10n.t("stats.monthlyCycle", lang: lang), monthlyItems.count, monthlySum * mult, monthlySum / total, Color(hex: "#0A84FF")),
            (L10n.t("stats.yearlyCycle", lang: lang), yearlyItems.count, yearlySum * mult, yearlySum / total, Color(hex: "#30D158")),
            (L10n.t("stats.otherCycle", lang: lang), otherItems.count, otherSum * mult, otherSum / total, Color(hex: "#FF9500"))
        ]
        let nonZeroSegments = segments.filter { $0.amount > 0 }
        let barSpacing: CGFloat = 4

        return LiquidGlassCard(cornerRadius: 16, tint: nil, hoverSwell: false, padding: 22) {
            VStack(alignment: .leading, spacing: 16) {
                Text(L10n.t("stats.cycleSplit", lang: lang))
                    .font(.system(size: 16, weight: .semibold))

                GeometryReader { geo in
                    let totalGap = CGFloat(max(0, nonZeroSegments.count - 1)) * barSpacing
                    let availableWidth = max(0, geo.size.width - totalGap)
                    let widths = Self.distributedBarWidths(
                        shares: nonZeroSegments.map { CGFloat($0.share) },
                        availableWidth: availableWidth,
                        minSegmentWidth: 8
                    )

                    HStack(spacing: barSpacing) {
                        ForEach(Array(nonZeroSegments.enumerated()), id: \.offset) { idx, seg in
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [seg.color.opacity(0.82), seg.color],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: chartProgress > 0 ? widths[idx] * chartProgress : 0)
                        }
                    }
                }
                .frame(height: 12)
                .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .animation(.timingCurve(0.16, 1.0, 0.3, 1.0, duration: 1.0), value: chartProgress)

                HStack(spacing: 20) {
                    ForEach(Array(segments.enumerated()), id: \.offset) { idx, seg in
                        HStack(spacing: 9) {
                            Circle()
                                .fill(seg.color)
                                .frame(width: 9, height: 9)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(seg.label) · \(seg.count)")
                                    .font(.system(size: 12.5, weight: .medium))
                                Text("\(SupportedCurrency.format(seg.amount, currency: baseCurrency))\(period.shortSuffix(lang: lang))  (\(Int((seg.share * 100).rounded()))%)")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                                    .contentTransition(.numericText())
                            }
                        }
                        if idx < segments.count - 1 {
                            Spacer()
                        }
                    }
                }
            }
        }
    }

    private static func distributedBarWidths(
        shares: [CGFloat],
        availableWidth: CGFloat,
        minSegmentWidth: CGFloat
    ) -> [CGFloat] {
        guard !shares.isEmpty, availableWidth > 0 else { return [] }
        if shares.count == 1 { return [availableWidth] }

        let effectiveMin = min(minSegmentWidth, availableWidth / CGFloat(shares.count))
        var widths = shares.map { max(effectiveMin, availableWidth * $0) }
        let sum = widths.reduce(0, +)
        if sum > availableWidth, sum > 0 {
            let overflow = sum - availableWidth
            let reducible = widths.map { max(0, $0 - effectiveMin) }
            let totalReducible = reducible.reduce(0, +)
            if totalReducible > 0 {
                for i in widths.indices {
                    widths[i] -= overflow * (reducible[i] / totalReducible)
                }
            }
        }
        return widths
    }

    // MARK: - Top Subscriptions Ranking

    private func topSubscriptionsCard(snap: SubscriptionSnapshot) -> some View {
        let mult = period.multiplier
        let filteredBySelected: [SubscriptionItem] = {
            if let cat = selectedCategory {
                return snap.activeItems.filter { SubscriptionStore.canonicalCategory($0.category) == cat }
            }
            return snap.activeItems
        }()
        let ranked = filteredBySelected.sorted {
            $0.monthlyPrice(in: baseCurrency, rates: rates) > $1.monthlyPrice(in: baseCurrency, rates: rates)
        }
        let maxMonthly = ranked.first?.monthlyPrice(in: baseCurrency, rates: rates) ?? 1.0
        let visibleRanked = showAllRanked ? ranked : Array(ranked.prefix(8))

        return LiquidGlassCard(cornerRadius: 16, tint: nil, hoverSwell: false, padding: 22) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 10) {
                    Text(L10n.t("stats.topSubscriptions", lang: lang))
                        .font(.system(size: 16, weight: .semibold))
                    if let cat = selectedCategory {
                        LiquidGlassBadge(tint: Color(hex: SubscriptionStore.categoryColorHex(for: cat))) {
                            Text(L10n.categoryLabel(cat, lang: lang))
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(Color(hex: SubscriptionStore.categoryColorHex(for: cat)))
                        }
                    }
                    Spacer()
                    if ranked.count > 8 {
                        Button {
                            withAnimation(.spring(response: 0.36, dampingFraction: 0.85)) {
                                showAllRanked.toggle()
                            }
                        } label: {
                            Text(
                                showAllRanked
                                    ? (L10n.isChinese(lang) ? "收起" : "Show Less")
                                    : (L10n.isChinese(lang) ? "展开全部 (\(ranked.count))" : "Show All (\(ranked.count))")
                            )
                            .font(.system(size: 12, weight: .medium))
                        }
                        .buttonStyle(.link)
                    }
                }

                if ranked.isEmpty {
                    Text(L10n.t("widget.noItems", lang: lang))
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 8) {
                        ForEach(Array(visibleRanked.enumerated()), id: \.element.id) { idx, item in
                            let monthly = item.monthlyPrice(in: baseCurrency, rates: rates)
                            let displayAmount = monthly * mult
                            let ratio = maxMonthly > 0 ? monthly / maxMonthly : 0
                            let isRowHovered = hoveredRankedID == item.id

                            HStack(spacing: 13) {
                                Text("\(idx + 1)")
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundStyle(isRowHovered ? .primary : .tertiary)
                                    .frame(width: 20, alignment: .leading)

                                BrandBadgeView(item: item, size: 34)

                                VStack(alignment: .leading, spacing: 5) {
                                    HStack(alignment: .firstTextBaseline) {
                                        Text(item.name)
                                            .font(.system(size: 13.5, weight: .semibold))
                                        Spacer()
                                        Text("\(SupportedCurrency.format(displayAmount, currency: baseCurrency))\(period.shortSuffix(lang: lang))")
                                            .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                                            .monospacedDigit()
                                            .contentTransition(.numericText())
                                        if item.currency.uppercased() != baseCurrency.uppercased() || item.cycle != .monthly {
                                            Text(item.formattedOriginalPrice(lang: lang))
                                                .font(.system(size: 11.5))
                                                .foregroundStyle(.secondary)
                                        }
                                    }

                                    GeometryReader { geo in
                                        ZStack(alignment: .leading) {
                                            Capsule()
                                                .fill(Color.primary.opacity(0.055))
                                            Capsule()
                                                .fill(
                                                    LinearGradient(
                                                        colors: [item.brandAccentColor.opacity(0.75), item.brandAccentColor],
                                                        startPoint: .leading,
                                                        endPoint: .trailing
                                                    )
                                                )
                                                .frame(
                                                    width: chartProgress > 0
                                                        ? max(6, geo.size.width * CGFloat(ratio) * chartProgress)
                                                        : 0
                                                )
                                                .animation(
                                                    .timingCurve(0.16, 1.0, 0.3, 1.0, duration: 0.95).delay(Double(min(idx, 10)) * 0.04),
                                                    value: chartProgress
                                                )
                                        }
                                    }
                                    .frame(height: 6)
                                }

                                Image(systemName: "chevron.right")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(.tertiary)
                                    .opacity(isRowHovered ? 1.0 : 0.35)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .fill(isRowHovered ? Color.primary.opacity(0.055) : Color.clear)
                            )
                            .contentShape(Rectangle())
                            .onHover { hovering in
                                withAnimation(.easeOut(duration: 0.16)) {
                                    hoveredRankedID = hovering ? item.id : (hoveredRankedID == item.id ? nil : hoveredRankedID)
                                }
                            }
                            .onTapGesture {
                                viewModel.openSubscriptionForEditing(item.id)
                            }
                            .help(L10n.isChinese(lang) ? "点击编辑此订阅" : "Click to edit subscription")
                            .animation(.spring(response: 0.4, dampingFraction: 0.84), value: selectedCategory)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Pure SwiftUI Interactive Donut Chart

private struct DonutChartView: View, Animatable {
    let breakdowns: [CategoryBreakdown]
    let highlightedCategory: String?
    var progress: CGFloat
    let centerTitle: String
    let centerValue: String
    let centerSubtitle: String
    let centerAccent: Color
    let onHoverCategory: (String?) -> Void
    let onSelectCategory: (String?) -> Void

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    private struct Slice: Identifiable {
        let id: String
        let category: String
        let startFraction: CGFloat
        let endFraction: CGFloat
        let color: Color
    }

    private var slices: [Slice] {
        var cursor: CGFloat = 0
        return breakdowns.map { item in
            let start = cursor
            let end = min(1.0, cursor + CGFloat(item.share))
            cursor = end
            return Slice(
                id: item.id,
                category: item.category,
                startFraction: start,
                endFraction: end,
                color: Color(hex: item.colorHex)
            )
        }
    }

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let outerDiameter = max(40, min(size.width, size.height) - 28)
            let ringRadius = outerDiameter / 2
            let circumference = max(1, CGFloat.pi * outerDiameter)
            // Account for round stroke caps (lineWidth/2 on each end) + crisp breathing gap
            let baseCapAllowance = (22.0 + 4.5) / circumference

            ZStack {
                // Subtle outer track ring
                Circle()
                    .stroke(Color.primary.opacity(0.06), lineWidth: 23)

                // Arc-aligned gradient slices with rounded ends & soft glow
                ForEach(slices) { slice in
                    let isHighlighted = highlightedCategory == slice.category
                    let isDimmed = highlightedCategory != nil && !isHighlighted
                    let span = max(0, slice.endFraction - slice.startFraction)
                    let gap: CGFloat = slices.count > 1 ? min(baseCapAllowance, span * 0.42) : 0
                    let trimmedStart = slice.startFraction + gap * 0.5
                    let targetEnd = max(trimmedStart, slice.endFraction - gap * 0.5)
                    let currentEnd = min(targetEnd, progress)
                    let isVisible = currentEnd > trimmedStart + 0.0005

                    let sliceGradient = AngularGradient(
                        gradient: Gradient(colors: [slice.color.opacity(0.66), slice.color]),
                        center: .center,
                        startAngle: .degrees(Double(trimmedStart) * 360.0),
                        endAngle: .degrees(Double(max(trimmedStart + 0.002, targetEnd)) * 360.0)
                    )

                    Circle()
                        .trim(from: trimmedStart, to: max(trimmedStart, currentEnd))
                        .stroke(
                            sliceGradient,
                            style: StrokeStyle(lineWidth: isHighlighted ? 26.5 : 21.5, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .opacity(isVisible ? (isDimmed ? 0.30 : 1.0) : 0)
                        .scaleEffect(isHighlighted ? 1.032 : 1.0)
                        .shadow(
                            color: slice.color.opacity(isVisible ? (isHighlighted ? 0.45 : 0.22) : 0),
                            radius: isHighlighted ? 8 : 4,
                            x: 0,
                            y: 2
                        )
                }

                // Inner translucent glass ring
                Circle()
                    .fill(.ultraThinMaterial)
                    .padding(24)
                    .overlay(
                        Circle()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.38), centerAccent.opacity(0.20)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                            .padding(24)
                    )

                // Dynamic center readout
                VStack(spacing: 3) {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(centerAccent)
                            .frame(width: 6, height: 6)
                        Text(centerTitle)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Text(centerValue)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .minimumScaleFactor(0.65)
                        .lineLimit(1)

                    Text(centerSubtitle)
                        .font(.system(size: 9.5, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .padding(.horizontal, 30)
                .animation(.snappy(duration: 0.26), value: highlightedCategory)
            }
            .padding(14)
            .frame(width: size.width, height: size.height)
            .contentShape(Circle())
            .onContinuousHover(coordinateSpace: .local) { phase in
                switch phase {
                case .active(let location):
                    let hit = categoryAt(point: location, in: size, ringRadius: ringRadius)
                    onHoverCategory(hit)
                case .ended:
                    onHoverCategory(nil)
                }
            }
            .onTapGesture(coordinateSpace: .local) { location in
                let hit = categoryAt(point: location, in: size, ringRadius: ringRadius)
                if let hit {
                    onSelectCategory(hit)
                } else {
                    // Clicking the center readout clears selection
                    let dx = location.x - size.width / 2
                    let dy = location.y - size.height / 2
                    if hypot(dx, dy) < ringRadius - 18 {
                        onSelectCategory(nil)
                    }
                }
            }
        }
    }

    private func categoryAt(point: CGPoint, in size: CGSize, ringRadius: CGFloat) -> String? {
        guard !slices.isEmpty else { return nil }
        let dx = point.x - size.width / 2
        let dy = point.y - size.height / 2
        let distance = hypot(dx, dy)
        // Interactive ring band covering stroke width with comfortable tolerance
        guard distance >= ringRadius - 20, distance <= ringRadius + 18 else { return nil }

        var angle = atan2(dy, dx) + .pi / 2
        if angle < 0 { angle += 2 * .pi }
        let fraction = angle / (2 * .pi)

        if let match = slices.first(where: { fraction >= $0.startFraction && fraction < $0.endFraction }) {
            return match.category
        }
        return slices.last?.category
    }
}
