import SwiftUI

struct SettingsView: View {
    @ObservedObject var viewModel: AppViewModel
    @State private var showResetConfirm: Bool = false

    private var lang: String { viewModel.lang }
    private var settings: AppSettings { viewModel.ledger.settings }

    private static let autoResetOptions: [Int] = [15, 20, 30, 60, 0]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.t("settings.title", lang: lang))
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                    Text(
                        L10n.isChinese(lang)
                            ? "所有设置更改都会即时保存并同步至 macOS 桌面小组件"
                            : "All changes save immediately and sync to your macOS desktop widget"
                    )
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                }

                // 0. Borderless Liquid Glass Desktop Scroll Stack Toggle
                settingsCard(
                    title: L10n.isChinese(lang)
                        ? "桌面滚轮叠卡 (无黑框液态玻璃)"
                        : "Desktop Scroll Stack (Liquid Glass)",
                    symbol: "square.stack.3d.down.forward.fill"
                ) {
                    HStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(
                                L10n.isChinese(lang)
                                    ? "开启悬浮在桌面的无边框 3D 液态玻璃叠卡，支持鼠标滚轮 / 触控板双指上下丝滑翻卡、点击任意卡片抽卡、拖拽摆放位置。"
                                    : "Show a zero-border floating Liquid Glass 3D card stack on your desktop with smooth trackpad/scroll-wheel flipping, click-to-pull, and drag positioning."
                            )
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { viewModel.showDesktopStack },
                            set: { viewModel.setDesktopStackVisible($0) }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)
                    }

                    Divider()

                    HStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Image(systemName: viewModel.lockDesktopStackPosition ? "lock.fill" : "lock.open")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(viewModel.lockDesktopStackPosition ? Color.orange : Color.secondary)
                                Text(L10n.isChinese(lang) ? "禁止移动（锁定桌面位置）" : "Lock Desktop Position (Disable Drag)")
                                    .font(.system(size: 13, weight: .medium))
                            }
                            Text(
                                L10n.isChinese(lang)
                                    ? "开启后无法拖动桌面贴片，防止误触位移；点击翻卡、滚轮切换与右下角快捷入口仍正常可用。"
                                    : "Prevents accidental dragging while keeping click-to-flip, scroll-wheel flipping, and quick buttons fully interactive."
                            )
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { viewModel.lockDesktopStackPosition },
                            set: { viewModel.setDesktopStackPositionLocked($0) }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)
                    }

                    Divider()

                    HStack {
                        Text(L10n.t("settings.desktopSize", lang: lang))
                            .font(.system(size: 13, weight: .medium))
                        Spacer()
                        LiquidGlassTabs(
                            options: DesktopWidgetSize.allCases.map { sz in
                                LiquidGlassTabOption(value: sz, label: L10n.desktopSizeLabel(sz, lang: lang))
                            },
                            selection: Binding(
                                get: { settings.desktopWidgetSize },
                                set: { newSize in
                                    viewModel.updateSettings { $0.desktopWidgetSize = newSize }
                                }
                            )
                        )
                    }

                    Divider()

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.t("settings.displayMode", lang: lang))
                                .font(.system(size: 13, weight: .medium))
                            Text(
                                L10n.isChinese(lang)
                                    ? "简洁模式仅保留图标、金额与倒计时；详细模式展示完整名称、分类与扣费日"
                                    : "Compact shows only icons, prices & due badge; Detailed shows full info"
                            )
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                        }
                        Spacer()
                        LiquidGlassTabs(
                            options: WidgetDisplayMode.allCases.map { mode in
                                LiquidGlassTabOption(value: mode, label: L10n.displayModeLabel(mode, lang: lang))
                            },
                            selection: Binding(
                                get: { settings.displayMode },
                                set: { newMode in
                                    viewModel.updateSettings { $0.displayMode = newMode }
                                }
                            )
                        )
                    }
                }

                // 1. Language & Widget Behavior
                settingsCard(title: L10n.t("settings.language", lang: lang), symbol: "globe") {
                    HStack {
                        Text(L10n.t("settings.language", lang: lang))
                            .font(.system(size: 13, weight: .medium))
                        Spacer()
                        LiquidGlassTabs(
                            options: [
                                LiquidGlassTabOption(value: "zh", label: "简体中文"),
                                LiquidGlassTabOption(value: "en", label: "English")
                            ],
                            selection: Binding(
                                get: { settings.language },
                                set: { newLang in
                                    viewModel.updateSettings { $0.language = newLang }
                                }
                            )
                        )
                    }

                    Divider()

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.t("settings.frontMode", lang: lang))
                                .font(.system(size: 13, weight: .medium))
                            Text(
                                L10n.isChinese(lang)
                                    ? "决定桌面小组件默认展示总计费用还是最近即将扣费项目"
                                    : "Choose whether the widget front card shows Total Summary or Next Due"
                            )
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Picker("", selection: Binding(
                            get: { settings.defaultFrontMode },
                            set: { newMode in
                                viewModel.updateSettings { $0.defaultFrontMode = newMode }
                            }
                        )) {
                            ForEach(DefaultFrontMode.allCases) { mode in
                                Text(L10n.frontModeLabel(mode, lang: lang)).tag(mode)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 240)
                    }

                    Divider()

                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.t("settings.autoReset", lang: lang))
                                .font(.system(size: 13, weight: .medium))
                            Text(
                                L10n.isChinese(lang)
                                    ? "点击翻看小组件背面卡片后，自动恢复到默认首页卡片的等待时间"
                                    : "Automatically return to the default front card after flipping"
                            )
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                        }
                        Spacer()
                        LiquidGlassTabs(
                            options: Self.autoResetOptions.map { sec in
                                LiquidGlassTabOption(value: sec, label: L10n.autoResetLabel(seconds: sec, lang: lang))
                            },
                            selection: Binding(
                                get: { Self.autoResetOptions.contains(settings.autoResetSeconds) ? settings.autoResetSeconds : 20 },
                                set: { seconds in
                                    viewModel.updateSettings { $0.autoResetSeconds = seconds }
                                }
                            )
                        )
                    }
                }

                // 2. Widget Visual Theme Picker
                settingsCard(title: L10n.t("settings.widgetTheme", lang: lang), symbol: "paintbrush.fill") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                        ForEach(WidgetTheme.allCases) { theme in
                            themeOptionCard(theme: theme, isSelected: settings.widgetTheme == theme)
                                .onTapGesture {
                                    viewModel.updateSettings { $0.widgetTheme = theme }
                                }
                        }
                    }
                }

                // 3. Base Currency & Exchange Rates
                settingsCard(title: L10n.t("settings.baseCurrency", lang: lang), symbol: "dollarsign.circle.fill") {
                    HStack {
                        Text(L10n.t("settings.baseCurrency", lang: lang))
                            .font(.system(size: 13, weight: .medium))
                        Spacer()
                        Picker("", selection: Binding(
                            get: { settings.baseCurrency },
                            set: { newCurr in
                                viewModel.updateSettings { $0.baseCurrency = newCurr }
                            }
                        )) {
                            ForEach(SupportedCurrency.allCases) { curr in
                                Text("\(curr.rawValue) (\(curr.symbol))").tag(curr.rawValue)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 160)
                    }

                    Divider()

                    HStack(spacing: 12) {
                        Text(L10n.t("settings.exchangeRates", lang: lang))
                            .font(.system(size: 13, weight: .medium))
                        Spacer()
                        Button {
                            viewModel.fetchLiveExchangeRates()
                        } label: {
                            HStack(spacing: 4) {
                                if viewModel.isFetchingRates {
                                    ProgressView()
                                        .controlSize(.mini)
                                } else {
                                    Image(systemName: "arrow.triangle.2.circlepath")
                                }
                                Text(L10n.isChinese(lang) ? "刷新实时汇率" : "Fetch Live Rates")
                            }
                        }
                        .font(.system(size: 12))
                        .buttonStyle(.link)
                        .disabled(viewModel.isFetchingRates)

                        Button(L10n.isChinese(lang) ? "恢复默认汇率" : "Reset Default Rates") {
                            viewModel.resetExchangeRates()
                        }
                        .font(.system(size: 12))
                        .buttonStyle(.link)
                    }

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                        ForEach(SupportedCurrency.allCases.filter { $0 != .CNY }) { curr in
                            ExchangeRateEditorRow(
                                currency: curr,
                                rate: viewModel.ledger.exchangeRates[curr.rawValue] ?? curr.defaultRateToCNY,
                                onCommit: { newRate in
                                    viewModel.updateExchangeRate(currency: curr.rawValue, rate: newRate)
                                }
                            )
                        }
                    }
                }

                // 4. Data & Sync
                settingsCard(title: L10n.t("settings.dataManagement", lang: lang), symbol: "externaldrive.fill") {
                    HStack(spacing: 12) {
                        Button {
                            viewModel.revealDataFolder()
                        } label: {
                            Label(L10n.t("settings.openDataFolder", lang: lang), systemImage: "folder")
                        }
                        .buttonStyle(.bordered)

                        Button {
                            viewModel.refreshWidget()
                        } label: {
                            Label(L10n.t("nav.refreshWidget", lang: lang), systemImage: "arrow.clockwise")
                        }
                        .buttonStyle(.bordered)

                        Spacer()

                        Button(role: .destructive) {
                            showResetConfirm = true
                        } label: {
                            Label(L10n.t("settings.resetSample", lang: lang), systemImage: "arrow.counterclockwise")
                        }
                        .buttonStyle(.bordered)
                    }

                    Text(SubscriptionStore.primaryLedgerURL.path)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            }
            .padding(22)
        }
        .alert(
            L10n.t("settings.resetSample", lang: lang),
            isPresented: $showResetConfirm
        ) {
            Button(L10n.t("action.cancel", lang: lang), role: .cancel) {}
            Button(L10n.t("settings.resetSample", lang: lang), role: .destructive) {
                viewModel.resetToSampleData()
            }
        } message: {
            Text(
                L10n.isChinese(lang)
                    ? "这将会用内置的示例订阅替换当前账单列表，确定继续吗？"
                    : "This will replace your current subscriptions with built-in sample data. Continue?"
            )
        }
    }

    // MARK: - Section Card Container

    private func settingsCard<Content: View>(
        title: String,
        symbol: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        LiquidGlassCard(cornerRadius: 16, padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                Label(title, systemImage: symbol)
                    .font(.system(size: 14.5, weight: .bold))
                content()
            }
        }
    }

    // MARK: - Visual Theme Card

    private func themeOptionCard(theme: WidgetTheme, isSelected: Bool) -> some View {
        HStack(spacing: 12) {
            themeMiniPreview(theme: theme)
                .frame(width: 54, height: 54)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(L10n.themeLabel(theme, lang: lang))
                        .font(.system(size: 13.5, weight: .semibold))
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(Color.accentColor)
                    }
                }
                Text(L10n.themeSubtitle(theme, lang: lang))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(
            isSelected ? Color.accentColor.opacity(0.11) : Color.primary.opacity(0.03),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(
                    isSelected ? Color.accentColor : Color.primary.opacity(0.08),
                    lineWidth: isSelected ? 1.8 : 1
                )
        )
    }

    @ViewBuilder
    private func themeMiniPreview(theme: WidgetTheme) -> some View {
        switch theme {
        case .stack:
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: "#0F2027"), Color(hex: "#10A37F")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                VStack(spacing: 3) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(Color.white.opacity(0.28))
                        .frame(width: 30, height: 5)
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(Color.white.opacity(0.45))
                        .frame(width: 36, height: 5)
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.white.opacity(0.92))
                        .frame(width: 40, height: 22)
                        .overlay(
                            Image(systemName: "rectangle.stack.fill")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Color(hex: "#10A37F"))
                        )
                }
            }
        case .dotmatrix:
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Color(hex: "#121316"))
                VStack(spacing: 4) {
                    ForEach(0..<4, id: \.self) { row in
                        HStack(spacing: 4) {
                            ForEach(0..<5, id: \.self) { col in
                                let idx = row * 5 + col
                                if idx == 6 {
                                    Circle()
                                        .strokeBorder(Color.white, lineWidth: 1.2)
                                        .frame(width: 5, height: 5)
                                } else if idx == 3 || idx == 11 || idx == 16 {
                                    Circle()
                                        .fill(idx == 3 ? Color(hex: "#10A37F") : (idx == 11 ? Color(hex: "#FB7299") : Color(hex: "#0A84FF")))
                                        .frame(width: 5, height: 5)
                                } else {
                                    Circle()
                                        .fill(Color.white.opacity(0.22))
                                        .frame(width: 4, height: 4)
                                }
                            }
                        }
                    }
                }
            }
        case .boardingpass:
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Color(hex: "#FAF8F3"))
                VStack(spacing: 0) {
                    Rectangle()
                        .fill(Color(hex: "#0A84FF"))
                        .frame(height: 15)
                        .overlay(
                            Text("PASS")
                                .font(.system(size: 7, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white)
                        )
                    Spacer(minLength: 4)
                    HStack(spacing: 0) {
                        Circle()
                            .fill(Color(nsColor: .controlBackgroundColor))
                            .frame(width: 7, height: 7)
                            .offset(x: -3.5)
                        Rectangle()
                            .fill(Color(hex: "#1C1B1A").opacity(0.22))
                            .frame(height: 1)
                        Circle()
                            .fill(Color(nsColor: .controlBackgroundColor))
                            .frame(width: 7, height: 7)
                            .offset(x: 3.5)
                    }
                    Spacer(minLength: 4)
                    HStack(spacing: 1.5) {
                        ForEach(Array([2.0, 1.0, 2.5, 1.0, 2.0, 1.5, 2.0, 1.0].enumerated()), id: \.offset) { _, w in
                            Rectangle()
                                .fill(Color(hex: "#1C1B1A").opacity(0.75))
                                .frame(width: w, height: 9)
                        }
                    }
                    .padding(.bottom, 7)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.14), lineWidth: 1)
            )
        }
    }
}

// MARK: - Exchange Rate Row

private struct ExchangeRateEditorRow: View {
    let currency: SupportedCurrency
    let rate: Double
    let onCommit: (Double) -> Void

    @State private var text: String

    init(currency: SupportedCurrency, rate: Double, onCommit: @escaping (Double) -> Void) {
        self.currency = currency
        self.rate = rate
        self.onCommit = onCommit
        _text = State(initialValue: String(format: "%.4g", rate))
    }

    var body: some View {
        HStack(spacing: 6) {
            Text("1 \(currency.rawValue)")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .frame(width: 48, alignment: .leading)
            Text("=")
                .foregroundStyle(.secondary)
            TextField("", text: $text)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 12, design: .monospaced))
                .onSubmit {
                    if let parsed = Double(text.trimmingCharacters(in: .whitespacesAndNewlines)), parsed > 0 {
                        onCommit(parsed)
                    }
                }
                .onChange(of: text) { _, newValue in
                    if let parsed = Double(newValue.trimmingCharacters(in: .whitespacesAndNewlines)), parsed > 0 {
                        onCommit(parsed)
                    }
                }
            Text("CNY")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .onChange(of: rate) { _, updated in
            let currentParsed = Double(text) ?? -1
            if abs(currentParsed - updated) > 0.00001 {
                text = String(format: "%.4g", updated)
            }
        }
    }
}
