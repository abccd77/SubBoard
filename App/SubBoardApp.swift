import SwiftUI
import AppKit
import WidgetKit
import UniformTypeIdentifiers

// MARK: - Navigation Section

enum AppSection: String, CaseIterable, Identifiable, Hashable {
    case subscriptions
    case stats
    case calendar
    case settings

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .subscriptions: return "rectangle.stack.fill"
        case .stats: return "chart.pie.fill"
        case .calendar: return "calendar"
        case .settings: return "gearshape.fill"
        }
    }

    func title(lang: String) -> String {
        switch self {
        case .subscriptions: return L10n.t("nav.subscriptions", lang: lang)
        case .stats: return L10n.t("nav.stats", lang: lang)
        case .calendar: return L10n.t("nav.calendar", lang: lang)
        case .settings: return L10n.t("nav.settings", lang: lang)
        }
    }
}

// MARK: - App ViewModel

@MainActor
final class AppViewModel: ObservableObject {
    static let shared = AppViewModel()
    private static let desktopStackEnabledKey = "subboard.desktopStack.enabled.v3"
    private static let desktopStackLockedKey = "subboard.desktopStack.positionLocked.v1"

    @Published var ledger: SubscriptionLedger
    @Published var selectedSection: AppSection = .subscriptions
    @Published var pendingEditSubscriptionID: String? = nil
    @Published var statusBanner: String? = nil
    @Published var isFetchingRates: Bool = false
    @Published var showDesktopStack: Bool
    @Published var lockDesktopStackPosition: Bool

    let desktopStackController = DesktopStackWindowController()
    var openMainWindowAction: (() -> Void)?
    private var fallbackMainWindow: NSWindow?

    init() {
        self.ledger = SubscriptionStore.loadLedger()
        if UserDefaults.standard.object(forKey: Self.desktopStackEnabledKey) == nil {
            self.showDesktopStack = true
        } else {
            self.showDesktopStack = UserDefaults.standard.bool(forKey: Self.desktopStackEnabledKey)
        }
        self.lockDesktopStackPosition = UserDefaults.standard.bool(forKey: Self.desktopStackLockedKey)
    }

    func setDesktopStackVisible(_ visible: Bool) {
        showDesktopStack = visible
        UserDefaults.standard.set(visible, forKey: Self.desktopStackEnabledKey)
        desktopStackController.setVisible(visible, viewModel: self)
    }

    func setDesktopStackPositionLocked(_ locked: Bool) {
        lockDesktopStackPosition = locked
        UserDefaults.standard.set(locked, forKey: Self.desktopStackLockedKey)
        desktopStackController.setPositionLocked(locked)
    }

    func resetDesktopStackPosition() {
        if !showDesktopStack {
            setDesktopStackVisible(true)
        }
        desktopStackController.resetPosition(size: ledger.settings.desktopWidgetSize)
    }

    func openSubscriptionForEditing(_ id: String) {
        pendingEditSubscriptionID = id
        withAnimation(.spring(response: 0.36, dampingFraction: 0.85)) {
            selectedSection = .subscriptions
        }
    }

    func registerOpenWindowAction(_ action: @escaping () -> Void) {
        guard fallbackMainWindow == nil else { return }
        openMainWindowAction = action
    }

    private func existingMainWindow() -> NSWindow? {
        if let fallback = fallbackMainWindow {
            return fallback
        }
        return NSApp.windows.first { win in
            !(win is NSPanel) && win.title == "SubBoard"
        }
    }

    private func deduplicateMainWindows(keeping primary: NSWindow? = nil) {
        let mainWindows = NSApp.windows.filter { win in
            !(win is NSPanel) && win.title == "SubBoard"
        }
        guard mainWindows.count > 1 else { return }
        let keep = primary ?? fallbackMainWindow ?? mainWindows.first
        for win in mainWindows where win !== keep {
            win.orderOut(nil)
            win.close()
        }
    }

    private func bringWindowToFront(_ win: NSWindow) {
        if win.isMiniaturized {
            win.deminiaturize(nil)
        }
        NSApp.activate(ignoringOtherApps: true)
        win.orderFrontRegardless()
        win.makeKeyAndOrderFront(nil)
    }

    func openMainWindow(section: AppSection) {
        selectedSection = section

        // Always reuse an already-created main window instead of spawning a second one
        if let existing = existingMainWindow() {
            deduplicateMainWindows(keeping: existing)
            bringWindowToFront(existing)
            return
        }

        if let openAction = openMainWindowAction {
            openAction()
            NSApp.activate(ignoringOtherApps: true)
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if let win = self.existingMainWindow() {
                    self.deduplicateMainWindows(keeping: win)
                    self.bringWindowToFront(win)
                }
            }
            return
        }

        let hostingController = NSHostingController(rootView: MainContentView(viewModel: self))
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1120, height: 740),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        win.title = "SubBoard"
        win.minSize = NSSize(width: 960, height: 640)
        win.isReleasedWhenClosed = false
        win.contentViewController = hostingController
        win.center()
        fallbackMainWindow = win
        bringWindowToFront(win)
    }

    func syncDesktopStackOnLaunch() {
        desktopStackController.setVisible(showDesktopStack, viewModel: self)
    }

    var lang: String { ledger.settings.language }
    var baseCurrency: String { ledger.settings.baseCurrency }
    var rates: [String: Double] { ledger.exchangeRates }
    var snapshot: SubscriptionSnapshot { SubscriptionStore.makeSnapshot(from: ledger) }

    func reloadFromDisk() {
        ledger = SubscriptionStore.loadLedger()
    }

    func save() {
        SubscriptionStore.saveLedger(ledger)
    }

    func addOrUpdate(_ item: SubscriptionItem) {
        if let idx = ledger.subscriptions.firstIndex(where: { $0.id == item.id }) {
            ledger.subscriptions[idx] = item
        } else {
            ledger.subscriptions.append(item)
        }
        save()
    }

    func delete(id: String) {
        ledger.subscriptions.removeAll { $0.id == id }
        save()
    }

    func setShowInWidget(id: String, show: Bool) {
        guard let idx = ledger.subscriptions.firstIndex(where: { $0.id == id }) else { return }
        if ledger.subscriptions[idx].showInWidget != show {
            ledger.subscriptions[idx].showInWidget = show
            save()
        }
    }

    func updateSettings(_ mutate: (inout AppSettings) -> Void) {
        let oldSize = ledger.settings.desktopWidgetSize
        mutate(&ledger.settings)
        if ledger.settings.desktopWidgetSize != oldSize {
            desktopStackController.resize(to: ledger.settings.desktopWidgetSize)
        }
        save()
    }

    func updateExchangeRate(currency: String, rate: Double) {
        guard rate > 0 else { return }
        ledger.exchangeRates[currency.uppercased()] = rate
        save()
    }

    func resetExchangeRates() {
        ledger.exchangeRates = SupportedCurrency.defaultExchangeRates
        save()
        flashStatus(L10n.isChinese(lang) ? "已恢复最新默认汇率" : "Default exchange rates restored")
    }

    func fetchLiveExchangeRates() {
        guard !isFetchingRates else { return }
        isFetchingRates = true
        Task { @MainActor in
            defer { self.isFetchingRates = false }
            guard let url = URL(string: "https://open.er-api.com/v6/latest/CNY") else { return }
            do {
                let (data, response) = try await URLSession.shared.data(from: url)
                guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                    self.flashStatus(L10n.isChinese(self.lang) ? "获取实时汇率失败" : "Failed to fetch live rates")
                    return
                }
                struct ERResponse: Decodable {
                    let rates: [String: Double]
                }
                let decoded = try JSONDecoder().decode(ERResponse.self, from: data)
                var updated = self.ledger.exchangeRates
                updated["CNY"] = 1.0
                for curr in SupportedCurrency.allCases where curr != .CNY {
                    if let cnyToCurr = decoded.rates[curr.rawValue], cnyToCurr > 0 {
                        let toCNY = 1.0 / cnyToCurr
                        let rounded = (toCNY * 10000).rounded() / 10000
                        updated[curr.rawValue] = rounded
                    }
                }
                self.ledger.exchangeRates = updated
                self.save()
                self.flashStatus(L10n.isChinese(self.lang) ? "已同步最新实时汇率" : "Live exchange rates updated")
            } catch {
                self.flashStatus(L10n.isChinese(self.lang) ? "网络异常，未能刷新汇率" : "Network error fetching rates")
            }
        }
    }

    func resetToSampleData() {
        let currentLang = ledger.settings.language
        var sample = SubscriptionStore.sampleLedger()
        sample.settings.language = currentLang
        ledger = sample
        save()
        flashStatus(L10n.isChinese(lang) ? "已恢复示例数据并同步小组件" : "Sample data restored & synced")
    }

    func refreshWidget() {
        SubscriptionStore.saveLedger(ledger)
        SubscriptionStore.syncToWidgetContainer()
        WidgetCenter.shared.reloadAllTimelines()
        flashStatus(L10n.isChinese(lang) ? "已刷新桌面小组件" : "Desktop widget refreshed")
    }

    func handleURL(_ url: URL) {
        guard url.scheme?.lowercased() == "subboard" else { return }
        let target = (url.host ?? url.pathComponents.dropFirst().first ?? "").lowercased()
        let section: AppSection
        switch target {
        case "stats", "statistics", "charts":
            section = .stats
        case "calendar", "billing":
            section = .calendar
        case "settings", "preferences":
            section = .settings
        case "subscriptions", "list", "":
            section = .subscriptions
        default:
            section = .subscriptions
        }
        openMainWindow(section: section)
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if let win = self.existingMainWindow() {
                self.deduplicateMainWindows(keeping: win)
                self.bringWindowToFront(win)
            }
        }
    }

    func exportJSON() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "subboard-subscriptions.json"
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        do {
            let data = try encoder.encode(ledger)
            try data.write(to: url, options: [.atomic])
            flashStatus(L10n.isChinese(lang) ? "已导出 JSON 文件" : "Exported JSON successfully")
        } catch {
            flashStatus(L10n.isChinese(lang) ? "导出失败：\(error.localizedDescription)" : "Export failed: \(error.localizedDescription)")
        }
    }

    func importJSON() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            if let importedLedger = try? decoder.decode(SubscriptionLedger.self, from: data),
               !importedLedger.subscriptions.isEmpty {
                ledger = importedLedger
                save()
                flashStatus(
                    L10n.isChinese(lang)
                        ? "已导入 \(importedLedger.subscriptions.count) 项订阅"
                        : "Imported \(importedLedger.subscriptions.count) subscriptions"
                )
            } else if let importedItems = try? decoder.decode([SubscriptionItem].self, from: data) {
                for item in importedItems {
                    if let idx = ledger.subscriptions.firstIndex(where: { $0.id == item.id }) {
                        ledger.subscriptions[idx] = item
                    } else {
                        ledger.subscriptions.append(item)
                    }
                }
                save()
                flashStatus(
                    L10n.isChinese(lang)
                        ? "已合并导入 \(importedItems.count) 项订阅"
                        : "Merged \(importedItems.count) subscriptions"
                )
            } else {
                flashStatus(L10n.isChinese(lang) ? "无法识别的 JSON 格式" : "Unrecognized JSON format")
            }
        } catch {
            flashStatus(L10n.isChinese(lang) ? "导入失败：\(error.localizedDescription)" : "Import failed: \(error.localizedDescription)")
        }
    }

    func revealDataFolder() {
        let dir = SubscriptionStore.configDirectoryURL
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        NSWorkspace.shared.activateFileViewerSelecting([SubscriptionStore.primaryLedgerURL])
    }

    private func flashStatus(_ message: String) {
        statusBanner = message
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            if self.statusBanner == message {
                withAnimation(.easeOut(duration: 0.25)) {
                    self.statusBanner = nil
                }
            }
        }
    }
}

// MARK: - App Delegate (Stealth Menu Bar + Desktop Stack Resident Mode)

final class SubBoardAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        MainActor.assumeIsolated {
            AppViewModel.shared.syncDesktopStackOnLaunch()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

private extension Scene {
    func suppressedLaunchIfAvailable() -> some Scene {
        if #available(macOS 15.0, *) {
            return self.defaultLaunchBehavior(.suppressed)
        } else {
            return self
        }
    }
}

// MARK: - App Entry Point

@main
struct SubBoardApp: App {
    @NSApplicationDelegateAdaptor(SubBoardAppDelegate.self) private var appDelegate
    @StateObject private var viewModel = AppViewModel.shared

    init() {
        if CommandLine.arguments.contains("--reload-widgets") {
            SubscriptionStore.syncToWidgetContainer()
            WidgetCenter.shared.reloadAllTimelines()
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.6))
            exit(0)
        }
    }

    var body: some Scene {
        Window("SubBoard", id: "main") {
            MainContentView(viewModel: viewModel)
                .frame(minWidth: 960, minHeight: 640)
                .onOpenURL { url in
                    viewModel.handleURL(url)
                }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.willResignActiveNotification)) { _ in
                    SubscriptionStore.syncToWidgetContainer()
                    WidgetCenter.shared.reloadAllTimelines()
                }
        }
        .handlesExternalEvents(matching: Set(arrayLiteral: "*"))
        .windowStyle(.titleBar)
        .defaultSize(width: 1120, height: 740)
        .suppressedLaunchIfAvailable()

        MenuBarExtra("SubBoard", systemImage: "rectangle.stack.fill") {
            MenuBarMenuContent(viewModel: viewModel)
        }
    }
}

// MARK: - Menu Bar Resident Menu

private struct MenuBarMenuContent: View {
    @ObservedObject var viewModel: AppViewModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let lang = viewModel.lang
        let snap = viewModel.snapshot
        let monthlyText = SupportedCurrency.format(snap.monthlyTotal, currency: viewModel.baseCurrency)
            + L10n.cycleShortSuffix(.monthly, lang: lang)

        Text("SubBoard · \(monthlyText)")
            .font(.headline)

        Divider()

        Button(L10n.isChinese(lang) ? "打开账单管理" : "Open Subscriptions") {
            openMainWindow(section: .subscriptions)
        }

        Button(L10n.isChinese(lang) ? "打开统计图表" : "Open Statistics") {
            openMainWindow(section: .stats)
        }

        Button(L10n.isChinese(lang) ? "打开扣费日历" : "Open Billing Calendar") {
            openMainWindow(section: .calendar)
        }

        Button(L10n.isChinese(lang) ? "偏好设置" : "Settings") {
            openMainWindow(section: .settings)
        }

        Divider()

        Toggle(
            L10n.isChinese(lang) ? "显示桌面滚轮叠卡" : "Show Desktop Scroll Stack",
            isOn: Binding(
                get: { viewModel.showDesktopStack },
                set: { viewModel.setDesktopStackVisible($0) }
            )
        )

        Toggle(
            L10n.isChinese(lang) ? "锁定桌面位置（禁止拖动）" : "Lock Desktop Position",
            isOn: Binding(
                get: { viewModel.lockDesktopStackPosition },
                set: { viewModel.setDesktopStackPositionLocked($0) }
            )
        )

        Menu(L10n.t("settings.desktopSize", lang: lang)) {
            ForEach(DesktopWidgetSize.allCases) { sz in
                Button {
                    viewModel.updateSettings { $0.desktopWidgetSize = sz }
                } label: {
                    if viewModel.ledger.settings.desktopWidgetSize == sz {
                        Label(L10n.desktopSizeLabel(sz, lang: lang), systemImage: "checkmark")
                    } else {
                        Text(L10n.desktopSizeLabel(sz, lang: lang))
                    }
                }
            }
        }

        Menu(L10n.t("settings.displayMode", lang: lang)) {
            ForEach(WidgetDisplayMode.allCases) { mode in
                Button {
                    viewModel.updateSettings { $0.displayMode = mode }
                } label: {
                    if viewModel.ledger.settings.displayMode == mode {
                        Label(L10n.displayModeLabel(mode, lang: lang), systemImage: "checkmark")
                    } else {
                        Text(L10n.displayModeLabel(mode, lang: lang))
                    }
                }
            }
        }

        Button(L10n.isChinese(lang) ? "重置桌面叠卡位置" : "Reset Desktop Stack Position") {
            viewModel.resetDesktopStackPosition()
        }

        Button(L10n.t("nav.refreshWidget", lang: lang)) {
            viewModel.refreshWidget()
        }

        Divider()

        Button(L10n.isChinese(lang) ? "退出 SubBoard" : "Quit SubBoard") {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q")
    }

    private func openMainWindow(section: AppSection) {
        viewModel.registerOpenWindowAction { openWindow(id: "main") }
        viewModel.openMainWindow(section: section)
    }
}

// MARK: - Main NavigationSplitView

struct MainContentView: View {
    @ObservedObject var viewModel: AppViewModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            ZStack(alignment: .bottomTrailing) {
                Group {
                    switch viewModel.selectedSection {
                    case .subscriptions:
                        SubscriptionsListView(viewModel: viewModel)
                    case .stats:
                        StatsView(viewModel: viewModel)
                    case .calendar:
                        BillingCalendarView(viewModel: viewModel)
                    case .settings:
                        SettingsView(viewModel: viewModel)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(nsColor: .windowBackgroundColor))

                if let banner = viewModel.statusBanner {
                    LiquidGlassBadge {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                            Text(banner)
                                .font(.system(size: 12.5, weight: .medium))
                        }
                        .padding(.horizontal, 4)
                        .padding(.vertical, 3)
                    }
                    .shadow(color: .black.opacity(0.14), radius: 10, x: 0, y: 4)
                    .padding(20)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .navigationSplitViewColumnWidth(min: 218, ideal: 238, max: 276)
        .onAppear {
            viewModel.registerOpenWindowAction { openWindow(id: "main") }
            viewModel.syncDesktopStackOnLaunch()
        }
    }

    private var sidebar: some View {
        let lang = viewModel.lang
        let snap = viewModel.snapshot

        return VStack(spacing: 0) {
            // App header
            HStack(spacing: 11) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "#0A84FF"), Color(hex: "#5E5CE6")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Image(systemName: "rectangle.stack.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .frame(width: 34, height: 34)
                .shadow(color: Color(hex: "#0A84FF").opacity(0.35), radius: 6, x: 0, y: 3)

                VStack(alignment: .leading, spacing: 1) {
                    Text(L10n.t("app.title", lang: lang))
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .lineLimit(1)
                    Text(L10n.t("app.subtitle", lang: lang))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)
            .padding(.bottom, 12)

            List(selection: Binding<AppSection?>(
                get: { viewModel.selectedSection },
                set: { if let newValue = $0 { viewModel.selectedSection = newValue } }
            )) {
                ForEach(AppSection.allCases) { section in
                    HStack(spacing: 9) {
                        Image(systemName: section.symbolName)
                            .font(.system(size: 13.5, weight: .medium))
                            .frame(width: 18)
                        Text(section.title(lang: lang))
                            .font(.system(size: 13.5, weight: .medium))
                        Spacer()
                        if section == .subscriptions {
                            Text("\(snap.activeItems.count)")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.primary.opacity(0.07), in: Capsule())
                        }
                    }
                    .tag(section)
                    .padding(.vertical, 3)
                }
            }
            .listStyle(.sidebar)

            Divider()

            // Mini summary + Desktop Scroll Stack toggle + Refresh Widget button
            VStack(spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.t("total.monthly", lang: lang))
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(.secondary)
                        Text(SupportedCurrency.format(snap.monthlyTotal, currency: viewModel.baseCurrency))
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .monospacedDigit()
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(L10n.t("total.widgetVisible", lang: lang))
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(.secondary)
                        Text("\(snap.widgetItems.count)/\(snap.activeItems.count)")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .liquidGlassSurface(cornerRadius: 11)

                VStack(spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "square.stack.3d.down.forward.fill")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Color.accentColor)
                        Text(L10n.isChinese(lang) ? "桌面滚轮叠卡" : "Desktop Stack")
                            .font(.system(size: 11.5, weight: .medium))
                            .lineLimit(1)
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { viewModel.showDesktopStack },
                            set: { viewModel.setDesktopStackVisible($0) }
                        ))
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                    }

                    if viewModel.showDesktopStack {
                        Divider()
                            .opacity(0.5)
                        HStack(spacing: 6) {
                            Image(systemName: viewModel.lockDesktopStackPosition ? "lock.fill" : "lock.open")
                                .font(.system(size: 11))
                                .foregroundStyle(viewModel.lockDesktopStackPosition ? Color.orange : Color.secondary)
                            Text(L10n.isChinese(lang) ? "禁止移动" : "Lock Position")
                                .font(.system(size: 11.5, weight: .medium))
                                .lineLimit(1)
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { viewModel.lockDesktopStackPosition },
                                set: { viewModel.setDesktopStackPositionLocked($0) }
                            ))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.mini)
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .liquidGlassSurface(cornerRadius: 10)

                Button {
                    viewModel.refreshWidget()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 12, weight: .semibold))
                        Text(L10n.t("nav.refreshWidget", lang: lang))
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.regular)
            }
            .padding(12)
        }
    }
}
