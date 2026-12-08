import SwiftUI

struct BillingCalendarView: View {
    @ObservedObject var viewModel: AppViewModel

    @State private var displayedYear: Int
    @State private var displayedMonth: Int
    @State private var selectedDay: Int
    @State private var monthTransitionDirection: Int = 1

    init(viewModel: AppViewModel) {
        self.viewModel = viewModel
        let comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        _displayedYear = State(initialValue: comps.year ?? 2026)
        _displayedMonth = State(initialValue: comps.month ?? 1)
        _selectedDay = State(initialValue: comps.day ?? 1)
    }

    private var lang: String { viewModel.lang }
    private var baseCurrency: String { viewModel.baseCurrency }
    private var rates: [String: Double] { viewModel.rates }

    private var monthIdentity: String {
        "\(displayedYear)-\(displayedMonth)"
    }

    /// Map of day-of-month (1...31) -> active subscriptions billed on that day in `(displayedYear, displayedMonth)`.
    private var chargesByDay: [Int: [SubscriptionItem]] {
        var map: [Int: [SubscriptionItem]] = [:]
        for item in viewModel.ledger.subscriptions where item.isActive {
            for day in item.billingDatesInMonth(year: displayedYear, month: displayedMonth) {
                map[day, default: []].append(item)
            }
        }
        return map
    }

    private var monthlyOutflow: Double {
        chargesByDay.values
            .flatMap { $0 }
            .reduce(0.0) { $0 + $1.convertedPrice(to: baseCurrency, rates: rates) }
    }

    private var monthDayCount: Int {
        let cal = Calendar.current
        guard let first = cal.date(from: DateComponents(year: displayedYear, month: displayedMonth, day: 1)),
              let range = cal.range(of: .day, in: .month, for: first) else {
            return 30
        }
        return range.count
    }

    /// Leading empty cells for a Monday-first calendar grid (0...6).
    private var leadingEmptyCells: Int {
        let cal = Calendar.current
        guard let first = cal.date(from: DateComponents(year: displayedYear, month: displayedMonth, day: 1)) else {
            return 0
        }
        let weekday = cal.component(.weekday, from: first) // 1 = Sun, 2 = Mon, ..., 7 = Sat
        return (weekday + 5) % 7
    }

    private var isCurrentMonth: Bool {
        let comps = Calendar.current.dateComponents([.year, .month], from: Date())
        return comps.year == displayedYear && comps.month == displayedMonth
    }

    private var todayDayNumber: Int {
        Calendar.current.component(.day, from: Date())
    }

    var body: some View {
        let dayMap = chargesByDay
        let clampedSelected = min(selectedDay, monthDayCount)
        let selectedItems = dayMap[clampedSelected] ?? []
        let selectedDayTotal = selectedItems.reduce(0.0) { $0 + $1.convertedPrice(to: baseCurrency, rates: rates) }

        VStack(spacing: 0) {
            headerBar
            Divider()

            HStack(alignment: .top, spacing: 20) {
                // Left: Spacious 7-column calendar grid
                VStack(spacing: 14) {
                    weekdayRow
                    calendarGrid(dayMap: dayMap, selected: clampedSelected)
                        .id(monthIdentity)
                        .transition(
                            .asymmetric(
                                insertion: .move(edge: monthTransitionDirection >= 0 ? .trailing : .leading)
                                    .combined(with: .opacity),
                                removal: .move(edge: monthTransitionDirection >= 0 ? .leading : .trailing)
                                    .combined(with: .opacity)
                            )
                        )
                    Spacer(minLength: 0)
                }
                .padding(20)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.055), lineWidth: 1)
                )
                .clipped()
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                // Right: Selected Day Detail Panel
                detailPanel(day: clampedSelected, items: selectedItems, dayTotal: selectedDayTotal)
                    .frame(width: 312)
            }
            .padding(24)
        }
    }

    // MARK: - Header Bar

    private var headerBar: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.t("calendar.title", lang: lang))
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                HStack(spacing: 8) {
                    Text(L10n.t("total.monthlyOutflow", lang: lang))
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                    Text(SupportedCurrency.format(monthlyOutflow, currency: baseCurrency))
                        .font(.system(size: 14.5, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Color.accentColor)
                }
            }

            Spacer()

            HStack(spacing: 8) {
                Button {
                    shiftMonth(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 28, height: 24)
                }
                .buttonStyle(.bordered)

                Text(L10n.monthYearTitle(year: displayedYear, month: displayedMonth, lang: lang))
                    .font(.system(size: 15.5, weight: .semibold, design: .rounded))
                    .frame(minWidth: 130)

                Button {
                    shiftMonth(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 28, height: 24)
                }
                .buttonStyle(.bordered)

                Button(L10n.t("calendar.today", lang: lang)) {
                    jumpToToday()
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 18)
    }

    // MARK: - Weekday Row & Grid

    private var weekdayRow: some View {
        let headers = L10n.weekdayHeaders(lang: lang)
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 7), spacing: 10) {
            ForEach(Array(headers.enumerated()), id: \.offset) { idx, label in
                Text(label)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(idx >= 5 ? .tertiary : .secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
        }
    }

    private func calendarGrid(dayMap: [Int: [SubscriptionItem]], selected: Int) -> some View {
        let leading = leadingEmptyCells
        let totalCells = leading + monthDayCount
        let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 7)

        return LazyVGrid(columns: columns, spacing: 10) {
            ForEach(0..<totalCells, id: \.self) { index in
                if index < leading {
                    Color.clear
                        .frame(height: 82)
                } else {
                    let day = index - leading + 1
                    let items = dayMap[day] ?? []
                    let dayTotal = items.reduce(0.0) { $0 + $1.convertedPrice(to: baseCurrency, rates: rates) }
                    let isToday = isCurrentMonth && day == todayDayNumber
                    let isSelected = day == selected

                    dayCell(
                        day: day,
                        items: items,
                        dayTotal: dayTotal,
                        isToday: isToday,
                        isSelected: isSelected
                    )
                    .onTapGesture {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                            selectedDay = day
                        }
                    }
                }
            }
        }
    }

    private func dayCell(
        day: Int,
        items: [SubscriptionItem],
        dayTotal: Double,
        isToday: Bool,
        isSelected: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("\(day)")
                    .font(.system(size: 12.5, weight: isToday || isSelected ? .bold : .medium, design: .rounded))
                    .foregroundStyle(isToday ? .white : (isSelected ? Color.accentColor : .primary))
                    .frame(width: 22, height: 22)
                    .background(
                        isToday ? Color.red : Color.clear,
                        in: Circle()
                    )
                Spacer()
                if items.count > 1 {
                    Text("\(items.count)")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 0)

            if !items.isEmpty {
                // Crisp mini real app icons (15pt)
                HStack(spacing: 4) {
                    ForEach(items.prefix(3)) { item in
                        BrandBadgeView(item: item, size: 15)
                    }
                    if items.count > 3 {
                        Text("+\(items.count - 3)")
                            .font(.system(size: 9, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                }

                // Subtle daily total pill
                Text(SupportedCurrency.format(dayTotal, currency: baseCurrency))
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? .white : Color.accentColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        isSelected ? Color.accentColor : Color.accentColor.opacity(0.11),
                        in: Capsule()
                    )
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, minHeight: 82, maxHeight: 82, alignment: .topLeading)
        .background(
            isSelected
                ? Color.accentColor.opacity(0.11)
                : (items.isEmpty ? Color.primary.opacity(0.02) : Color.primary.opacity(0.045)),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(
                    isSelected ? Color.accentColor.opacity(0.85) : Color.primary.opacity(0.05),
                    lineWidth: isSelected ? 1.5 : 1
                )
        )
    }

    // MARK: - Detail Panel

    private func detailPanel(day: Int, items: [SubscriptionItem], dayTotal: Double) -> some View {
        let dateHeading = L10n.isChinese(lang)
            ? "\(displayedYear)年\(displayedMonth)月\(day)日"
            : "\(L10n.monthYearTitle(year: displayedYear, month: displayedMonth, lang: lang)) · \(day)"

        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text(dateHeading)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                HStack {
                    Text(L10n.t("total.dayOutflow", lang: lang))
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(SupportedCurrency.format(dayTotal, currency: baseCurrency))
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(items.isEmpty ? Color.secondary : Color.accentColor)
                }
            }

            Divider()

            Group {
                if items.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "checkmark.seal")
                            .font(.system(size: 32))
                            .foregroundStyle(.secondary.opacity(0.5))
                        Text(L10n.t("calendar.noChargesOnDay", lang: lang))
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.vertical, 44)
                } else {
                    ScrollView {
                        VStack(spacing: 10) {
                            ForEach(items) { item in
                                let converted = item.convertedPrice(to: baseCurrency, rates: rates)
                                VStack(alignment: .leading, spacing: 9) {
                                    HStack(spacing: 11) {
                                        BrandBadgeView(item: item, size: 34)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(item.name)
                                                .font(.system(size: 13.5, weight: .semibold))
                                                .lineLimit(1)
                                            Text(L10n.categoryLabel(item.category, lang: lang))
                                                .font(.system(size: 11.5))
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        VStack(alignment: .trailing, spacing: 2) {
                                            Text(SupportedCurrency.format(item.price, currency: item.currency))
                                                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                                .monospacedDigit()
                                            if item.currency.uppercased() != baseCurrency.uppercased() {
                                                Text("≈ \(SupportedCurrency.format(converted, currency: baseCurrency))")
                                                    .font(.system(size: 10.5))
                                                    .foregroundStyle(.secondary)
                                                    .monospacedDigit()
                                            }
                                        }
                                    }

                                    HStack(spacing: 8) {
                                        Text(
                                            item.autoRenew
                                                ? L10n.t("calendar.autoRenewOn", lang: lang)
                                                : L10n.t("calendar.autoRenewOff", lang: lang)
                                        )
                                        .font(.system(size: 10.5, weight: .medium))
                                        .foregroundStyle(item.autoRenew ? Color.green : Color.orange)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background((item.autoRenew ? Color.green : Color.orange).opacity(0.13), in: Capsule())

                                        if !item.channel.isEmpty {
                                            Text(item.channel)
                                                .font(.system(size: 11))
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                    }
                                }
                                .padding(12)
                                .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }
                    }
                }
            }
            .id("\(monthIdentity)-\(day)")
            .transition(.opacity)

            Divider()

            HStack {
                Text(L10n.t("total.monthlyOutflow", lang: lang))
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(SupportedCurrency.format(monthlyOutflow, currency: baseCurrency))
                    .font(.system(size: 14.5, weight: .bold, design: .rounded))
                    .monospacedDigit()
            }
        }
        .padding(18)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.055), lineWidth: 1)
        )
    }

    // MARK: - Month Navigation

    private func shiftMonth(by delta: Int) {
        let cal = Calendar.current
        guard let current = cal.date(from: DateComponents(year: displayedYear, month: displayedMonth, day: 1)),
              let shifted = cal.date(byAdding: .month, value: delta, to: current) else {
            return
        }
        let comps = cal.dateComponents([.year, .month], from: shifted)
        monthTransitionDirection = delta >= 0 ? 1 : -1
        withAnimation(.spring(response: 0.36, dampingFraction: 0.85)) {
            displayedYear = comps.year ?? displayedYear
            displayedMonth = comps.month ?? displayedMonth
            selectedDay = 1
        }
    }

    private func jumpToToday() {
        let comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        let targetYear = comps.year ?? displayedYear
        let targetMonth = comps.month ?? displayedMonth
        monthTransitionDirection = (targetYear * 12 + targetMonth) >= (displayedYear * 12 + displayedMonth) ? 1 : -1
        withAnimation(.spring(response: 0.36, dampingFraction: 0.85)) {
            displayedYear = targetYear
            displayedMonth = targetMonth
            selectedDay = comps.day ?? 1
        }
    }
}
