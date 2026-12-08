import SwiftUI

struct SubscriptionsListView: View {
    @ObservedObject var viewModel: AppViewModel

    @State private var searchText: String = ""
    @State private var selectedCategory: String = "ALL"
    @State private var showAddSheet: Bool = false
    @State private var editingItem: SubscriptionItem? = nil

    private var lang: String { viewModel.lang }
    private var baseCurrency: String { viewModel.baseCurrency }
    private var rates: [String: Double] { viewModel.rates }

    private var filteredItems: [SubscriptionItem] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return viewModel.ledger.subscriptions
            .filter { item in
                let matchesCat = selectedCategory == "ALL"
                    || SubscriptionStore.canonicalCategory(item.category) == selectedCategory
                guard matchesCat else { return false }
                guard !q.isEmpty else { return true }
                return item.name.lowercased().contains(q)
                    || item.category.lowercased().contains(q)
                    || item.channel.lowercased().contains(q)
                    || item.note.lowercased().contains(q)
                    || item.currency.lowercased().contains(q)
            }
            .sorted { lhs, rhs in
                if lhs.isActive != rhs.isActive { return lhs.isActive }
                let ld = lhs.daysUntilBilling() ?? Int.max
                let rd = rhs.daysUntilBilling() ?? Int.max
                if ld != rd { return ld < rd }
                return lhs.monthlyPrice(in: baseCurrency, rates: rates)
                    > rhs.monthlyPrice(in: baseCurrency, rates: rates)
            }
    }

    var body: some View {
        let snap = viewModel.snapshot

        VStack(spacing: 0) {
            headerBar(snap: snap)
            Divider()
            filterBar
            Divider()

            if filteredItems.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(filteredItems) { item in
                            SubscriptionRowCard(
                                item: item,
                                lang: lang,
                                baseCurrency: baseCurrency,
                                rates: rates,
                                onToggleWidget: { newValue in
                                    viewModel.setShowInWidget(id: item.id, show: newValue)
                                },
                                onEdit: {
                                    editingItem = item
                                },
                                onDelete: {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        viewModel.delete(id: item.id)
                                    }
                                }
                            )
                        }
                    }
                    .padding(20)
                }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            AddEditSubscriptionSheet(
                existing: nil,
                lang: lang,
                defaultCurrency: baseCurrency,
                rates: rates,
                onSave: { newItem in
                    viewModel.addOrUpdate(newItem)
                    showAddSheet = false
                },
                onCancel: {
                    showAddSheet = false
                }
            )
        }
        .sheet(item: $editingItem) { item in
            AddEditSubscriptionSheet(
                existing: item,
                lang: lang,
                defaultCurrency: baseCurrency,
                rates: rates,
                onSave: { updated in
                    viewModel.addOrUpdate(updated)
                    editingItem = nil
                },
                onCancel: {
                    editingItem = nil
                }
            )
        }
        .onAppear {
            consumePendingEdit()
        }
        .onChange(of: viewModel.pendingEditSubscriptionID) { _, _ in
            consumePendingEdit()
        }
    }

    private func consumePendingEdit() {
        guard let targetID = viewModel.pendingEditSubscriptionID else { return }
        if let item = viewModel.ledger.subscriptions.first(where: { $0.id == targetID }) {
            editingItem = item
        }
        viewModel.pendingEditSubscriptionID = nil
    }

    private func headerBar(snap: SubscriptionSnapshot) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(L10n.t("nav.subscriptions", lang: lang))
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                HStack(spacing: 12) {
                    Label(
                        "\(L10n.t("total.monthly", lang: lang)) \(SupportedCurrency.format(snap.monthlyTotal, currency: baseCurrency))",
                        systemImage: "creditcard.fill"
                    )
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.secondary)

                    Text("·")
                        .foregroundStyle(.tertiary)

                    Label(
                        "\(L10n.t("total.widgetVisible", lang: lang)) \(snap.widgetItems.count)/\(snap.activeItems.count)",
                        systemImage: "macwindow"
                    )
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Button {
                viewModel.importJSON()
            } label: {
                Label(L10n.t("action.import", lang: lang), systemImage: "square.and.arrow.down")
            }
            .buttonStyle(.bordered)

            Button {
                viewModel.exportJSON()
            } label: {
                Label(L10n.t("action.export", lang: lang), systemImage: "square.and.arrow.up")
            }
            .buttonStyle(.bordered)

            Button {
                showAddSheet = true
            } label: {
                Label(L10n.t("action.add", lang: lang), systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 16)
    }

    private var filterBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 7) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField(
                    L10n.isChinese(lang) ? "搜索订阅名称、渠道、币种…" : "Search name, channel, currency…",
                    text: $searchText
                )
                .textFieldStyle(.plain)
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .frame(maxWidth: 280)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    categoryChip(id: "ALL", label: L10n.t("field.allCategories", lang: lang))
                    ForEach(BrandCatalog.categories, id: \.self) { cat in
                        categoryChip(id: cat, label: L10n.categoryLabel(cat, lang: lang))
                    }
                }
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 10)
    }

    private func categoryChip(id: String, label: String) -> some View {
        let isSelected = selectedCategory == id
        return Button {
            selectedCategory = id
        } label: {
            Text(label)
                .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? .white : .primary)
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .background(
                    isSelected ? Color.accentColor : Color.primary.opacity(0.06),
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "rectangle.stack.badge.plus")
                .font(.system(size: 42))
                .foregroundStyle(.secondary)
            Text(L10n.t("empty.subscriptions", lang: lang))
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button {
                showAddSheet = true
            } label: {
                Label(L10n.t("action.add", lang: lang), systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(40)
    }
}

// MARK: - Subscription Row Card

private struct SubscriptionRowCard: View {
    let item: SubscriptionItem
    let lang: String
    let baseCurrency: String
    let rates: [String: Double]
    let onToggleWidget: (Bool) -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        let days = item.daysUntilBilling()
        let convertedMonthly = item.monthlyPrice(in: baseCurrency, rates: rates)
        let showConverted = item.currency.uppercased() != baseCurrency.uppercased() || item.cycle != .monthly

        HStack(spacing: 14) {
            // Paired color bar
            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                .fill(item.brandAccentColor)
                .frame(width: 4, height: 42)

            BrandBadgeView(item: item, size: 42)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(item.name)
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundStyle(item.isActive ? .primary : .secondary)

                    Text(L10n.categoryLabel(item.category, lang: lang))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(item.brandAccentColor)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(item.brandAccentColor.opacity(0.13), in: Capsule())

                    if !item.isActive {
                        Text(L10n.t("status.\(item.status.lowercased())", lang: lang))
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.primary.opacity(0.08), in: Capsule())
                    }
                }

                HStack(spacing: 10) {
                    if let nextStr = item.nextBilling, !nextStr.isEmpty {
                        Label(nextStr, systemImage: "calendar")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)

                        Text(L10n.dueBadge(days: days, lang: lang))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(dueColor(days: days))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(dueColor(days: days).opacity(0.12), in: Capsule())
                    }

                    if !item.channel.isEmpty {
                        Text(item.channel)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.tertiary)
                    }
                }
            }

            Spacer(minLength: 12)

            // Price column
            VStack(alignment: .trailing, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(SupportedCurrency.format(item.price, currency: item.currency))
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                    Text(L10n.cycleShortSuffix(item.cycle, lang: lang))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                if showConverted && item.isActive {
                    Text(
                        "≈ \(SupportedCurrency.format(convertedMonthly, currency: baseCurrency))\(L10n.cycleShortSuffix(.monthly, lang: lang))"
                    )
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                }
            }
            .frame(minWidth: 110, alignment: .trailing)

            Divider()
                .frame(height: 30)

            // Inline showInWidget toggle
            VStack(spacing: 2) {
                Toggle("", isOn: Binding(
                    get: { item.showInWidget },
                    set: { onToggleWidget($0) }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)

                Text(L10n.t("field.showInWidget", lang: lang))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            .frame(width: 78)

            // Quick Edit & Delete buttons
            HStack(spacing: 6) {
                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .font(.system(size: 12.5, weight: .medium))
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.bordered)
                .help(L10n.t("action.edit", lang: lang))

                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                        .font(.system(size: 12.5, weight: .medium))
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.bordered)
                .help(L10n.t("action.delete", lang: lang))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.055), lineWidth: 1)
        )
        .opacity(item.isActive ? 1.0 : 0.72)
    }

    private func dueColor(days: Int?) -> Color {
        guard let days else { return .secondary }
        if days <= 0 { return .red }
        if days <= 3 { return .orange }
        if days <= 7 { return .blue }
        return .secondary
    }
}

// MARK: - Add / Edit Subscription Sheet

struct AddEditSubscriptionSheet: View {
    let existing: SubscriptionItem?
    let lang: String
    let defaultCurrency: String
    let rates: [String: Double]
    let onSave: (SubscriptionItem) -> Void
    let onCancel: () -> Void

    @State private var presetQuery: String = ""
    @State private var presetCategoryFilter: String = "ALL"
    @State private var selectedTierId: String? = nil

    @State private var name: String
    @State private var brandId: String?
    @State private var category: String
    @State private var priceText: String
    @State private var currency: String
    @State private var cycle: BillingCycle
    @State private var hasNextBilling: Bool
    @State private var nextBillingDate: Date
    @State private var autoRenew: Bool
    @State private var status: String
    @State private var showInWidget: Bool
    @State private var channel: String
    @State private var note: String
    @State private var customColorHex: String
    @State private var customIconSymbol: String

    private static let colorSwatches: [String] = [
        "#10A37F", "#0A84FF", "#5E5CE6", "#AF52DE",
        "#FA243C", "#FB7299", "#FF9500", "#30D158",
        "#D49B54", "#6E6E73"
    ]

    private static let iconSuggestions: [String] = [
        "sparkles", "icloud.fill", "music.note", "play.tv.fill",
        "bag.fill", "creditcard.fill", "terminal.fill", "gamecontroller.fill",
        "bolt.fill", "star.fill", "book.fill", "shield.fill"
    ]

    init(
        existing: SubscriptionItem?,
        lang: String,
        defaultCurrency: String,
        rates: [String: Double],
        onSave: @escaping (SubscriptionItem) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.existing = existing
        self.lang = lang
        self.defaultCurrency = defaultCurrency
        self.rates = rates
        self.onSave = onSave
        self.onCancel = onCancel

        _name = State(initialValue: existing?.name ?? "")
        _brandId = State(initialValue: existing?.brandId)
        _category = State(initialValue: existing.map { SubscriptionStore.canonicalCategory($0.category) } ?? "AI")
        _priceText = State(initialValue: existing.map { Self.formatEditableNumber($0.price) } ?? "20")
        _currency = State(initialValue: existing?.currency ?? defaultCurrency)
        _cycle = State(initialValue: existing?.cycle ?? .monthly)
        _hasNextBilling = State(initialValue: existing?.nextBillingDate() != nil || existing == nil)
        _nextBillingDate = State(initialValue: existing?.nextBillingDate() ?? Calendar.current.date(byAdding: .day, value: 30, to: Date()) ?? Date())
        _autoRenew = State(initialValue: existing?.autoRenew ?? true)
        _status = State(initialValue: existing?.status ?? "active")
        _showInWidget = State(initialValue: existing?.showInWidget ?? true)
        _channel = State(initialValue: existing?.channel ?? "")
        _note = State(initialValue: existing?.note ?? "")
        _customColorHex = State(initialValue: existing?.customColorHex ?? "")
        _customIconSymbol = State(initialValue: existing?.customIconSymbol ?? "")
    }

    private static func formatEditableNumber(_ value: Double) -> String {
        if abs(value - value.rounded()) < 0.001 {
            return String(format: "%.0f", value)
        }
        return String(format: "%.2f", value)
    }

    private var filteredPresets: [BrandPreset] {
        BrandCatalog.search(presetQuery).filter { preset in
            presetCategoryFilter == "ALL" || preset.category == presetCategoryFilter
        }
    }

    private var activePreset: BrandPreset? {
        if let brandId, let exact = BrandCatalog.preset(for: brandId) {
            return exact
        }
        return BrandCatalog.match(brandId: brandId, name: name)
    }

    private var previewItem: SubscriptionItem {
        SubscriptionItem(
            id: existing?.id ?? "preview",
            name: name.isEmpty ? "SubBoard" : name,
            brandId: brandId,
            category: category,
            price: Double(priceText) ?? 0,
            currency: currency,
            cycle: cycle,
            nextBilling: hasNextBilling ? SubscriptionItem.formatDateString(nextBillingDate) : nil,
            autoRenew: autoRenew,
            status: status,
            showInWidget: showInWidget,
            channel: channel,
            note: note,
            customColorHex: customColorHex.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : customColorHex,
            customIconSymbol: customIconSymbol.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : customIconSymbol
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            // Sheet Title Bar
            HStack {
                BrandBadgeView(item: previewItem, size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(existing == nil ? L10n.t("action.addTitle", lang: lang) : L10n.t("action.editTitle", lang: lang))
                        .font(.system(size: 16, weight: .bold))
                    Text(name.isEmpty ? L10n.t("field.presetLibrary", lang: lang) : name)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(L10n.t("action.cancel", lang: lang), action: onCancel)
                    .keyboardShortcut(.cancelAction)
                Button(L10n.t("action.save", lang: lang), action: commitSave)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    presetLibrarySection
                    if let preset = activePreset, preset.tiers.count > 1 {
                        tierPickerSection(preset: preset)
                    }
                    Divider()
                    detailsFormSection
                }
                .padding(20)
            }
        }
        .frame(width: 690, height: 700)
    }

    private var presetLibrarySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(L10n.t("field.presetLibrary", lang: lang), systemImage: "square.grid.2x2.fill")
                    .font(.system(size: 13.5, weight: .semibold))
                Spacer()
                Text("\(filteredPresets.count)")
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField(L10n.t("field.searchPresets", lang: lang), text: $presetQuery)
                    .textFieldStyle(.plain)
                if !presetQuery.isEmpty {
                    Button {
                        presetQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            ChipFlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                presetFilterChip(id: "ALL", label: L10n.t("field.allCategories", lang: lang))
                ForEach(BrandCatalog.categories, id: \.self) { cat in
                    presetFilterChip(id: cat, label: L10n.categoryLabel(cat, lang: lang))
                }
            }

            if filteredPresets.isEmpty {
                Text(L10n.t("empty.search", lang: lang))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 8)
            } else {
                ScrollView(.vertical, showsIndicators: true) {
                    LazyVGrid(
                        columns: Array(repeating: GridItem(.flexible(), spacing: 9), count: 3),
                        spacing: 9
                    ) {
                        ForEach(filteredPresets) { preset in
                            let isSelected = brandId == preset.id
                            Button {
                                applyPreset(preset)
                            } label: {
                                HStack(spacing: 9) {
                                    BrandBadgeView(preset: preset, size: 30)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(preset.name)
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                        Text("\(SupportedCurrency.format(preset.defaultPrice, currency: preset.defaultCurrency))\(L10n.cycleShortSuffix(preset.defaultCycle, lang: lang))")
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(
                                    isSelected ? preset.accentColor.opacity(0.16) : Color(nsColor: .controlBackgroundColor),
                                    in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .strokeBorder(
                                            isSelected ? preset.accentColor : Color.primary.opacity(0.07),
                                            lineWidth: isSelected ? 1.5 : 1
                                        )
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(6)
                }
                .frame(height: 176)
                .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
                )
            }
        }
    }

    private func tierPickerSection(preset: BrandPreset) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                BrandBadgeView(preset: preset, size: 18)
                Text(L10n.t("tier.select", lang: lang))
                    .font(.system(size: 12.5, weight: .semibold))
                Spacer()
                Text(preset.name)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }

            ChipFlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                ForEach(preset.tiers) { tier in
                    let isSelected = selectedTierId == tier.id
                    Button {
                        applyTier(tier, preset: preset)
                    } label: {
                        HStack(spacing: 6) {
                            Text(tier.displayName(lang: lang))
                                .font(.system(size: 12, weight: .semibold))
                            Text(tier.formattedPrice(lang: lang))
                                .font(.system(size: 11.5, weight: .medium, design: .rounded))
                                .foregroundStyle(isSelected ? .white.opacity(0.9) : .secondary)
                        }
                        .foregroundStyle(isSelected ? .white : .primary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(
                            isSelected ? preset.accentColor : Color(nsColor: .controlBackgroundColor),
                            in: Capsule()
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(
                                    isSelected ? preset.accentColor : Color.primary.opacity(0.09),
                                    lineWidth: 1
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(12)
        .background(preset.accentColor.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(preset.accentColor.opacity(0.18), lineWidth: 1)
        )
    }

    private func presetFilterChip(id: String, label: String) -> some View {
        let active = presetCategoryFilter == id
        return Button {
            presetCategoryFilter = id
        } label: {
            Text(label)
                .font(.system(size: 11.5, weight: active ? .semibold : .medium))
                .foregroundStyle(active ? .white : .primary)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(active ? Color.accentColor : Color.primary.opacity(0.06), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private var detailsFormSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(L10n.t("field.customDetails", lang: lang), systemImage: "slider.horizontal.3")
                .font(.system(size: 13.5, weight: .semibold))

            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 12) {
                GridRow {
                    fieldLabel("field.name")
                    TextField("e.g. ChatGPT Plus", text: $name)
                        .textFieldStyle(.roundedBorder)
                }

                GridRow {
                    fieldLabel("field.category")
                    Picker("", selection: $category) {
                        ForEach(BrandCatalog.categories, id: \.self) { cat in
                            Text(L10n.categoryLabel(cat, lang: lang)).tag(cat)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: 220, alignment: .leading)
                }

                GridRow {
                    fieldLabel("field.price")
                    HStack(spacing: 10) {
                        TextField("20", text: $priceText)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 110)

                        Picker("", selection: Binding(
                            get: { currency },
                            set: { newCurrency in
                                let oldCurrency = currency
                                currency = newCurrency
                                if oldCurrency.uppercased() != newCurrency.uppercased() {
                                    let cleaned = priceText
                                        .trimmingCharacters(in: .whitespacesAndNewlines)
                                        .replacingOccurrences(of: ",", with: "")
                                    if let currentPrice = Double(cleaned), currentPrice > 0 {
                                        let converted = SupportedCurrency.convert(
                                            currentPrice,
                                            from: oldCurrency,
                                            to: newCurrency,
                                            rates: rates
                                        )
                                        let isZeroDecimal = SupportedCurrency(rawValue: newCurrency.uppercased())?.zeroDecimal ?? false
                                        if isZeroDecimal {
                                            priceText = String(format: "%.0f", converted.rounded())
                                        } else {
                                            priceText = Self.formatEditableNumber((converted * 100).rounded() / 100)
                                        }
                                    }
                                }
                            }
                        )) {
                            ForEach(SupportedCurrency.allCases) { curr in
                                Text("\(curr.rawValue) (\(curr.symbol))").tag(curr.rawValue)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 120)

                        Picker("", selection: $cycle) {
                            ForEach(BillingCycle.allCases) { c in
                                Text(L10n.cycleLabel(c, lang: lang)).tag(c)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 120)
                    }
                }

                GridRow {
                    fieldLabel("field.nextBilling")
                    HStack(spacing: 12) {
                        Toggle(L10n.t("field.hasNextBilling", lang: lang), isOn: $hasNextBilling)
                            .toggleStyle(.checkbox)
                        if hasNextBilling {
                            DatePicker("", selection: $nextBillingDate, displayedComponents: .date)
                                .labelsHidden()
                        }
                    }
                }

                GridRow {
                    fieldLabel("field.status")
                    HStack(spacing: 18) {
                        Picker("", selection: $status) {
                            Text(L10n.t("status.active", lang: lang)).tag("active")
                            Text(L10n.t("status.paused", lang: lang)).tag("paused")
                            Text(L10n.t("status.cancelled", lang: lang)).tag("cancelled")
                        }
                        .labelsHidden()
                        .frame(width: 130)

                        Toggle(L10n.t("field.autoRenew", lang: lang), isOn: $autoRenew)
                        Toggle(L10n.t("field.showInWidget", lang: lang), isOn: $showInWidget)
                    }
                }

                GridRow {
                    fieldLabel("field.channel")
                    TextField(L10n.isChinese(lang) ? "如 Apple ID / 支付宝 / Visa" : "e.g. Apple ID / Visa", text: $channel)
                        .textFieldStyle(.roundedBorder)
                }

                GridRow {
                    fieldLabel("field.note")
                    TextField(L10n.isChinese(lang) ? "可选备注" : "Optional note", text: $note)
                        .textFieldStyle(.roundedBorder)
                }

                GridRow {
                    fieldLabel("field.customColor")
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            ForEach(Self.colorSwatches, id: \.self) { hex in
                                Circle()
                                    .fill(Color(hex: hex))
                                    .frame(width: 20, height: 20)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(Color.primary, lineWidth: customColorHex.uppercased() == hex ? 2 : 0)
                                            .padding(-2)
                                    )
                                    .onTapGesture {
                                        customColorHex = hex
                                    }
                            }
                            if !customColorHex.isEmpty {
                                Button(L10n.isChinese(lang) ? "默认" : "Reset") {
                                    customColorHex = ""
                                }
                                .font(.system(size: 11))
                                .buttonStyle(.link)
                            }
                        }
                        TextField("#0A84FF", text: $customColorHex)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 140)
                    }
                }

                GridRow {
                    fieldLabel("field.customIcon")
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            ForEach(Self.iconSuggestions, id: \.self) { sym in
                                Button {
                                    customIconSymbol = sym
                                } label: {
                                    Image(systemName: sym)
                                        .font(.system(size: 12))
                                        .frame(width: 26, height: 26)
                                        .background(
                                            customIconSymbol == sym ? Color.accentColor.opacity(0.2) : Color.primary.opacity(0.06),
                                            in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        TextField("sparkles", text: $customIconSymbol)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 200)
                    }
                }
            }
        }
    }

    private func fieldLabel(_ key: String) -> some View {
        Text(L10n.t(key, lang: lang))
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(.secondary)
            .frame(width: 120, alignment: .trailing)
    }

    private func applyPreset(_ preset: BrandPreset) {
        brandId = preset.id
        category = preset.category
        customColorHex = ""
        customIconSymbol = ""
        if let firstTier = preset.tiers.first {
            applyTier(firstTier, preset: preset)
        } else {
            selectedTierId = nil
            name = preset.name
            priceText = Self.formatEditableNumber(preset.defaultPrice)
            currency = preset.defaultCurrency
            cycle = preset.defaultCycle
        }
    }

    private func applyTier(_ tier: BrandTier, preset: BrandPreset) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            selectedTierId = tier.id
        }
        brandId = preset.id
        name = preset.subscriptionName(for: tier, lang: lang)
        priceText = Self.formatEditableNumber(tier.price)
        currency = tier.currency
        cycle = tier.cycle
    }

    private func commitSave() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }
        let parsedPrice = Double(priceText.trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0.0
        let trimmedColor = customColorHex.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedIcon = customIconSymbol.trimmingCharacters(in: .whitespacesAndNewlines)

        let item = SubscriptionItem(
            id: existing?.id ?? "sub_\(UUID().uuidString.prefix(8).lowercased())",
            name: trimmedName,
            brandId: brandId,
            category: category,
            price: max(0, parsedPrice),
            currency: currency.uppercased(),
            cycle: cycle,
            nextBilling: hasNextBilling ? SubscriptionItem.formatDateString(nextBillingDate) : nil,
            autoRenew: autoRenew,
            status: status,
            showInWidget: showInWidget,
            channel: channel.trimmingCharacters(in: .whitespacesAndNewlines),
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            customColorHex: trimmedColor.isEmpty ? nil : trimmedColor,
            customIconSymbol: trimmedIcon.isEmpty ? nil : trimmedIcon
        )
        onSave(item)
    }
}

// MARK: - Wrapping Flow Layout for Category & Tier Chips

private struct ChipFlowLayout: Layout {
    var horizontalSpacing: CGFloat = 6
    var verticalSpacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var lineHeight: CGFloat = 0
        var usedWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > 0 && currentX + size.width > maxWidth {
                currentX = 0
                currentY += lineHeight + verticalSpacing
                lineHeight = 0
            }
            usedWidth = max(usedWidth, currentX + size.width)
            currentX += size.width + horizontalSpacing
            lineHeight = max(lineHeight, size.height)
        }
        return CGSize(width: min(usedWidth, maxWidth), height: currentY + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > bounds.minX && currentX + size.width > bounds.maxX {
                currentX = bounds.minX
                currentY += lineHeight + verticalSpacing
                lineHeight = 0
            }
            subview.place(
                at: CGPoint(x: currentX, y: currentY),
                proposal: ProposedViewSize(width: size.width, height: size.height)
            )
            currentX += size.width + horizontalSpacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}
