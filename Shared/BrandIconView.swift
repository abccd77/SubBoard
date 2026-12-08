import AppKit
import SwiftUI

// MARK: - Hex Color Utilities

public extension Color {
    init(hex: String) {
        let cleaned = hex
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)

        let r, g, b, a: Double
        switch cleaned.count {
        case 6:
            r = Double((value >> 16) & 0xFF) / 255.0
            g = Double((value >> 8) & 0xFF) / 255.0
            b = Double(value & 0xFF) / 255.0
            a = 1.0
        case 8:
            a = Double((value >> 24) & 0xFF) / 255.0
            r = Double((value >> 16) & 0xFF) / 255.0
            g = Double((value >> 8) & 0xFF) / 255.0
            b = Double(value & 0xFF) / 255.0
        default:
            r = 0.39
            g = 0.40
            b = 0.95
            a = 1.0
        }
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }

    /// Creates a 3-stop Apple-grade rich gradient derived from a single hex color.
    static func richGradient(fromHex hex: String) -> LinearGradient {
        let base = Color(hex: hex)
        return LinearGradient(
            stops: [
                .init(color: base.opacity(0.95), location: 0.0),
                .init(color: base, location: 0.55),
                .init(color: Color.black.opacity(0.45), location: 1.0)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - Native PNG Icon Loader

public enum BrandIconLoader {
    /// Loads the bundled native PNG icon for a given `brandId` from `BrandIcons/<brandId>.png`.
    public static func image(for brandId: String?) -> NSImage? {
        guard let raw = brandId?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        let id = raw.lowercased()

        if let url = Bundle.main.url(forResource: id, withExtension: "png", subdirectory: "BrandIcons"),
           let img = NSImage(contentsOf: url) {
            return img
        }
        if let fallbackURL = Bundle.main.resourceURL?.appendingPathComponent("BrandIcons/\(id).png"),
           let img = NSImage(contentsOf: fallbackURL) {
            return img
        }
        return nil
    }
}

// MARK: - BrandPreset Styling

public extension BrandPreset {
    var cardGradient: LinearGradient {
        let colors = gradientHexes.isEmpty
            ? [Color(hex: accentHex), Color(hex: accentHex).opacity(0.75)]
            : gradientHexes.map { Color(hex: $0) }
        return LinearGradient(
            colors: colors,
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var foregroundColor: Color {
        Color(hex: textHex)
    }

    var accentColor: Color {
        Color(hex: accentHex)
    }
}

// MARK: - SubscriptionItem Styling

public extension SubscriptionItem {
    var resolvedBrandId: String? {
        if let matched = matchedBrand {
            return matched.id
        }
        if let raw = brandId?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty {
            return raw.lowercased()
        }
        return nil
    }

    var brandAccentHex: String {
        if let custom = customColorHex?.trimmingCharacters(in: .whitespacesAndNewlines), !custom.isEmpty {
            return custom
        }
        if let preset = matchedBrand {
            return preset.accentHex
        }
        return SubscriptionStore.categoryColorHex(for: category)
    }

    var brandAccentColor: Color {
        Color(hex: brandAccentHex)
    }

    var cardGradient: LinearGradient {
        if let custom = customColorHex?.trimmingCharacters(in: .whitespacesAndNewlines), !custom.isEmpty {
            let base = Color(hex: custom)
            return LinearGradient(
                colors: [
                    Color(hex: "#161822").opacity(0.85),
                    base.opacity(0.88),
                    base
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        if let preset = matchedBrand {
            return preset.cardGradient
        }
        let fallbackHex = SubscriptionStore.categoryColorHex(for: category)
        let base = Color(hex: fallbackHex)
        return LinearGradient(
            colors: [
                Color(hex: "#141824"),
                base.opacity(0.82),
                base
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var cardForegroundColor: Color {
        if let preset = matchedBrand, (customColorHex?.isEmpty ?? true) {
            return preset.foregroundColor
        }
        return .white
    }

    var resolvedSymbolName: String {
        if let custom = customIconSymbol?.trimmingCharacters(in: .whitespacesAndNewlines), !custom.isEmpty {
            return custom
        }
        if let preset = matchedBrand {
            return preset.sfSymbol
        }
        switch SubscriptionStore.canonicalCategory(category) {
        case "AI": return "sparkles"
        case "Music": return "music.note"
        case "Video": return "play.tv.fill"
        case "Apple": return "apple.logo"
        case "Cloud": return "icloud.fill"
        case "Shopping": return "bag.fill"
        case "Dev": return "terminal.fill"
        case "Gaming": return "gamecontroller.fill"
        default: return "creditcard.fill"
        }
    }

    var resolvedMonogram: String {
        if let preset = matchedBrand {
            return preset.monogram
        }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else { return "S" }
        return String(first).uppercased()
    }
}

// MARK: - BrandBadgeView

public struct BrandBadgeView: View {
    private let brandId: String?
    private let hasCustomSymbol: Bool
    private let gradient: LinearGradient
    private let accentColor: Color
    private let symbolName: String
    private let monogram: String
    private let size: CGFloat
    private let useMonogram: Bool

    public init(
        item: SubscriptionItem,
        size: CGFloat = 32,
        useMonogram: Bool = false
    ) {
        self.brandId = item.resolvedBrandId
        let customSym = item.customIconSymbol?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        self.hasCustomSymbol = !customSym.isEmpty
        self.gradient = item.cardGradient
        self.accentColor = item.brandAccentColor
        self.symbolName = item.resolvedSymbolName
        self.monogram = item.resolvedMonogram
        self.size = size
        self.useMonogram = useMonogram
    }

    public init(
        preset: BrandPreset,
        size: CGFloat = 32,
        useMonogram: Bool = false
    ) {
        self.brandId = preset.id
        self.hasCustomSymbol = false
        self.gradient = preset.cardGradient
        self.accentColor = preset.accentColor
        self.symbolName = preset.sfSymbol
        self.monogram = preset.monogram
        self.size = size
        self.useMonogram = useMonogram
    }

    public init(
        name: String,
        brandId: String? = nil,
        accentHex: String? = nil,
        symbolName: String? = nil,
        size: CGFloat = 32,
        useMonogram: Bool = false
    ) {
        let temp = SubscriptionItem(
            name: name,
            brandId: brandId,
            price: 0,
            customColorHex: accentHex,
            customIconSymbol: symbolName
        )
        self.init(item: temp, size: size, useMonogram: useMonogram)
    }

    public var body: some View {
        let cornerRadius = size * 0.225
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        if let nativeImage = BrandIconLoader.image(for: brandId) {
            Image(nsImage: nativeImage)
                .resizable()
                .interpolation(.high)
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(shape)
                .overlay(
                    shape.strokeBorder(Color.white.opacity(0.20), lineWidth: max(0.5, size * 0.02))
                )
                .shadow(color: Color.black.opacity(0.22), radius: size * 0.12, x: 0, y: size * 0.06)
        } else {
            ZStack {
                shape.fill(gradient)

                shape.fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.26), Color.clear],
                        startPoint: .top,
                        endPoint: .center
                    )
                )

                if useMonogram || (!hasCustomSymbol && brandId == nil) {
                    Text(monogram)
                        .font(.system(size: size * 0.44, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                } else {
                    Image(systemName: symbolName)
                        .font(.system(size: size * 0.46, weight: .semibold))
                        .foregroundStyle(.white)
                        .symbolRenderingMode(.hierarchical)
                }
            }
            .frame(width: size, height: size)
            .overlay(
                shape.strokeBorder(Color.white.opacity(0.24), lineWidth: max(0.75, size * 0.025))
            )
            .shadow(color: accentColor.opacity(0.30), radius: size * 0.12, x: 0, y: size * 0.06)
        }
    }
}
