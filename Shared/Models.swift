import Foundation

// MARK: - Enums & Settings

public enum WidgetTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case stack
    case dotmatrix
    case boardingpass

    public var id: String { rawValue }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = (try? container.decode(String.self))?.lowercased() ?? "stack"
        switch raw {
        case "stack", "aurora", "swiss", "screentime", "reminders", "calendar":
            self = .stack
        case "dotmatrix", "hardware", "stocks", "weather":
            self = .dotmatrix
        case "boardingpass", "receipt":
            self = .boardingpass
        default:
            self = .stack
        }
    }
}

public enum DefaultFrontMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case total
    case nextDue

    public var id: String { rawValue }
}

public enum WidgetDisplayMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case compact
    case detailed

    public var id: String { rawValue }
}

public enum DesktopWidgetSize: String, Codable, CaseIterable, Identifiable, Sendable {
    case small
    case medium
    case large

    public var id: String { rawValue }
}

public enum BillingCycle: String, Codable, CaseIterable, Identifiable, Sendable {
    case monthly
    case quarterly
    case yearly
    case weekly
    case lifetime

    public var id: String { rawValue }

    /// Multiplier converting one billing period's price into a monthly equivalent.
    public var monthlyMultiplier: Double {
        switch self {
        case .monthly: return 1.0
        case .quarterly: return 1.0 / 3.0
        case .yearly: return 1.0 / 12.0
        case .weekly: return 52.0 / 12.0
        case .lifetime: return 0.0
        }
    }
}

public struct AppSettings: Codable, Equatable, Hashable, Sendable {
    public var language: String
    public var baseCurrency: String
    public var widgetTheme: WidgetTheme
    public var defaultFrontMode: DefaultFrontMode
    public var autoResetSeconds: Int
    public var displayMode: WidgetDisplayMode
    public var desktopWidgetSize: DesktopWidgetSize

    public init(
        language: String = "zh",
        baseCurrency: String = "CNY",
        widgetTheme: WidgetTheme = .stack,
        defaultFrontMode: DefaultFrontMode = .total,
        autoResetSeconds: Int = 20,
        displayMode: WidgetDisplayMode = .detailed,
        desktopWidgetSize: DesktopWidgetSize = .medium
    ) {
        self.language = language
        self.baseCurrency = baseCurrency
        self.widgetTheme = widgetTheme
        self.defaultFrontMode = defaultFrontMode
        self.autoResetSeconds = autoResetSeconds
        self.displayMode = displayMode
        self.desktopWidgetSize = desktopWidgetSize
    }

    private enum CodingKeys: String, CodingKey {
        case language
        case baseCurrency = "base_currency"
        case widgetTheme = "widget_theme"
        case defaultFrontMode = "default_front_mode"
        case autoResetSeconds = "auto_reset_seconds"
        case displayMode = "display_mode"
        case desktopWidgetSize = "desktop_widget_size"
    }

    private enum CamelKeys: String, CodingKey {
        case baseCurrency
        case widgetTheme
        case defaultFrontMode
        case autoResetSeconds
        case displayMode
        case desktopWidgetSize
    }

    public init(from decoder: Decoder) throws {
        let snake = try decoder.container(keyedBy: CodingKeys.self)
        let camel = try decoder.container(keyedBy: CamelKeys.self)

        self.language = (try? snake.decodeIfPresent(String.self, forKey: .language)) ?? "zh"
        self.baseCurrency =
            (try? snake.decodeIfPresent(String.self, forKey: .baseCurrency))
            ?? (try? camel.decodeIfPresent(String.self, forKey: .baseCurrency))
            ?? "CNY"
        self.widgetTheme =
            (try? snake.decodeIfPresent(WidgetTheme.self, forKey: .widgetTheme))
            ?? (try? camel.decodeIfPresent(WidgetTheme.self, forKey: .widgetTheme))
            ?? .stack
        self.defaultFrontMode =
            (try? snake.decodeIfPresent(DefaultFrontMode.self, forKey: .defaultFrontMode))
            ?? (try? camel.decodeIfPresent(DefaultFrontMode.self, forKey: .defaultFrontMode))
            ?? .total
        self.autoResetSeconds =
            (try? snake.decodeIfPresent(Int.self, forKey: .autoResetSeconds))
            ?? (try? camel.decodeIfPresent(Int.self, forKey: .autoResetSeconds))
            ?? 20
        self.displayMode =
            (try? snake.decodeIfPresent(WidgetDisplayMode.self, forKey: .displayMode))
            ?? (try? camel.decodeIfPresent(WidgetDisplayMode.self, forKey: .displayMode))
            ?? .detailed
        self.desktopWidgetSize =
            (try? snake.decodeIfPresent(DesktopWidgetSize.self, forKey: .desktopWidgetSize))
            ?? (try? camel.decodeIfPresent(DesktopWidgetSize.self, forKey: .desktopWidgetSize))
            ?? .medium
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(language, forKey: .language)
        try container.encode(baseCurrency, forKey: .baseCurrency)
        try container.encode(widgetTheme, forKey: .widgetTheme)
        try container.encode(defaultFrontMode, forKey: .defaultFrontMode)
        try container.encode(autoResetSeconds, forKey: .autoResetSeconds)
        try container.encode(displayMode, forKey: .displayMode)
        try container.encode(desktopWidgetSize, forKey: .desktopWidgetSize)
    }
}

// MARK: - Supported Currencies

public enum SupportedCurrency: String, Codable, CaseIterable, Identifiable, Sendable {
    case CNY
    case USD
    case HKD
    case EUR
    case GBP
    case JPY
    case TWD
    case SGD
    case KRW

    public var id: String { rawValue }

    public var symbol: String {
        switch self {
        case .CNY: return "¥"
        case .USD: return "$"
        case .HKD: return "HK$"
        case .EUR: return "€"
        case .GBP: return "£"
        case .JPY: return "¥"
        case .TWD: return "NT$"
        case .SGD: return "S$"
        case .KRW: return "₩"
        }
    }

    /// Default exchange rate to CNY (1 unit of currency = X CNY, updated 2026-12-08).
    public var defaultRateToCNY: Double {
        switch self {
        case .CNY: return 1.0
        case .USD: return 6.68
        case .HKD: return 0.853
        case .EUR: return 7.25
        case .GBP: return 8.67
        case .JPY: return 0.0416
        case .TWD: return 0.202
        case .SGD: return 5.17
        case .KRW: return 0.0051
        }
    }

    public var zeroDecimal: Bool {
        self == .JPY || self == .KRW
    }

    public static var defaultExchangeRates: [String: Double] {
        var rates: [String: Double] = [:]
        for currency in Self.allCases {
            rates[currency.rawValue] = currency.defaultRateToCNY
        }
        return rates
    }

    public static func symbol(for code: String) -> String {
        if let supported = SupportedCurrency(rawValue: code.uppercased()) {
            return supported.symbol
        }
        return code.uppercased() + " "
    }

    public static func format(_ amount: Double, currency: String, forceDecimals: Int? = nil) -> String {
        let code = currency.uppercased()
        let sym = symbol(for: code)
        let isZeroDecimal = SupportedCurrency(rawValue: code)?.zeroDecimal ?? false

        if let decimals = forceDecimals {
            return String(format: "%@%.\(decimals)f", sym, amount)
        }
        if isZeroDecimal {
            return String(format: "%@%.0f", sym, amount.rounded())
        }
        if abs(amount - amount.rounded()) < 0.005 {
            return String(format: "%@%.0f", sym, amount.rounded())
        }
        return String(format: "%@%.2f", sym, amount)
    }

    public static func convert(
        _ amount: Double,
        from sourceCurrency: String,
        to targetCurrency: String,
        rates: [String: Double]
    ) -> Double {
        let src = sourceCurrency.uppercased()
        let dst = targetCurrency.uppercased()
        if src == dst { return amount }

        let defaults = Self.defaultExchangeRates
        let srcRate = rates[src] ?? defaults[src] ?? 1.0
        let dstRate = rates[dst] ?? defaults[dst] ?? 1.0
        guard dstRate > 0 else { return amount }
        return (amount * srcRate) / dstRate
    }
}

// MARK: - Subscription Item

public struct SubscriptionItem: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var brandId: String?
    public var category: String
    public var price: Double
    public var currency: String
    public var cycle: BillingCycle
    public var nextBilling: String?
    public var autoRenew: Bool
    public var status: String
    public var showInWidget: Bool
    public var channel: String
    public var note: String
    public var customColorHex: String?
    public var customIconSymbol: String?

    public init(
        id: String = "sub_\(UUID().uuidString.prefix(8).lowercased())",
        name: String,
        brandId: String? = nil,
        category: String = "Other",
        price: Double,
        currency: String = "CNY",
        cycle: BillingCycle = .monthly,
        nextBilling: String? = nil,
        autoRenew: Bool = true,
        status: String = "active",
        showInWidget: Bool = true,
        channel: String = "",
        note: String = "",
        customColorHex: String? = nil,
        customIconSymbol: String? = nil
    ) {
        self.id = id
        self.name = name
        self.brandId = brandId
        self.category = category
        self.price = price
        self.currency = currency
        self.cycle = cycle
        self.nextBilling = nextBilling
        self.autoRenew = autoRenew
        self.status = status
        self.showInWidget = showInWidget
        self.channel = channel
        self.note = note
        self.customColorHex = customColorHex
        self.customIconSymbol = customIconSymbol
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case brandId = "brand_id"
        case category
        case price
        case currency
        case cycle
        case nextBilling = "next_billing"
        case autoRenew = "auto_renew"
        case status
        case showInWidget = "show_in_widget"
        case channel
        case note
        case customColorHex = "custom_color_hex"
        case customIconSymbol = "custom_icon_symbol"
        case legacyColor = "color"
    }

    private enum CamelKeys: String, CodingKey {
        case brandId
        case nextBilling
        case autoRenew
        case showInWidget
        case customColorHex
        case customIconSymbol
    }

    public init(from decoder: Decoder) throws {
        let snake = try decoder.container(keyedBy: CodingKeys.self)
        let camel = try decoder.container(keyedBy: CamelKeys.self)

        self.id = (try? snake.decodeIfPresent(String.self, forKey: .id))
            ?? "sub_\(UUID().uuidString.prefix(8).lowercased())"
        self.name = (try? snake.decode(String.self, forKey: .name)) ?? "Subscription"
        self.brandId =
            (try? snake.decodeIfPresent(String.self, forKey: .brandId))
            ?? (try? camel.decodeIfPresent(String.self, forKey: .brandId))
        self.category = (try? snake.decodeIfPresent(String.self, forKey: .category)) ?? "Other"
        self.price = (try? snake.decodeIfPresent(Double.self, forKey: .price)) ?? 0.0
        self.currency = ((try? snake.decodeIfPresent(String.self, forKey: .currency)) ?? "CNY").uppercased()
        self.cycle = (try? snake.decodeIfPresent(BillingCycle.self, forKey: .cycle)) ?? .monthly
        self.nextBilling =
            (try? snake.decodeIfPresent(String.self, forKey: .nextBilling))
            ?? (try? camel.decodeIfPresent(String.self, forKey: .nextBilling))
        self.autoRenew =
            (try? snake.decodeIfPresent(Bool.self, forKey: .autoRenew))
            ?? (try? camel.decodeIfPresent(Bool.self, forKey: .autoRenew))
            ?? true
        self.status = (try? snake.decodeIfPresent(String.self, forKey: .status)) ?? "active"
        self.showInWidget =
            (try? snake.decodeIfPresent(Bool.self, forKey: .showInWidget))
            ?? (try? camel.decodeIfPresent(Bool.self, forKey: .showInWidget))
            ?? true
        self.channel = (try? snake.decodeIfPresent(String.self, forKey: .channel)) ?? ""
        self.note = (try? snake.decodeIfPresent(String.self, forKey: .note)) ?? ""
        self.customColorHex =
            (try? snake.decodeIfPresent(String.self, forKey: .customColorHex))
            ?? (try? camel.decodeIfPresent(String.self, forKey: .customColorHex))
            ?? (try? snake.decodeIfPresent(String.self, forKey: .legacyColor))
        self.customIconSymbol =
            (try? snake.decodeIfPresent(String.self, forKey: .customIconSymbol))
            ?? (try? camel.decodeIfPresent(String.self, forKey: .customIconSymbol))
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encodeIfPresent(brandId, forKey: .brandId)
        try container.encode(category, forKey: .category)
        try container.encode(price, forKey: .price)
        try container.encode(currency, forKey: .currency)
        try container.encode(cycle, forKey: .cycle)
        try container.encodeIfPresent(nextBilling, forKey: .nextBilling)
        try container.encode(autoRenew, forKey: .autoRenew)
        try container.encode(status, forKey: .status)
        try container.encode(showInWidget, forKey: .showInWidget)
        try container.encode(channel, forKey: .channel)
        try container.encode(note, forKey: .note)
        try container.encodeIfPresent(customColorHex, forKey: .customColorHex)
        try container.encodeIfPresent(customIconSymbol, forKey: .customIconSymbol)
    }

    public var isActive: Bool {
        status.lowercased() == "active"
    }

    public var matchedBrand: BrandPreset? {
        BrandCatalog.match(brandId: brandId, name: name)
    }

    /// Converts the single-period price into `baseCurrency`.
    public func convertedPrice(to baseCurrency: String, rates: [String: Double]) -> Double {
        SupportedCurrency.convert(price, from: currency, to: baseCurrency, rates: rates)
    }

    /// Monthly equivalent cost in `baseCurrency`.
    public func monthlyPrice(in baseCurrency: String, rates: [String: Double]) -> Double {
        guard isActive else { return 0.0 }
        let basePrice = convertedPrice(to: baseCurrency, rates: rates)
        return basePrice * cycle.monthlyMultiplier
    }

    /// Yearly equivalent cost in `baseCurrency`.
    public func yearlyPrice(in baseCurrency: String, rates: [String: Double]) -> Double {
        monthlyPrice(in: baseCurrency, rates: rates) * 12.0
    }

    /// Formats the price in its original currency with a localized cycle suffix (e.g., "$20/月" or "$20/mo").
    public func formattedOriginalPrice(lang: String) -> String {
        let formatted = SupportedCurrency.format(price, currency: currency)
        let suffix = L10n.cycleShortSuffix(cycle, lang: lang)
        return "\(formatted)\(suffix)"
    }

    /// Parses `nextBilling` ("YYYY-MM-DD") into a local-calendar Date at start of day.
    public func nextBillingDate(reference: Date = Date()) -> Date? {
        guard let raw = nextBilling?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        let parts = raw.split(separator: "-")
        guard parts.count == 3,
              let year = Int(parts[0]),
              let month = Int(parts[1]),
              let day = Int(parts[2]) else {
            return nil
        }
        var cal = Calendar.current
        cal.timeZone = .current
        let comps = DateComponents(year: year, month: month, day: day)
        return cal.date(from: comps)
    }

    /// Whole calendar days from `reference` to `nextBillingDate`.
    public func daysUntilBilling(reference: Date = Date()) -> Int? {
        guard let target = nextBillingDate(reference: reference) else { return nil }
        let cal = Calendar.current
        let startRef = cal.startOfDay(for: reference)
        let startTarget = cal.startOfDay(for: target)
        return cal.dateComponents([.day], from: startRef, to: startTarget).day
    }

    /// Returns all day-of-month integers (1...31) on which this active subscription bills in the given `(year, month)`.
    public func billingDatesInMonth(year: Int, month: Int) -> [Int] {
        guard isActive, cycle != .lifetime, (1...12).contains(month) else {
            return []
        }
        guard let anchorDate = nextBillingDate() else {
            return []
        }

        let cal = Calendar.current
        let anchorComps = cal.dateComponents([.year, .month, .day], from: anchorDate)
        guard let anchorYear = anchorComps.year,
              let anchorMonth = anchorComps.month,
              let anchorDay = anchorComps.day else {
            return []
        }

        guard let firstOfMonth = cal.date(from: DateComponents(year: year, month: month, day: 1)),
              let dayRange = cal.range(of: .day, in: .month, for: firstOfMonth) else {
            return []
        }
        let maxDay = dayRange.count

        switch cycle {
        case .monthly:
            return [min(anchorDay, maxDay)]

        case .yearly:
            guard month == anchorMonth else { return [] }
            return [min(anchorDay, maxDay)]

        case .quarterly:
            let monthDiff = (year - anchorYear) * 12 + (month - anchorMonth)
            guard ((monthDiff % 3) + 3) % 3 == 0 else { return [] }
            return [min(anchorDay, maxDay)]

        case .weekly:
            var results: [Int] = []
            let anchorStart = cal.startOfDay(for: anchorDate)
            for day in 1...maxDay {
                if let candidate = cal.date(from: DateComponents(year: year, month: month, day: day)) {
                    let candidateStart = cal.startOfDay(for: candidate)
                    if let diff = cal.dateComponents([.day], from: anchorStart, to: candidateStart).day {
                        if ((diff % 7) + 7) % 7 == 0 {
                            results.append(day)
                        }
                    }
                }
            }
            return results

        case .lifetime:
            return []
        }
    }

    public static func formatDateString(_ date: Date) -> String {
        let cal = Calendar.current
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 2026, c.month ?? 1, c.day ?? 1)
    }
}

// MARK: - Subscription Ledger

public struct SubscriptionLedger: Codable, Equatable, Sendable {
    public var version: Int
    public var updatedAt: String
    public var settings: AppSettings
    public var exchangeRates: [String: Double]
    public var subscriptions: [SubscriptionItem]

    public init(
        version: Int = 2,
        updatedAt: String = ISO8601DateFormatter().string(from: Date()),
        settings: AppSettings = AppSettings(),
        exchangeRates: [String: Double] = SupportedCurrency.defaultExchangeRates,
        subscriptions: [SubscriptionItem] = []
    ) {
        self.version = version
        self.updatedAt = updatedAt
        self.settings = settings
        self.exchangeRates = exchangeRates
        self.subscriptions = subscriptions
    }

    private enum CodingKeys: String, CodingKey {
        case version
        case updatedAt = "updated_at"
        case baseCurrency = "base_currency"
        case settings
        case exchangeRates = "exchange_rates"
        case subscriptions
    }

    private enum CamelKeys: String, CodingKey {
        case updatedAt
        case exchangeRates
    }

    public init(from decoder: Decoder) throws {
        let snake = try decoder.container(keyedBy: CodingKeys.self)
        let camel = try decoder.container(keyedBy: CamelKeys.self)

        self.version = (try? snake.decodeIfPresent(Int.self, forKey: .version)) ?? 2
        self.updatedAt =
            (try? snake.decodeIfPresent(String.self, forKey: .updatedAt))
            ?? (try? camel.decodeIfPresent(String.self, forKey: .updatedAt))
            ?? ISO8601DateFormatter().string(from: Date())

        let legacyBaseCurrency = try? snake.decodeIfPresent(String.self, forKey: .baseCurrency)
        if let decodedSettings = try? snake.decodeIfPresent(AppSettings.self, forKey: .settings) {
            self.settings = decodedSettings
        } else {
            self.settings = AppSettings(baseCurrency: legacyBaseCurrency ?? "CNY")
        }

        var mergedRates = SupportedCurrency.defaultExchangeRates
        if let decodedRates =
            (try? snake.decodeIfPresent([String: Double].self, forKey: .exchangeRates))
            ?? (try? camel.decodeIfPresent([String: Double].self, forKey: .exchangeRates)) {
            for (k, v) in decodedRates {
                mergedRates[k.uppercased()] = v
            }
        }
        self.exchangeRates = mergedRates
        self.subscriptions = (try? snake.decodeIfPresent([SubscriptionItem].self, forKey: .subscriptions)) ?? []
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(version, forKey: .version)
        try container.encode(updatedAt, forKey: .updatedAt)
        // Mirror base_currency at top level for backward compatibility with legacy CLI scripts.
        try container.encode(settings.baseCurrency, forKey: .baseCurrency)
        try container.encode(settings, forKey: .settings)
        try container.encode(exchangeRates, forKey: .exchangeRates)
        try container.encode(subscriptions, forKey: .subscriptions)
    }
}

// MARK: - Brand Tier, Preset & Catalog

public struct BrandTier: Identifiable, Hashable, Sendable {
    public let id: String
    public let nameZh: String
    public let nameEn: String
    public let price: Double
    public let currency: String
    public let cycle: BillingCycle

    public init(
        id: String,
        nameZh: String,
        nameEn: String,
        price: Double,
        currency: String,
        cycle: BillingCycle
    ) {
        self.id = id
        self.nameZh = nameZh
        self.nameEn = nameEn
        self.price = price
        self.currency = currency
        self.cycle = cycle
    }

    public func displayName(lang: String) -> String {
        L10n.isChinese(lang) ? nameZh : nameEn
    }

    public func formattedPrice(lang: String) -> String {
        let amt = SupportedCurrency.format(price, currency: currency)
        return "\(amt)\(L10n.cycleShortSuffix(cycle, lang: lang))"
    }
}

public struct BrandPreset: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let aliases: [String]
    public let category: String
    public let defaultPrice: Double
    public let defaultCurrency: String
    public let defaultCycle: BillingCycle
    public let tiers: [BrandTier]
    public let sfSymbol: String
    public let monogram: String
    public let gradientHexes: [String]
    public let textHex: String
    public let accentHex: String

    public init(
        id: String,
        name: String,
        aliases: [String],
        category: String,
        defaultPrice: Double? = nil,
        defaultCurrency: String? = nil,
        defaultCycle: BillingCycle? = nil,
        tiers: [BrandTier] = [],
        sfSymbol: String,
        monogram: String,
        gradientHexes: [String],
        textHex: String,
        accentHex: String
    ) {
        self.id = id
        self.name = name
        self.aliases = aliases
        self.category = category
        self.tiers = tiers
        self.defaultPrice = defaultPrice ?? tiers.first?.price ?? 0
        self.defaultCurrency = defaultCurrency ?? tiers.first?.currency ?? "CNY"
        self.defaultCycle = defaultCycle ?? tiers.first?.cycle ?? .monthly
        self.sfSymbol = sfSymbol
        self.monogram = monogram
        self.gradientHexes = gradientHexes
        self.textHex = textHex
        self.accentHex = accentHex
    }

    /// Clean display name combining this preset's brand with a chosen tier (e.g., "ChatGPT Pro", "iCloud+ 200GB").
    public func subscriptionName(for tier: BrandTier, lang: String) -> String {
        let tierLabel = tier.displayName(lang: lang)
        let base: String = {
            // Strip common default tier suffixes from preset.name so "ChatGPT Plus" + "Pro" -> "ChatGPT Pro"
            let suffixes = [" Plus", " Pro", " Premium", " Advanced", " VIP", " SVIP", " 大会员", "大会员", " 88VIP", " Professional"]
            for s in suffixes where name.hasSuffix(s) {
                return String(name.dropLast(s.count))
            }
            return name
        }()
        if tierLabel.lowercased().hasPrefix(base.lowercased()) {
            return tierLabel
        }
        return "\(base) \(tierLabel)"
    }
}

public enum BrandCatalog {
    public static let categories: [String] = [
        "AI", "Social", "Music", "Video", "Apple", "Cloud", "Shopping", "Dev", "Gaming", "Other"
    ]

    public static let presets: [BrandPreset] =
        corePresets
        + expandedAIPresets
        + socialPresets
        + expandedMediaPresets
        + expandedCloudPresets
        + expandedDevPresets
        + expandedLifePresets

    private static let corePresets: [BrandPreset] = [
        // MARK: AI
        BrandPreset(
            id: "chatgpt",
            name: "ChatGPT Plus",
            aliases: ["chatgpt", "openai", "gpt", "chatgpt pro", "gpt plus"],
            category: "AI",
            tiers: [
                BrandTier(id: "plus", nameZh: "Plus", nameEn: "Plus", price: 20, currency: "USD", cycle: .monthly),
                BrandTier(id: "pro", nameZh: "Pro", nameEn: "Pro", price: 200, currency: "USD", cycle: .monthly),
                BrandTier(id: "team", nameZh: "Team", nameEn: "Team", price: 25, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "sparkles",
            monogram: "G",
            gradientHexes: ["#0F2027", "#184E43", "#10A37F"],
            textHex: "#FFFFFF",
            accentHex: "#10A37F"
        ),
        BrandPreset(
            id: "claude",
            name: "Claude Pro",
            aliases: ["claude", "anthropic", "claude max"],
            category: "AI",
            tiers: [
                BrandTier(id: "pro", nameZh: "Pro", nameEn: "Pro", price: 20, currency: "USD", cycle: .monthly),
                BrandTier(id: "max_5x", nameZh: "Max 5x", nameEn: "Max 5x", price: 100, currency: "USD", cycle: .monthly),
                BrandTier(id: "max_20x", nameZh: "Max 20x", nameEn: "Max 20x", price: 200, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "sun.max.fill",
            monogram: "C",
            gradientHexes: ["#3A2418", "#8C4D32", "#D97757"],
            textHex: "#FFFFFF",
            accentHex: "#D97757"
        ),
        BrandPreset(
            id: "cursor",
            name: "Cursor Pro",
            aliases: ["cursor", "cursor ai", "cursor pro", "cursor ultra"],
            category: "AI",
            tiers: [
                BrandTier(id: "pro", nameZh: "Pro", nameEn: "Pro", price: 20, currency: "USD", cycle: .monthly),
                BrandTier(id: "pro_plus", nameZh: "Pro+", nameEn: "Pro+", price: 60, currency: "USD", cycle: .monthly),
                BrandTier(id: "ultra", nameZh: "Ultra", nameEn: "Ultra", price: 200, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "cursorarrow.rays",
            monogram: "Cu",
            gradientHexes: ["#11131A", "#222738", "#4F6BFF"],
            textHex: "#FFFFFF",
            accentHex: "#4F6BFF"
        ),
        BrandPreset(
            id: "gemini",
            name: "Google Gemini",
            aliases: ["gemini", "google ai", "gemini advanced", "google one ai", "google ai pro", "google ai ultra"],
            category: "AI",
            tiers: [
                BrandTier(id: "ai_pro", nameZh: "Google AI Pro", nameEn: "Google AI Pro", price: 19.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "ai_ultra", nameZh: "Google AI Ultra", nameEn: "Google AI Ultra", price: 249.99, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "sparkle",
            monogram: "Ge",
            gradientHexes: ["#1A237E", "#4285F4", "#9B72CB"],
            textHex: "#FFFFFF",
            accentHex: "#4285F4"
        ),
        BrandPreset(
            id: "midjourney",
            name: "Midjourney",
            aliases: ["midjourney", "mj"],
            category: "AI",
            tiers: [
                BrandTier(id: "basic", nameZh: "Basic 基础版", nameEn: "Basic", price: 10, currency: "USD", cycle: .monthly),
                BrandTier(id: "standard", nameZh: "Standard 标准版", nameEn: "Standard", price: 30, currency: "USD", cycle: .monthly),
                BrandTier(id: "pro", nameZh: "Pro 专业版", nameEn: "Pro", price: 60, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "paintpalette.fill",
            monogram: "MJ",
            gradientHexes: ["#17153B", "#2E236C", "#6C4AB6"],
            textHex: "#FFFFFF",
            accentHex: "#8B5CF6"
        ),

        // MARK: Apple
        BrandPreset(
            id: "apple_one",
            name: "Apple One",
            aliases: ["apple one", "appleone"],
            category: "Apple",
            tiers: [
                BrandTier(id: "individual", nameZh: "个人版", nameEn: "Individual", price: 19.95, currency: "USD", cycle: .monthly),
                BrandTier(id: "family", nameZh: "家庭版", nameEn: "Family", price: 25.95, currency: "USD", cycle: .monthly),
                BrandTier(id: "premier", nameZh: "尊享版", nameEn: "Premier", price: 37.95, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "apple.logo",
            monogram: "A1",
            gradientHexes: ["#1D1D1F", "#3A3A3C", "#636366"],
            textHex: "#FFFFFF",
            accentHex: "#0A84FF"
        ),
        BrandPreset(
            id: "icloud",
            name: "iCloud+",
            aliases: ["icloud", "icloud+", "icloud 50gb", "icloud 200gb", "icloud 2tb", "苹果云"],
            category: "Apple",
            defaultPrice: 21,
            defaultCurrency: "CNY",
            defaultCycle: .monthly,
            tiers: [
                BrandTier(id: "50gb", nameZh: "50GB", nameEn: "50GB", price: 6, currency: "CNY", cycle: .monthly),
                BrandTier(id: "200gb", nameZh: "200GB", nameEn: "200GB", price: 21, currency: "CNY", cycle: .monthly),
                BrandTier(id: "2tb", nameZh: "2TB", nameEn: "2TB", price: 68, currency: "CNY", cycle: .monthly),
                BrandTier(id: "6tb", nameZh: "6TB", nameEn: "6TB", price: 208, currency: "CNY", cycle: .monthly)
            ],
            sfSymbol: "icloud.fill",
            monogram: "iC",
            gradientHexes: ["#1E4E8C", "#2E7CF6", "#64B5F6"],
            textHex: "#FFFFFF",
            accentHex: "#2E7CF6"
        ),
        BrandPreset(
            id: "apple_music",
            name: "Apple Music",
            aliases: ["apple music", "苹果音乐"],
            category: "Music",
            tiers: [
                BrandTier(id: "individual", nameZh: "个人版", nameEn: "Individual", price: 11, currency: "CNY", cycle: .monthly),
                BrandTier(id: "student", nameZh: "学生版", nameEn: "Student", price: 6, currency: "CNY", cycle: .monthly),
                BrandTier(id: "family", nameZh: "家庭版", nameEn: "Family", price: 17, currency: "CNY", cycle: .monthly)
            ],
            sfSymbol: "music.note",
            monogram: "AM",
            gradientHexes: ["#7A1226", "#D92646", "#FA586A"],
            textHex: "#FFFFFF",
            accentHex: "#FA243C"
        ),

        // MARK: Music
        BrandPreset(
            id: "spotify",
            name: "Spotify Premium",
            aliases: ["spotify", "spotify premium", "声破天"],
            category: "Music",
            tiers: [
                BrandTier(id: "individual", nameZh: "个人版", nameEn: "Individual", price: 11.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "student", nameZh: "学生版", nameEn: "Student", price: 5.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "family", nameZh: "家庭版", nameEn: "Family", price: 19.99, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "waveform",
            monogram: "Sp",
            gradientHexes: ["#0B2E19", "#13733A", "#1DB954"],
            textHex: "#FFFFFF",
            accentHex: "#1DB954"
        ),
        BrandPreset(
            id: "netease_music",
            name: "网易云音乐",
            aliases: ["netease", "netease cloud music", "网易云", "网易云音乐", "黑胶vip"],
            category: "Music",
            tiers: [
                BrandTier(id: "vip", nameZh: "黑胶 VIP", nameEn: "Vinyl VIP", price: 15, currency: "CNY", cycle: .monthly),
                BrandTier(id: "svip", nameZh: "黑胶 SVIP", nameEn: "Vinyl SVIP", price: 28, currency: "CNY", cycle: .monthly)
            ],
            sfSymbol: "opticaldisc.fill",
            monogram: "云",
            gradientHexes: ["#5C0B0B", "#B81414", "#E62E2E"],
            textHex: "#FFFFFF",
            accentHex: "#E62E2E"
        ),
        BrandPreset(
            id: "qq_music",
            name: "QQ音乐",
            aliases: ["qq music", "qq音乐", "绿钻", "超级会员"],
            category: "Music",
            tiers: [
                BrandTier(id: "green", nameZh: "豪华绿钻", nameEn: "Green VIP", price: 15, currency: "CNY", cycle: .monthly),
                BrandTier(id: "svip", nameZh: "超级会员 SVIP", nameEn: "Super VIP", price: 28, currency: "CNY", cycle: .monthly)
            ],
            sfSymbol: "music.quarternote.3",
            monogram: "Q",
            gradientHexes: ["#0A3D2C", "#169868", "#31C27C"],
            textHex: "#FFFFFF",
            accentHex: "#31C27C"
        ),

        // MARK: Video
        BrandPreset(
            id: "netflix",
            name: "Netflix",
            aliases: ["netflix", "奈飞", "网飞"],
            category: "Video",
            defaultPrice: 17.99,
            defaultCurrency: "USD",
            defaultCycle: .monthly,
            tiers: [
                BrandTier(id: "ads", nameZh: "广告版", nameEn: "Standard w/ Ads", price: 7.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "standard", nameZh: "标准版", nameEn: "Standard", price: 17.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "premium", nameZh: "高级 4K", nameEn: "Premium 4K", price: 24.99, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "film.fill",
            monogram: "N",
            gradientHexes: ["#1A0507", "#8B0B14", "#E50914"],
            textHex: "#FFFFFF",
            accentHex: "#E50914"
        ),
        BrandPreset(
            id: "youtube",
            name: "YouTube Premium",
            aliases: ["youtube", "youtube premium", "ytb", "油管"],
            category: "Video",
            tiers: [
                BrandTier(id: "individual", nameZh: "个人版", nameEn: "Individual", price: 13.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "family", nameZh: "家庭版", nameEn: "Family", price: 22.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "student", nameZh: "学生版", nameEn: "Student", price: 7.99, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "play.rectangle.fill",
            monogram: "YT",
            gradientHexes: ["#2B0606", "#B30000", "#FF0000"],
            textHex: "#FFFFFF",
            accentHex: "#FF0000"
        ),
        BrandPreset(
            id: "disney_plus",
            name: "Disney+",
            aliases: ["disney", "disney+", "迪士尼"],
            category: "Video",
            tiers: [
                BrandTier(id: "basic", nameZh: "广告基础版", nameEn: "Basic w/ Ads", price: 9.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "premium", nameZh: "无广告高级版", nameEn: "Premium", price: 15.99, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "wand.and.stars",
            monogram: "D+",
            gradientHexes: ["#071236", "#113CCF", "#3578E5"],
            textHex: "#FFFFFF",
            accentHex: "#113CCF"
        ),
        BrandPreset(
            id: "bilibili",
            name: "哔哩哔哩大会员",
            aliases: ["bilibili", "b站", "哔哩哔哩", "大会员", "超级大会员"],
            category: "Video",
            tiers: [
                BrandTier(id: "vip", nameZh: "大会员", nameEn: "Big VIP", price: 148, currency: "CNY", cycle: .yearly),
                BrandTier(id: "svip", nameZh: "超级大会员", nameEn: "Super VIP", price: 238, currency: "CNY", cycle: .yearly)
            ],
            sfSymbol: "tv.fill",
            monogram: "B",
            gradientHexes: ["#6B1839", "#D8487E", "#FB7299"],
            textHex: "#FFFFFF",
            accentHex: "#FB7299"
        ),
        BrandPreset(
            id: "iqiyi",
            name: "爱奇艺 VIP",
            aliases: ["iqiyi", "爱奇艺", "黄金vip", "白金vip"],
            category: "Video",
            tiers: [
                BrandTier(id: "gold", nameZh: "黄金 VIP (手机端)", nameEn: "Gold VIP", price: 25, currency: "CNY", cycle: .monthly),
                BrandTier(id: "platinum", nameZh: "白金 VIP (全端含TV)", nameEn: "Platinum TV", price: 35, currency: "CNY", cycle: .monthly)
            ],
            sfSymbol: "play.circle.fill",
            monogram: "奇",
            gradientHexes: ["#073B1A", "#00A63E", "#00CC4C"],
            textHex: "#FFFFFF",
            accentHex: "#00CC4C"
        ),
        BrandPreset(
            id: "tencent_video",
            name: "腾讯视频 VIP",
            aliases: ["tencent video", "腾讯视频", "腾讯vip", "超级影视"],
            category: "Video",
            tiers: [
                BrandTier(id: "vip", nameZh: "普通 VIP (手机端)", nameEn: "Standard VIP", price: 25, currency: "CNY", cycle: .monthly),
                BrandTier(id: "svip", nameZh: "SVIP (全端含TV)", nameEn: "SVIP + TV", price: 35, currency: "CNY", cycle: .monthly)
            ],
            sfSymbol: "play.tv.fill",
            monogram: "腾",
            gradientHexes: ["#142850", "#1E6FD9", "#FF8C1A"],
            textHex: "#FFFFFF",
            accentHex: "#FF8C1A"
        ),
        BrandPreset(
            id: "youku",
            name: "优酷 VIP",
            aliases: ["youku", "优酷", "酷喵"],
            category: "Video",
            tiers: [
                BrandTier(id: "vip", nameZh: "普通 VIP (手机端)", nameEn: "Standard VIP", price: 25, currency: "CNY", cycle: .monthly),
                BrandTier(id: "svip", nameZh: "SVIP 酷喵 (全端含TV)", nameEn: "SVIP + TV", price: 35, currency: "CNY", cycle: .monthly)
            ],
            sfSymbol: "video.fill",
            monogram: "优",
            gradientHexes: ["#0E2F5A", "#1589FF", "#38C0FF"],
            textHex: "#FFFFFF",
            accentHex: "#1589FF"
        ),
        BrandPreset(
            id: "mango_tv",
            name: "芒果TV",
            aliases: ["mango", "mango tv", "芒果", "芒果tv"],
            category: "Video",
            tiers: [
                BrandTier(id: "vip", nameZh: "PC移动 VIP", nameEn: "Mobile VIP", price: 22, currency: "CNY", cycle: .monthly),
                BrandTier(id: "svip", nameZh: "全屏 SVIP (含TV)", nameEn: "All-Screen SVIP", price: 35, currency: "CNY", cycle: .monthly)
            ],
            sfSymbol: "sparkles.tv.fill",
            monogram: "芒",
            gradientHexes: ["#5C2800", "#D96600", "#FF8500"],
            textHex: "#FFFFFF",
            accentHex: "#FF8500"
        ),

        // MARK: Shopping
        BrandPreset(
            id: "taobao_88vip",
            name: "淘宝 88VIP",
            aliases: ["taobao", "88vip", "淘宝", "淘宝88vip", "阿里88vip"],
            category: "Shopping",
            tiers: [
                BrandTier(id: "life", nameZh: "88VIP 生活卡", nameEn: "88VIP Life", price: 88, currency: "CNY", cycle: .yearly),
                BrandTier(id: "all", nameZh: "88VIP 全能卡", nameEn: "88VIP All-in-One", price: 168, currency: "CNY", cycle: .yearly)
            ],
            sfSymbol: "bag.fill",
            monogram: "88",
            gradientHexes: ["#3B2611", "#8C5A2B", "#D49B54"],
            textHex: "#FFFFFF",
            accentHex: "#D49B54"
        ),
        BrandPreset(
            id: "jd_plus",
            name: "京东 Plus",
            aliases: ["jd", "jd plus", "京东", "京东plus"],
            category: "Shopping",
            tiers: [
                BrandTier(id: "standard", nameZh: "京典年卡", nameEn: "Classic Yearly", price: 99, currency: "CNY", cycle: .yearly),
                BrandTier(id: "joint", nameZh: "联名年卡", nameEn: "Bundle Yearly", price: 148, currency: "CNY", cycle: .yearly)
            ],
            sfSymbol: "shippingbox.fill",
            monogram: "JD",
            gradientHexes: ["#4A0912", "#A81326", "#E1251B"],
            textHex: "#FFFFFF",
            accentHex: "#E1251B"
        ),

        // MARK: Cloud
        BrandPreset(
            id: "baidu_netdisk",
            name: "百度网盘 SVIP",
            aliases: ["baidu", "baidu netdisk", "百度网盘", "度盘"],
            category: "Cloud",
            defaultPrice: 25,
            defaultCurrency: "CNY",
            defaultCycle: .monthly,
            tiers: [
                BrandTier(id: "vip", nameZh: "普通会员", nameEn: "Standard VIP", price: 10, currency: "CNY", cycle: .monthly),
                BrandTier(id: "svip", nameZh: "超级会员 SVIP", nameEn: "Super VIP", price: 25, currency: "CNY", cycle: .monthly)
            ],
            sfSymbol: "externaldrive.fill.badge.icloud",
            monogram: "百",
            gradientHexes: ["#0B256B", "#165DFF", "#4E8CFF"],
            textHex: "#FFFFFF",
            accentHex: "#165DFF"
        ),
        BrandPreset(
            id: "quark_drive",
            name: "夸克网盘 SVIP",
            aliases: ["quark", "quark drive", "夸克", "夸克网盘"],
            category: "Cloud",
            defaultPrice: 19,
            defaultCurrency: "CNY",
            defaultCycle: .monthly,
            tiers: [
                BrandTier(id: "vip", nameZh: "普通会员", nameEn: "Standard VIP", price: 9.9, currency: "CNY", cycle: .monthly),
                BrandTier(id: "svip", nameZh: "超级会员 SVIP", nameEn: "Super VIP", price: 19, currency: "CNY", cycle: .monthly)
            ],
            sfSymbol: "cloud.fill",
            monogram: "夸",
            gradientHexes: ["#1E1B5E", "#3B38D1", "#6D72FF"],
            textHex: "#FFFFFF",
            accentHex: "#4F54FF"
        ),
        BrandPreset(
            id: "dropbox",
            name: "Dropbox Plus",
            aliases: ["dropbox"],
            category: "Cloud",
            tiers: [
                BrandTier(id: "plus", nameZh: "Plus (2TB)", nameEn: "Plus (2TB)", price: 11.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "essentials", nameZh: "Essentials (3TB)", nameEn: "Essentials (3TB)", price: 19.99, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "archivebox.fill",
            monogram: "Db",
            gradientHexes: ["#00266B", "#0061FF", "#4DA1FF"],
            textHex: "#FFFFFF",
            accentHex: "#0061FF"
        ),
        BrandPreset(
            id: "onepassword",
            name: "1Password",
            aliases: ["1password", "onepassword", "密码管理"],
            category: "Cloud",
            tiers: [
                BrandTier(id: "individual", nameZh: "个人版", nameEn: "Individual", price: 35.88, currency: "USD", cycle: .yearly),
                BrandTier(id: "families", nameZh: "家庭版 (5人)", nameEn: "Families (5)", price: 59.88, currency: "USD", cycle: .yearly)
            ],
            sfSymbol: "key.fill",
            monogram: "1P",
            gradientHexes: ["#0B2545", "#1A65C2", "#3FA9F5"],
            textHex: "#FFFFFF",
            accentHex: "#1A8CFF"
        ),

        // MARK: Dev & Productivity
        BrandPreset(
            id: "notion",
            name: "Notion Plus",
            aliases: ["notion", "notion ai"],
            category: "Dev",
            tiers: [
                BrandTier(id: "plus", nameZh: "Plus", nameEn: "Plus", price: 10, currency: "USD", cycle: .monthly),
                BrandTier(id: "business", nameZh: "Business", nameEn: "Business", price: 18, currency: "USD", cycle: .monthly),
                BrandTier(id: "plus_ai", nameZh: "Plus + AI", nameEn: "Plus + AI", price: 20, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "doc.text.fill",
            monogram: "N",
            gradientHexes: ["#1C1C1E", "#2C2C2E", "#48484A"],
            textHex: "#FFFFFF",
            accentHex: "#6E6E73"
        ),
        BrandPreset(
            id: "figma",
            name: "Figma Professional",
            aliases: ["figma"],
            category: "Dev",
            tiers: [
                BrandTier(id: "pro", nameZh: "Professional", nameEn: "Professional", price: 15, currency: "USD", cycle: .monthly),
                BrandTier(id: "org", nameZh: "Organization", nameEn: "Organization", price: 45, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "square.on.circle.fill",
            monogram: "Fi",
            gradientHexes: ["#2B124C", "#7B2CBF", "#A259FF"],
            textHex: "#FFFFFF",
            accentHex: "#A259FF"
        ),
        BrandPreset(
            id: "github_copilot",
            name: "GitHub Copilot",
            aliases: ["github", "copilot", "github copilot"],
            category: "Dev",
            tiers: [
                BrandTier(id: "pro", nameZh: "Pro", nameEn: "Pro", price: 10, currency: "USD", cycle: .monthly),
                BrandTier(id: "pro_plus", nameZh: "Pro+", nameEn: "Pro+", price: 39, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "chevron.left.forwardslash.chevron.right",
            monogram: "GH",
            gradientHexes: ["#0D1117", "#1F2937", "#3B4A62"],
            textHex: "#FFFFFF",
            accentHex: "#6E7681"
        ),
        BrandPreset(
            id: "adobe_cc",
            name: "Adobe Creative Cloud",
            aliases: ["adobe", "adobe cc", "photoshop", "creative cloud"],
            category: "Dev",
            defaultPrice: 59.99,
            defaultCurrency: "USD",
            defaultCycle: .monthly,
            tiers: [
                BrandTier(id: "photo", nameZh: "摄影计划 (PS+LR)", nameEn: "Photography", price: 19.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "single", nameZh: "单应用计划", nameEn: "Single App", price: 22.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "all_apps", nameZh: "全套应用 All Apps", nameEn: "All Apps", price: 59.99, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "paintbrush.pointed.fill",
            monogram: "Ai",
            gradientHexes: ["#4A0404", "#B80000", "#FF0000"],
            textHex: "#FFFFFF",
            accentHex: "#FA0F00"
        ),
        BrandPreset(
            id: "microsoft_365",
            name: "Microsoft 365",
            aliases: ["microsoft", "microsoft 365", "office 365", "office", "微软365"],
            category: "Dev",
            tiers: [
                BrandTier(id: "personal", nameZh: "个人版", nameEn: "Personal", price: 398, currency: "CNY", cycle: .yearly),
                BrandTier(id: "family", nameZh: "家庭版 (6人)", nameEn: "Family (6)", price: 498, currency: "CNY", cycle: .yearly)
            ],
            sfSymbol: "square.grid.2x2.fill",
            monogram: "M3",
            gradientHexes: ["#1E1E5C", "#464EB8", "#7B83EB"],
            textHex: "#FFFFFF",
            accentHex: "#464EB8"
        ),

        // MARK: Gaming
        BrandPreset(
            id: "xbox_game_pass",
            name: "Xbox Game Pass",
            aliases: ["xbox", "xgp", "game pass", "xbox game pass"],
            category: "Gaming",
            defaultPrice: 11.99,
            defaultCurrency: "USD",
            defaultCycle: .monthly,
            tiers: [
                BrandTier(id: "core", nameZh: "Core", nameEn: "Core", price: 9.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "pc", nameZh: "PC Game Pass", nameEn: "PC", price: 11.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "ultimate", nameZh: "Ultimate 终极版", nameEn: "Ultimate", price: 19.99, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "gamecontroller.fill",
            monogram: "XB",
            gradientHexes: ["#0A3310", "#107C10", "#2FB344"],
            textHex: "#FFFFFF",
            accentHex: "#107C10"
        ),
        BrandPreset(
            id: "ps_plus",
            name: "PlayStation Plus",
            aliases: ["ps plus", "ps+", "playstation", "playstation plus", "psn"],
            category: "Gaming",
            tiers: [
                BrandTier(id: "essential", nameZh: "基础 Essential", nameEn: "Essential", price: 79.99, currency: "USD", cycle: .yearly),
                BrandTier(id: "extra", nameZh: "升级 Extra", nameEn: "Extra", price: 134.99, currency: "USD", cycle: .yearly),
                BrandTier(id: "deluxe", nameZh: "尊贵 Deluxe", nameEn: "Deluxe", price: 159.99, currency: "USD", cycle: .yearly)
            ],
            sfSymbol: "dpad.fill",
            monogram: "PS",
            gradientHexes: ["#001B4D", "#00439C", "#0070D1"],
            textHex: "#FFFFFF",
            accentHex: "#0070D1"
        )
    ]

    private static let expandedAIPresets: [BrandPreset] = [
        // MARK: Expanded Global & Domestic AI
        BrandPreset(
            id: "perplexity",
            name: "Perplexity Pro",
            aliases: ["perplexity", "pplx", "perplexity pro", "perplexity max"],
            category: "AI",
            tiers: [
                BrandTier(id: "pro", nameZh: "Pro 月付", nameEn: "Pro Monthly", price: 20, currency: "USD", cycle: .monthly),
                BrandTier(id: "pro_yearly", nameZh: "Pro 年付", nameEn: "Pro Yearly", price: 200, currency: "USD", cycle: .yearly),
                BrandTier(id: "max", nameZh: "Max", nameEn: "Max", price: 200, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "magnifyingglass.circle.fill",
            monogram: "PX",
            gradientHexes: ["#0B2228", "#164E5B", "#20B2AA"],
            textHex: "#FFFFFF",
            accentHex: "#20B2AA"
        ),
        BrandPreset(
            id: "grok",
            name: "SuperGrok",
            aliases: ["grok", "supergrok", "xai", "x.ai"],
            category: "AI",
            tiers: [
                BrandTier(id: "supergrok", nameZh: "SuperGrok", nameEn: "SuperGrok", price: 30, currency: "USD", cycle: .monthly),
                BrandTier(id: "heavy", nameZh: "SuperGrok Heavy", nameEn: "Heavy", price: 300, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "sparkles",
            monogram: "GK",
            gradientHexes: ["#0B0B0D", "#23252C", "#484D5C"],
            textHex: "#FFFFFF",
            accentHex: "#1D1D1F"
        ),
        BrandPreset(
            id: "poe",
            name: "Poe",
            aliases: ["poe", "quora poe"],
            category: "AI",
            tiers: [
                BrandTier(id: "monthly", nameZh: "标准月付", nameEn: "Monthly", price: 19.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "yearly", nameZh: "标准年付", nameEn: "Yearly", price: 199.99, currency: "USD", cycle: .yearly)
            ],
            sfSymbol: "bubble.left.and.bubble.right.fill",
            monogram: "PO",
            gradientHexes: ["#1E1B4B", "#4F46E5", "#7C3AED"],
            textHex: "#FFFFFF",
            accentHex: "#5B5CE6"
        ),
        BrandPreset(
            id: "windsurf",
            name: "Windsurf",
            aliases: ["windsurf", "codeium", "windsurf pro"],
            category: "AI",
            tiers: [
                BrandTier(id: "pro", nameZh: "Pro", nameEn: "Pro", price: 15, currency: "USD", cycle: .monthly),
                BrandTier(id: "ultimate", nameZh: "Pro Ultimate", nameEn: "Pro Ultimate", price: 60, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "wind",
            monogram: "WS",
            gradientHexes: ["#071B26", "#0B4F6C", "#09B6A2"],
            textHex: "#FFFFFF",
            accentHex: "#09B6A2"
        ),
        BrandPreset(
            id: "kimi",
            name: "Kimi",
            aliases: ["kimi", "moonshot", "月之暗面"],
            category: "AI",
            tiers: [
                BrandTier(id: "monthly", nameZh: "连续包月", nameEn: "Monthly", price: 19, currency: "CNY", cycle: .monthly),
                BrandTier(id: "pro", nameZh: "专业版", nameEn: "Pro", price: 99, currency: "CNY", cycle: .monthly)
            ],
            sfSymbol: "moon.stars.fill",
            monogram: "KM",
            gradientHexes: ["#111827", "#1F2937", "#3B82F6"],
            textHex: "#FFFFFF",
            accentHex: "#2563EB"
        ),
        BrandPreset(
            id: "doubao",
            name: "豆包 / 扣子",
            aliases: ["doubao", "coze", "豆包", "扣子", "字节"],
            category: "AI",
            tiers: [
                BrandTier(id: "doubao_vip", nameZh: "豆包会员", nameEn: "Doubao VIP", price: 25, currency: "CNY", cycle: .monthly),
                BrandTier(id: "coze_pro", nameZh: "扣子专业版", nameEn: "Coze Pro", price: 69, currency: "CNY", cycle: .monthly)
            ],
            sfSymbol: "sparkles",
            monogram: "豆",
            gradientHexes: ["#0F2C59", "#1D5DFF", "#60A5FA"],
            textHex: "#FFFFFF",
            accentHex: "#1D5DFF"
        )
    ]

    private static let socialPresets: [BrandPreset] = [
        // MARK: Social & Community
        BrandPreset(
            id: "x_premium",
            name: "X Premium",
            aliases: ["x", "twitter", "x premium", "x.com", "推特", "蓝标", "小蓝鸟"],
            category: "Social",
            defaultPrice: 8,
            defaultCurrency: "USD",
            defaultCycle: .monthly,
            tiers: [
                BrandTier(id: "basic", nameZh: "Basic 基础版", nameEn: "Basic", price: 3, currency: "USD", cycle: .monthly),
                BrandTier(id: "premium", nameZh: "Premium 蓝标", nameEn: "Premium", price: 8, currency: "USD", cycle: .monthly),
                BrandTier(id: "premium_plus", nameZh: "Premium+ 无广告", nameEn: "Premium+", price: 40, currency: "USD", cycle: .monthly),
                BrandTier(id: "premium_yearly", nameZh: "Premium 年付", nameEn: "Premium Yearly", price: 84, currency: "USD", cycle: .yearly)
            ],
            sfSymbol: "xmark.seal.fill",
            monogram: "X",
            gradientHexes: ["#09090B", "#18181B", "#3F3F46"],
            textHex: "#FFFFFF",
            accentHex: "#1D9BF0"
        ),
        BrandPreset(
            id: "telegram",
            name: "Telegram Premium",
            aliases: ["telegram", "tg", "电报", "纸飞机"],
            category: "Social",
            tiers: [
                BrandTier(id: "monthly", nameZh: "月付", nameEn: "Monthly", price: 4.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "yearly", nameZh: "年付", nameEn: "Yearly", price: 35.99, currency: "USD", cycle: .yearly)
            ],
            sfSymbol: "paperplane.fill",
            monogram: "TG",
            gradientHexes: ["#0A4C7A", "#229ED9", "#54B9E8"],
            textHex: "#FFFFFF",
            accentHex: "#229ED9"
        ),
        BrandPreset(
            id: "discord",
            name: "Discord Nitro",
            aliases: ["discord", "nitro", "discord nitro"],
            category: "Social",
            defaultPrice: 9.99,
            defaultCurrency: "USD",
            defaultCycle: .monthly,
            tiers: [
                BrandTier(id: "basic", nameZh: "Nitro Basic", nameEn: "Nitro Basic", price: 2.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "nitro", nameZh: "Nitro 月付", nameEn: "Nitro", price: 9.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "nitro_yearly", nameZh: "Nitro 年付", nameEn: "Nitro Yearly", price: 99.99, currency: "USD", cycle: .yearly)
            ],
            sfSymbol: "headphones.circle.fill",
            monogram: "DC",
            gradientHexes: ["#2B2D6E", "#5865F2", "#7983F5"],
            textHex: "#FFFFFF",
            accentHex: "#5865F2"
        ),
        BrandPreset(
            id: "linkedin",
            name: "LinkedIn Premium",
            aliases: ["linkedin", "领英"],
            category: "Social",
            tiers: [
                BrandTier(id: "career", nameZh: "Career 求职版", nameEn: "Career", price: 29.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "business", nameZh: "Business 商务版", nameEn: "Business", price: 59.99, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "briefcase.fill",
            monogram: "in",
            gradientHexes: ["#003366", "#0A66C2", "#378FE9"],
            textHex: "#FFFFFF",
            accentHex: "#0A66C2"
        ),
        BrandPreset(
            id: "reddit",
            name: "Reddit Premium",
            aliases: ["reddit", "红迪"],
            category: "Social",
            tiers: [
                BrandTier(id: "monthly", nameZh: "月付", nameEn: "Monthly", price: 5.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "yearly", nameZh: "年付", nameEn: "Yearly", price: 49.99, currency: "USD", cycle: .yearly)
            ],
            sfSymbol: "flame.fill",
            monogram: "RD",
            gradientHexes: ["#7A1D00", "#FF4500", "#FF6A33"],
            textHex: "#FFFFFF",
            accentHex: "#FF4500"
        ),
        BrandPreset(
            id: "zhihu",
            name: "知乎盐选",
            aliases: ["zhihu", "知乎", "盐选", "盐选会员"],
            category: "Social",
            tiers: [
                BrandTier(id: "monthly", nameZh: "连续包月", nameEn: "Monthly", price: 19, currency: "CNY", cycle: .monthly),
                BrandTier(id: "yearly", nameZh: "年卡", nameEn: "Yearly", price: 198, currency: "CNY", cycle: .yearly)
            ],
            sfSymbol: "text.book.closed.fill",
            monogram: "知",
            gradientHexes: ["#003D99", "#0066FF", "#4D94FF"],
            textHex: "#FFFFFF",
            accentHex: "#0066FF"
        ),
        BrandPreset(
            id: "weibo",
            name: "微博会员",
            aliases: ["weibo", "微博", "微博svip", "svip"],
            category: "Social",
            tiers: [
                BrandTier(id: "vip", nameZh: "VIP 月卡", nameEn: "VIP", price: 12, currency: "CNY", cycle: .monthly),
                BrandTier(id: "svip", nameZh: "SVIP 月卡", nameEn: "SVIP", price: 25, currency: "CNY", cycle: .monthly),
                BrandTier(id: "svip_yearly", nameZh: "SVIP 年卡", nameEn: "SVIP Yearly", price: 218, currency: "CNY", cycle: .yearly)
            ],
            sfSymbol: "eye.circle.fill",
            monogram: "微",
            gradientHexes: ["#8F1117", "#E6162D", "#FF8200"],
            textHex: "#FFFFFF",
            accentHex: "#E6162D"
        )
    ]

    private static let expandedMediaPresets: [BrandPreset] = [
        // MARK: Expanded Video & Audio
        BrandPreset(
            id: "apple_tv",
            name: "Apple TV+",
            aliases: ["apple tv", "apple tv+", "appletv"],
            category: "Apple",
            tiers: [
                BrandTier(id: "monthly", nameZh: "月付", nameEn: "Monthly", price: 9.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "yearly", nameZh: "年付", nameEn: "Yearly", price: 99, currency: "USD", cycle: .yearly)
            ],
            sfSymbol: "appletv.fill",
            monogram: "TV",
            gradientHexes: ["#0C0C0E", "#1C1C1E", "#3A3A3C"],
            textHex: "#FFFFFF",
            accentHex: "#1D1D1F"
        ),
        BrandPreset(
            id: "hbo_max",
            name: "Max (HBO)",
            aliases: ["max", "hbo", "hbo max"],
            category: "Video",
            defaultPrice: 16.99,
            defaultCurrency: "USD",
            defaultCycle: .monthly,
            tiers: [
                BrandTier(id: "ads", nameZh: "含广告", nameEn: "With Ads", price: 9.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "standard", nameZh: "标准无广告", nameEn: "Standard", price: 16.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "ultimate", nameZh: "Ultimate 4K", nameEn: "Ultimate", price: 20.99, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "play.tv.fill",
            monogram: "MX",
            gradientHexes: ["#040B3C", "#002BE7", "#3D63FF"],
            textHex: "#FFFFFF",
            accentHex: "#002BE7"
        ),
        BrandPreset(
            id: "ximalaya",
            name: "喜马拉雅 VIP",
            aliases: ["ximalaya", "喜马拉雅", "喜马"],
            category: "Music",
            tiers: [
                BrandTier(id: "monthly", nameZh: "连续包月", nameEn: "Monthly", price: 20, currency: "CNY", cycle: .monthly),
                BrandTier(id: "yearly", nameZh: "年卡", nameEn: "Yearly", price: 198, currency: "CNY", cycle: .yearly)
            ],
            sfSymbol: "waveform.circle.fill",
            monogram: "喜",
            gradientHexes: ["#8F2A11", "#F86442", "#FF8A65"],
            textHex: "#FFFFFF",
            accentHex: "#F86442"
        ),
        BrandPreset(
            id: "qishui_music",
            name: "汽水音乐 VIP",
            aliases: ["qishui", "汽水", "汽水音乐", "抖音音乐"],
            category: "Music",
            tiers: [
                BrandTier(id: "monthly", nameZh: "连续包月", nameEn: "Monthly", price: 8, currency: "CNY", cycle: .monthly),
                BrandTier(id: "yearly", nameZh: "年卡", nameEn: "Yearly", price: 88, currency: "CNY", cycle: .yearly)
            ],
            sfSymbol: "music.note",
            monogram: "汽",
            gradientHexes: ["#0B2E26", "#00D084", "#34F5C5"],
            textHex: "#FFFFFF",
            accentHex: "#00C875"
        ),
        BrandPreset(
            id: "kugou_music",
            name: "酷狗音乐 VIP",
            aliases: ["kugou", "酷狗", "酷狗音乐"],
            category: "Music",
            tiers: [
                BrandTier(id: "vip", nameZh: "豪华 VIP", nameEn: "Luxury VIP", price: 15, currency: "CNY", cycle: .monthly),
                BrandTier(id: "svip", nameZh: "超级 VIP", nameEn: "Super VIP", price: 25, currency: "CNY", cycle: .monthly)
            ],
            sfSymbol: "music.quarternote.3",
            monogram: "酷",
            gradientHexes: ["#003D80", "#0080FF", "#4DA6FF"],
            textHex: "#FFFFFF",
            accentHex: "#0080FF"
        )
    ]

    private static let expandedCloudPresets: [BrandPreset] = [
        // MARK: Expanded Cloud & Security
        BrandPreset(
            id: "google_one",
            name: "Google One",
            aliases: ["google one", "google drive", "谷歌云盘", "google storage"],
            category: "Cloud",
            defaultPrice: 2.99,
            defaultCurrency: "USD",
            defaultCycle: .monthly,
            tiers: [
                BrandTier(id: "100gb", nameZh: "100GB", nameEn: "100GB", price: 1.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "200gb", nameZh: "200GB", nameEn: "200GB", price: 2.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "2tb", nameZh: "2TB", nameEn: "2TB", price: 9.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "ai_2tb", nameZh: "AI Premium 2TB", nameEn: "AI Premium 2TB", price: 19.99, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "icloud.fill",
            monogram: "G1",
            gradientHexes: ["#1A4E8A", "#4285F4", "#34A853"],
            textHex: "#FFFFFF",
            accentHex: "#4285F4"
        ),
        BrandPreset(
            id: "aliyun_drive",
            name: "阿里云盘",
            aliases: ["aliyun", "aliyundrive", "阿里云盘", "阿里网盘"],
            category: "Cloud",
            tiers: [
                BrandTier(id: "vip", nameZh: "VIP 月卡", nameEn: "VIP", price: 18, currency: "CNY", cycle: .monthly),
                BrandTier(id: "svip", nameZh: "SVIP 月卡", nameEn: "SVIP", price: 28, currency: "CNY", cycle: .monthly),
                BrandTier(id: "svip_yearly", nameZh: "SVIP 年卡", nameEn: "SVIP Yearly", price: 288, currency: "CNY", cycle: .yearly)
            ],
            sfSymbol: "externaldrive.badge.icloud",
            monogram: "阿",
            gradientHexes: ["#2E1E78", "#635BFF", "#8C85FF"],
            textHex: "#FFFFFF",
            accentHex: "#635BFF"
        ),
        BrandPreset(
            id: "pan_115",
            name: "115 网盘",
            aliases: ["115", "115网盘", "115生活"],
            category: "Cloud",
            tiers: [
                BrandTier(id: "yearly", nameZh: "年费 VIP", nameEn: "Yearly VIP", price: 500, currency: "CNY", cycle: .yearly),
                BrandTier(id: "monthly", nameZh: "月费 VIP", nameEn: "Monthly VIP", price: 58, currency: "CNY", cycle: .monthly)
            ],
            sfSymbol: "cloud.fill",
            monogram: "115",
            gradientHexes: ["#0B3A78", "#1677FF", "#4096FF"],
            textHex: "#FFFFFF",
            accentHex: "#1677FF"
        ),
        BrandPreset(
            id: "bitwarden",
            name: "Bitwarden",
            aliases: ["bitwarden", "密码管理"],
            category: "Cloud",
            tiers: [
                BrandTier(id: "premium", nameZh: "个人 Premium", nameEn: "Premium", price: 10, currency: "USD", cycle: .yearly),
                BrandTier(id: "families", nameZh: "家庭版 Families", nameEn: "Families", price: 40, currency: "USD", cycle: .yearly)
            ],
            sfSymbol: "lock.shield.fill",
            monogram: "BW",
            gradientHexes: ["#0B2D6E", "#175DDC", "#4A84F0"],
            textHex: "#FFFFFF",
            accentHex: "#175DDC"
        )
    ]

    private static let expandedDevPresets: [BrandPreset] = [
        // MARK: Expanded Dev, Design & Productivity
        BrandPreset(
            id: "canva",
            name: "Canva Pro",
            aliases: ["canva", "可画", "canva pro"],
            category: "Dev",
            tiers: [
                BrandTier(id: "pro", nameZh: "Pro 月付", nameEn: "Pro Monthly", price: 15, currency: "USD", cycle: .monthly),
                BrandTier(id: "pro_yearly", nameZh: "Pro 年付", nameEn: "Pro Yearly", price: 120, currency: "USD", cycle: .yearly),
                BrandTier(id: "cn_yearly", nameZh: "国内版年付", nameEn: "CN Yearly", price: 299, currency: "CNY", cycle: .yearly)
            ],
            sfSymbol: "paintpalette.fill",
            monogram: "Cv",
            gradientHexes: ["#008C9E", "#00C4CC", "#7D2AE8"],
            textHex: "#FFFFFF",
            accentHex: "#00C4CC"
        ),
        BrandPreset(
            id: "capcut",
            name: "剪映 VIP / CapCut",
            aliases: ["capcut", "剪映", "剪映vip", "剪映svip"],
            category: "Dev",
            tiers: [
                BrandTier(id: "cn_monthly", nameZh: "剪映 VIP 月卡", nameEn: "CN Monthly", price: 25, currency: "CNY", cycle: .monthly),
                BrandTier(id: "cn_yearly", nameZh: "剪映 VIP 年卡", nameEn: "CN Yearly", price: 218, currency: "CNY", cycle: .yearly),
                BrandTier(id: "global_pro", nameZh: "CapCut Pro", nameEn: "CapCut Pro", price: 9.99, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "scissors",
            monogram: "剪",
            gradientHexes: ["#111113", "#27272A", "#52525B"],
            textHex: "#FFFFFF",
            accentHex: "#18181B"
        ),
        BrandPreset(
            id: "wps",
            name: "WPS 超级会员",
            aliases: ["wps", "金山", "wps会员", "wps大会员"],
            category: "Dev",
            tiers: [
                BrandTier(id: "monthly", nameZh: "超级会员月付", nameEn: "Super Monthly", price: 15, currency: "CNY", cycle: .monthly),
                BrandTier(id: "yearly", nameZh: "超级会员年卡", nameEn: "Super Yearly", price: 148, currency: "CNY", cycle: .yearly),
                BrandTier(id: "pro_yearly", nameZh: "大会员年卡", nameEn: "Pro Yearly", price: 248, currency: "CNY", cycle: .yearly)
            ],
            sfSymbol: "doc.richtext.fill",
            monogram: "W",
            gradientHexes: ["#9E1A14", "#EA3B33", "#FF6B57"],
            textHex: "#FFFFFF",
            accentHex: "#EA3B33"
        ),
        BrandPreset(
            id: "raycast",
            name: "Raycast Pro",
            aliases: ["raycast", "raycast pro", "launcher"],
            category: "Dev",
            tiers: [
                BrandTier(id: "pro", nameZh: "Pro", nameEn: "Pro", price: 8, currency: "USD", cycle: .monthly),
                BrandTier(id: "pro_ai", nameZh: "Pro + Advanced AI", nameEn: "Pro + AI", price: 16, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "command.square.fill",
            monogram: "RC",
            gradientHexes: ["#2A0E12", "#B91C1C", "#FF6363"],
            textHex: "#FFFFFF",
            accentHex: "#FF6363"
        ),
        BrandPreset(
            id: "setapp",
            name: "Setapp",
            aliases: ["setapp", "mac应用订阅"],
            category: "Dev",
            tiers: [
                BrandTier(id: "mac", nameZh: "Mac 单设备", nameEn: "Mac", price: 9.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "mac_ios", nameZh: "Mac + iOS", nameEn: "Mac + iOS", price: 12.49, currency: "USD", cycle: .monthly),
                BrandTier(id: "power", nameZh: "Power User", nameEn: "Power User", price: 14.99, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "square.stack.3d.forward.dottedline.fill",
            monogram: "SA",
            gradientHexes: ["#1E1E24", "#4A3F35", "#D4A359"],
            textHex: "#FFFFFF",
            accentHex: "#D4A359"
        ),
        BrandPreset(
            id: "jetbrains",
            name: "JetBrains",
            aliases: ["jetbrains", "idea", "intellij", "pycharm", "webstorm"],
            category: "Dev",
            tiers: [
                BrandTier(id: "single", nameZh: "单 IDE 月付", nameEn: "Single IDE", price: 16.9, currency: "USD", cycle: .monthly),
                BrandTier(id: "all", nameZh: "All Products 全家桶", nameEn: "All Products", price: 28.9, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "chevron.left.forwardslash.chevron.right",
            monogram: "JB",
            gradientHexes: ["#16161C", "#FE315D", "#F97A12"],
            textHex: "#FFFFFF",
            accentHex: "#FE315D"
        ),
        BrandPreset(
            id: "ticktick",
            name: "滴答清单 / TickTick",
            aliases: ["ticktick", "滴答清单", "滴答", "todo"],
            category: "Dev",
            tiers: [
                BrandTier(id: "cn_yearly", nameZh: "国内版年付", nameEn: "CN Yearly", price: 139, currency: "CNY", cycle: .yearly),
                BrandTier(id: "global_yearly", nameZh: "海外版年付", nameEn: "Global Yearly", price: 35.99, currency: "USD", cycle: .yearly)
            ],
            sfSymbol: "checkmark.circle.fill",
            monogram: "滴",
            gradientHexes: ["#1D3E8A", "#4772FA", "#7EA0FF"],
            textHex: "#FFFFFF",
            accentHex: "#4772FA"
        ),
        BrandPreset(
            id: "obsidian",
            name: "Obsidian Sync",
            aliases: ["obsidian", "黑曜石", "obsidian sync"],
            category: "Dev",
            tiers: [
                BrandTier(id: "standard", nameZh: "Sync Standard", nameEn: "Standard", price: 4, currency: "USD", cycle: .monthly),
                BrandTier(id: "plus", nameZh: "Sync Plus", nameEn: "Plus", price: 8, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "diamond.fill",
            monogram: "OB",
            gradientHexes: ["#2B124C", "#7C3AED", "#A855F7"],
            textHex: "#FFFFFF",
            accentHex: "#7C3AED"
        )
    ]

    private static let expandedLifePresets: [BrandPreset] = [
        // MARK: Expanded Shopping & Life
        BrandPreset(
            id: "amazon_prime",
            name: "Amazon Prime",
            aliases: ["amazon", "prime", "amazon prime", "亚马逊"],
            category: "Shopping",
            tiers: [
                BrandTier(id: "monthly", nameZh: "月付", nameEn: "Monthly", price: 14.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "yearly", nameZh: "年付", nameEn: "Yearly", price: 139, currency: "USD", cycle: .yearly)
            ],
            sfSymbol: "shippingbox.fill",
            monogram: "AP",
            gradientHexes: ["#0B3A5E", "#00A8E1", "#232F3E"],
            textHex: "#FFFFFF",
            accentHex: "#00A8E1"
        ),
        BrandPreset(
            id: "meituan",
            name: "美团神会员",
            aliases: ["meituan", "美团", "神会员", "美团外卖"],
            category: "Shopping",
            tiers: [
                BrandTier(id: "monthly", nameZh: "月卡", nameEn: "Monthly", price: 15, currency: "CNY", cycle: .monthly),
                BrandTier(id: "quarterly", nameZh: "季卡", nameEn: "Quarterly", price: 39, currency: "CNY", cycle: .quarterly)
            ],
            sfSymbol: "takeoutbag.and.cup.and.straw.fill",
            monogram: "美",
            gradientHexes: ["#B88600", "#FFC300", "#FFD43B"],
            textHex: "#1D1D1F",
            accentHex: "#F5A623"
        ),
        BrandPreset(
            id: "eleme",
            name: "饿了么吃货卡",
            aliases: ["eleme", "饿了么", "超级吃货卡"],
            category: "Shopping",
            tiers: [
                BrandTier(id: "monthly", nameZh: "月卡", nameEn: "Monthly", price: 10, currency: "CNY", cycle: .monthly),
                BrandTier(id: "yearly", nameZh: "年卡", nameEn: "Yearly", price: 99, currency: "CNY", cycle: .yearly)
            ],
            sfSymbol: "bicycle",
            monogram: "饿",
            gradientHexes: ["#004E9E", "#0097FF", "#3DB4FF"],
            textHex: "#FFFFFF",
            accentHex: "#0097FF"
        ),
        BrandPreset(
            id: "sams_club",
            name: "山姆会员",
            aliases: ["sams", "sam's club", "山姆", "山姆会员"],
            category: "Shopping",
            tiers: [
                BrandTier(id: "standard", nameZh: "普通会员", nameEn: "Standard", price: 260, currency: "CNY", cycle: .yearly),
                BrandTier(id: "plus", nameZh: "卓越会员", nameEn: "Plus", price: 680, currency: "CNY", cycle: .yearly)
            ],
            sfSymbol: "cart.fill",
            monogram: "姆",
            gradientHexes: ["#003D7A", "#0067A0", "#0093D0"],
            textHex: "#FFFFFF",
            accentHex: "#0067A0"
        ),

        // MARK: Expanded Gaming & Reading/Learning
        BrandPreset(
            id: "nintendo_online",
            name: "Nintendo Switch Online",
            aliases: ["nintendo", "switch", "nso", "任天堂", "switch会员"],
            category: "Gaming",
            tiers: [
                BrandTier(id: "individual", nameZh: "个人计划", nameEn: "Individual", price: 19.99, currency: "USD", cycle: .yearly),
                BrandTier(id: "family", nameZh: "家庭计划 (8人)", nameEn: "Family (8)", price: 34.99, currency: "USD", cycle: .yearly),
                BrandTier(id: "expansion", nameZh: "个人 + 扩展包", nameEn: "Expansion Pack", price: 49.99, currency: "USD", cycle: .yearly)
            ],
            sfSymbol: "gamecontroller.fill",
            monogram: "NS",
            gradientHexes: ["#8A000C", "#E60012", "#FF3B47"],
            textHex: "#FFFFFF",
            accentHex: "#E60012"
        ),
        BrandPreset(
            id: "weread",
            name: "微信读书",
            aliases: ["weread", "微信读书", "无限卡", "读书"],
            category: "Other",
            tiers: [
                BrandTier(id: "monthly", nameZh: "付费会员月卡", nameEn: "Monthly", price: 19, currency: "CNY", cycle: .monthly),
                BrandTier(id: "yearly", nameZh: "付费会员年卡", nameEn: "Yearly", price: 168, currency: "CNY", cycle: .yearly)
            ],
            sfSymbol: "book.fill",
            monogram: "读",
            gradientHexes: ["#0A3F7A", "#1B88EE", "#4DA6FF"],
            textHex: "#FFFFFF",
            accentHex: "#1B88EE"
        ),
        BrandPreset(
            id: "duolingo",
            name: "Duolingo 多邻国",
            aliases: ["duolingo", "多邻国", "多邻国super", "多邻国max"],
            category: "Other",
            tiers: [
                BrandTier(id: "super_monthly", nameZh: "Super 月付", nameEn: "Super Monthly", price: 12.99, currency: "USD", cycle: .monthly),
                BrandTier(id: "super_yearly", nameZh: "Super 年付", nameEn: "Super Yearly", price: 83.99, currency: "USD", cycle: .yearly),
                BrandTier(id: "max", nameZh: "Max", nameEn: "Max", price: 29.99, currency: "USD", cycle: .monthly)
            ],
            sfSymbol: "graduationcap.fill",
            monogram: "DL",
            gradientHexes: ["#2A7A00", "#58CC02", "#89E219"],
            textHex: "#FFFFFF",
            accentHex: "#58CC02"
        )
    ]

    public static func preset(for id: String) -> BrandPreset? {
        let key = id.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !key.isEmpty else { return nil }
        return presets.first { $0.id.lowercased() == key }
    }

    public static func match(brandId: String?, name: String) -> BrandPreset? {
        if let brandId, let exact = preset(for: brandId) {
            return exact
        }
        let lowered = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !lowered.isEmpty else { return nil }

        // 1. Exact name or alias match
        if let exact = presets.first(where: {
            $0.name.lowercased() == lowered || $0.aliases.contains(where: { $0.lowercased() == lowered })
        }) {
            return exact
        }
        // 2. Substring match
        return presets.first(where: { preset in
            lowered.contains(preset.id.lowercased())
                || lowered.contains(preset.name.lowercased())
                || preset.aliases.contains(where: { lowered.contains($0.lowercased()) })
        })
    }

    public static func search(_ query: String) -> [BrandPreset] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return presets }
        return presets.filter { preset in
            preset.name.lowercased().contains(q)
                || preset.id.lowercased().contains(q)
                || preset.category.lowercased().contains(q)
                || preset.aliases.contains(where: { $0.lowercased().contains(q) })
        }
    }
}
