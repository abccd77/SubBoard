import Foundation
import WidgetKit

// MARK: - Widget Flip State

public struct WidgetFlipState: Codable, Equatable, Sendable {
    public var currentIndex: Int
    public var lastFlippedAt: TimeInterval

    public init(currentIndex: Int = 0, lastFlippedAt: TimeInterval = 0) {
        self.currentIndex = currentIndex
        self.lastFlippedAt = lastFlippedAt
    }
}

// MARK: - Category Breakdown & Snapshot

public struct CategoryBreakdown: Identifiable, Hashable, Sendable {
    public var id: String { category }
    public let category: String
    public let monthlyAmount: Double
    public let share: Double
    public let count: Int
    public let colorHex: String

    public init(
        category: String,
        monthlyAmount: Double,
        share: Double,
        count: Int,
        colorHex: String
    ) {
        self.category = category
        self.monthlyAmount = monthlyAmount
        self.share = share
        self.count = count
        self.colorHex = colorHex
    }
}

public struct SubscriptionSnapshot: Sendable {
    public let ledger: SubscriptionLedger
    public let settings: AppSettings
    public let activeItems: [SubscriptionItem]
    public let widgetItems: [SubscriptionItem]
    public let monthlyTotal: Double
    public let yearlyTotal: Double
    public let categoryBreakdowns: [CategoryBreakdown]
    public let generatedAt: Date

    public init(
        ledger: SubscriptionLedger,
        settings: AppSettings,
        activeItems: [SubscriptionItem],
        widgetItems: [SubscriptionItem],
        monthlyTotal: Double,
        yearlyTotal: Double,
        categoryBreakdowns: [CategoryBreakdown],
        generatedAt: Date = Date()
    ) {
        self.ledger = ledger
        self.settings = settings
        self.activeItems = activeItems
        self.widgetItems = widgetItems
        self.monthlyTotal = monthlyTotal
        self.yearlyTotal = yearlyTotal
        self.categoryBreakdowns = categoryBreakdowns
        self.generatedAt = generatedAt
    }
}

// MARK: - Subscription Store

public enum SubscriptionStore {
    public static let widgetBundleIdentifier = "com.subboard.app.widget"

    private struct LegacyConfig: Codable {
        var data_path: String?
    }

    public static var isSandboxed: Bool {
        NSHomeDirectory().contains("/Library/Containers/")
    }

    /// Real user home directory (even when running unsandboxed; inside sandbox returns container home).
    private static var homeURL: URL {
        URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
    }

    public static var configDirectoryURL: URL {
        homeURL.appendingPathComponent(".subscriptions", isDirectory: true)
    }

    public static var configFileURL: URL {
        configDirectoryURL.appendingPathComponent("config.json", isDirectory: false)
    }

    public static var widgetDocumentsURL: URL {
        if isSandboxed {
            return FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
                ?? homeURL.appendingPathComponent("Documents", isDirectory: true)
        }
        return homeURL
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Containers", isDirectory: true)
            .appendingPathComponent(widgetBundleIdentifier, isDirectory: true)
            .appendingPathComponent("Data", isDirectory: true)
            .appendingPathComponent("Documents", isDirectory: true)
    }

    public static var widgetMirrorURL: URL {
        widgetDocumentsURL.appendingPathComponent("subscriptions.json", isDirectory: false)
    }

    public static var appSupportMirrorURL: URL {
        homeURL
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Application Support", isDirectory: true)
            .appendingPathComponent("SubBoard", isDirectory: true)
            .appendingPathComponent("subscriptions.json", isDirectory: false)
    }

    public static var widgetFlipStateURL: URL {
        widgetDocumentsURL.appendingPathComponent("widget_state.json", isDirectory: false)
    }

    /// Primary ledger path depending on sandbox environment and `~/.subscriptions/config.json`.
    public static var primaryLedgerURL: URL {
        if isSandboxed {
            return widgetMirrorURL
        }
        if let data = try? Data(contentsOf: configFileURL),
           let cfg = try? JSONDecoder().decode(LegacyConfig.self, from: data),
           let rawPath = cfg.data_path?.trimmingCharacters(in: .whitespacesAndNewlines),
           !rawPath.isEmpty {
            let expanded = (rawPath as NSString).expandingTildeInPath
            return URL(fileURLWithPath: expanded, isDirectory: false)
        }
        return configDirectoryURL.appendingPathComponent("subscriptions.json", isDirectory: false)
    }

    // MARK: - Ledger Read / Write

    public static let widgetKind = "SubBoardWidget"

    public static func loadLedger() -> SubscriptionLedger {
        let sandboxFallback = homeURL
            .appendingPathComponent("Documents", isDirectory: true)
            .appendingPathComponent("subscriptions.json", isDirectory: false)
        let candidates: [URL] = isSandboxed
            ? [widgetMirrorURL, sandboxFallback]
            : [primaryLedgerURL, appSupportMirrorURL, widgetMirrorURL]

        let decoder = JSONDecoder()
        for url in candidates {
            if let data = try? Data(contentsOf: url),
               let ledger = try? decoder.decode(SubscriptionLedger.self, from: data) {
                return ledger
            }
        }
        return sampleLedger()
    }

    public static func saveLedger(_ ledger: SubscriptionLedger) {
        var updated = ledger
        updated.version = max(updated.version, 2)
        updated.updatedAt = ISO8601DateFormatter().string(from: Date())

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(updated) else { return }

        if isSandboxed {
            writeAtomically(data, to: widgetMirrorURL)
        } else {
            writeAtomically(data, to: primaryLedgerURL)
            writeAtomically(data, to: appSupportMirrorURL)
            writeAtomically(data, to: widgetMirrorURL)
        }

        WidgetCenter.shared.reloadTimelines(ofKind: widgetKind)
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Reads the current ledger and mirrors it into the widget sandbox container, then reloads all timelines.
    public static func syncToWidgetContainer() {
        let ledger = loadLedger()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(ledger) {
            if !isSandboxed {
                writeAtomically(data, to: appSupportMirrorURL)
            }
            writeAtomically(data, to: widgetMirrorURL)
        }
        WidgetCenter.shared.reloadTimelines(ofKind: widgetKind)
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: - Widget Flip State

    public static func loadWidgetFlipState() -> WidgetFlipState {
        guard let data = try? Data(contentsOf: widgetFlipStateURL),
              let state = try? JSONDecoder().decode(WidgetFlipState.self, from: data) else {
            return WidgetFlipState()
        }
        return state
    }

    public static func saveWidgetFlipState(_ state: WidgetFlipState) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted]
        guard let data = try? encoder.encode(state) else { return }
        writeAtomically(data, to: widgetFlipStateURL)
    }

    // MARK: - Snapshot

    public static func loadSnapshot(reference: Date = Date()) -> SubscriptionSnapshot {
        let ledger = loadLedger()
        return makeSnapshot(from: ledger, reference: reference)
    }

    public static func makeSnapshot(
        from ledger: SubscriptionLedger,
        reference: Date = Date()
    ) -> SubscriptionSnapshot {
        let settings = ledger.settings
        let baseCurrency = settings.baseCurrency
        let rates = ledger.exchangeRates

        let activeItems = ledger.subscriptions.filter { $0.isActive }
        let sortedWidgetItems = activeItems
            .filter { $0.showInWidget }
            .sorted { lhs, rhs in
                let lDays = lhs.daysUntilBilling(reference: reference) ?? Int.max
                let rDays = rhs.daysUntilBilling(reference: reference) ?? Int.max
                if lDays != rDays { return lDays < rDays }
                return lhs.monthlyPrice(in: baseCurrency, rates: rates)
                    > rhs.monthlyPrice(in: baseCurrency, rates: rates)
            }

        var monthlyTotal: Double = 0.0
        var categorySums: [String: (amount: Double, count: Int)] = [:]

        for item in activeItems {
            let monthly = item.monthlyPrice(in: baseCurrency, rates: rates)
            monthlyTotal += monthly
            let key = canonicalCategory(item.category)
            let prev = categorySums[key] ?? (0.0, 0)
            categorySums[key] = (prev.amount + monthly, prev.count + 1)
        }

        let yearlyTotal = monthlyTotal * 12.0
        let breakdowns: [CategoryBreakdown] = categorySums
            .map { key, value in
                CategoryBreakdown(
                    category: key,
                    monthlyAmount: value.amount,
                    share: monthlyTotal > 0 ? value.amount / monthlyTotal : 0.0,
                    count: value.count,
                    colorHex: categoryColorHex(for: key)
                )
            }
            .sorted { $0.monthlyAmount > $1.monthlyAmount }

        return SubscriptionSnapshot(
            ledger: ledger,
            settings: settings,
            activeItems: activeItems,
            widgetItems: sortedWidgetItems,
            monthlyTotal: monthlyTotal,
            yearlyTotal: yearlyTotal,
            categoryBreakdowns: breakdowns,
            generatedAt: reference
        )
    }

    // MARK: - Sample Data

    public static func sampleLedger() -> SubscriptionLedger {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        func dateOffset(_ days: Int) -> String {
            let d = cal.date(byAdding: .day, value: days, to: today) ?? today
            return SubscriptionItem.formatDateString(d)
        }

        let items: [SubscriptionItem] = [
            SubscriptionItem(
                id: "sub_chatgpt_plus",
                name: "ChatGPT Plus",
                brandId: "chatgpt",
                category: "AI",
                price: 20.0,
                currency: "USD",
                cycle: .monthly,
                nextBilling: dateOffset(3),
                autoRenew: true,
                status: "active",
                showInWidget: true,
                channel: "Apple App Store",
                note: "日常对话与工作主力"
            ),
            SubscriptionItem(
                id: "sub_icloud_200g",
                name: "iCloud+ 200GB",
                brandId: "icloud",
                category: "Apple",
                price: 21.0,
                currency: "CNY",
                cycle: .monthly,
                nextBilling: dateOffset(7),
                autoRenew: true,
                status: "active",
                showInWidget: true,
                channel: "Apple ID",
                note: "照片与全设备云同步"
            ),
            SubscriptionItem(
                id: "sub_spotify",
                name: "Spotify Premium",
                brandId: "spotify",
                category: "Music",
                price: 11.99,
                currency: "USD",
                cycle: .monthly,
                nextBilling: dateOffset(12),
                autoRenew: true,
                status: "active",
                showInWidget: true,
                channel: "Visa",
                note: "无损音乐与播客"
            ),
            SubscriptionItem(
                id: "sub_bilibili",
                name: "哔哩哔哩大会员",
                brandId: "bilibili",
                category: "Video",
                price: 148.0,
                currency: "CNY",
                cycle: .yearly,
                nextBilling: dateOffset(19),
                autoRenew: true,
                status: "active",
                showInWidget: true,
                channel: "支付宝",
                note: "4K 高码率番剧与纪录片"
            ),
            SubscriptionItem(
                id: "sub_taobao_88vip",
                name: "淘宝 88VIP",
                brandId: "taobao_88vip",
                category: "Shopping",
                price: 88.0,
                currency: "CNY",
                cycle: .yearly,
                nextBilling: dateOffset(26),
                autoRenew: false,
                status: "active",
                showInWidget: true,
                channel: "支付宝",
                note: "含网易云音乐与优酷权益"
            )
        ]

        return SubscriptionLedger(
            version: 2,
            updatedAt: ISO8601DateFormatter().string(from: Date()),
            settings: AppSettings(),
            exchangeRates: SupportedCurrency.defaultExchangeRates,
            subscriptions: items
        )
    }

    // MARK: - Helpers

    public static func canonicalCategory(_ raw: String) -> String {
        switch raw.trimmingCharacters(in: .whitespacesAndNewlines) {
        case "AI", "AI与效率": return "AI"
        case "Music", "音乐": return "Music"
        case "Video", "影音娱乐", "视频": return "Video"
        case "Apple", "苹果生态": return "Apple"
        case "Cloud", "云服务", "云服务与开发": return "Cloud"
        case "Shopping", "购物生活", "电商生活": return "Shopping"
        case "Dev", "开发与设计": return "Dev"
        case "Social", "社交", "社交社区": return "Social"
        case "Gaming", "游戏": return "Gaming"
        case "Other", "其他", "": return "Other"
        default: return raw
        }
    }

    public static func categoryColorHex(for category: String) -> String {
        switch canonicalCategory(category) {
        case "AI": return "#10A37F"
        case "Music": return "#FA243C"
        case "Video": return "#FB7299"
        case "Apple": return "#0A84FF"
        case "Cloud": return "#5856D6"
        case "Shopping": return "#FF9500"
        case "Dev": return "#AF52DE"
        case "Social": return "#1DA1F2"
        case "Gaming": return "#30D158"
        default: return "#8E8E93"
        }
    }

    private static func writeAtomically(_ data: Data, to url: URL) {
        let dir = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        do {
            try data.write(to: url, options: [.atomic])
        } catch {
            // Fallback to direct write if cross-container atomic rename is rejected.
            try? data.write(to: url, options: [])
        }
    }
}
