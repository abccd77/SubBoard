import SwiftUI

// MARK: - Liquid Glass Surface Modifier (macOS 26 Native + macOS 14-15 Fallback)

struct LiquidGlassSurfaceModifier: ViewModifier {
    let cornerRadius: CGFloat
    let tint: Color?
    let interactive: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(macOS 26.0, *) {
            if let tint {
                content
                    .glassEffect(
                        interactive ? .regular.tint(tint).interactive() : .regular.tint(tint),
                        in: shape
                    )
            } else {
                content
                    .glassEffect(
                        interactive ? .regular.interactive() : .regular,
                        in: shape
                    )
            }
        } else {
            content
                .background {
                    ZStack {
                        shape.fill(.ultraThinMaterial)
                        if let tint {
                            shape.fill(tint.opacity(0.14))
                        }
                    }
                }
                .overlay(
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.42),
                                Color.white.opacity(0.12),
                                Color.black.opacity(0.10)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
                )
        }
    }
}

extension View {
    func liquidGlassSurface(
        cornerRadius: CGFloat = 16,
        tint: Color? = nil,
        interactive: Bool = false
    ) -> some View {
        modifier(LiquidGlassSurfaceModifier(cornerRadius: cornerRadius, tint: tint, interactive: interactive))
    }
}

// MARK: - LiquidGlassCard (Hold: Frosted Surface + Refracting Rim + Optional Hover Swell)

struct LiquidGlassCard<Content: View>: View {
    let cornerRadius: CGFloat
    let tint: Color?
    let hoverSwell: Bool
    let padding: CGFloat
    let content: Content

    @State private var isHovered: Bool = false

    init(
        cornerRadius: CGFloat = 16,
        tint: Color? = nil,
        hoverSwell: Bool = false,
        padding: CGFloat = 18,
        @ViewBuilder content: () -> Content
    ) {
        self.cornerRadius = cornerRadius
        self.tint = tint
        self.hoverSwell = hoverSwell
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack {
                    shape.fill(Color(nsColor: .controlBackgroundColor).opacity(0.72))
                    if let tint {
                        shape.fill(tint.opacity(0.06))
                    }
                }
            }
            .liquidGlassSurface(cornerRadius: cornerRadius, tint: tint, interactive: hoverSwell)
            .scaleEffect(hoverSwell && isHovered ? 1.012 : 1.0)
            .shadow(
                color: Color.black.opacity(hoverSwell && isHovered ? 0.10 : 0.04),
                radius: hoverSwell && isHovered ? 14 : 6,
                x: 0,
                y: hoverSwell && isHovered ? 6 : 2
            )
            .animation(.spring(response: 0.34, dampingFraction: 0.82), value: isHovered)
            .onHover { hovering in
                if hoverSwell {
                    isHovered = hovering
                }
            }
    }
}

// MARK: - LiquidGlassBadge (Flow: Translucent Glass Capsule Badge)

struct LiquidGlassBadge<Content: View>: View {
    let tint: Color?
    let interactive: Bool
    let content: Content

    init(
        tint: Color? = nil,
        interactive: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.tint = tint
        self.interactive = interactive
        self.content = content()
    }

    var body: some View {
        Group {
            if #available(macOS 26.0, *) {
                if let tint {
                    content
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4.5)
                        .glassEffect(
                            interactive ? .regular.tint(tint).interactive() : .regular.tint(tint),
                            in: Capsule()
                        )
                } else {
                    content
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4.5)
                        .glassEffect(
                            interactive ? .regular.interactive() : .regular,
                            in: Capsule()
                        )
                }
            } else {
                content
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4.5)
                    .background {
                        ZStack {
                            Capsule().fill(.ultraThinMaterial)
                            if let tint {
                                Capsule().fill(tint.opacity(0.18))
                            }
                        }
                    }
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.5), Color.white.opacity(0.12)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.9
                            )
                    )
            }
        }
    }
}

// MARK: - LiquidGlassTabs (Travel: MatchedGeometry Sliding Glass Lens)

struct LiquidGlassTabOption<Value: Hashable>: Identifiable {
    let value: Value
    let label: String
    var id: Value { value }
}

struct LiquidGlassTabs<Value: Hashable>: View {
    let options: [LiquidGlassTabOption<Value>]
    @Binding var selection: Value

    @Namespace private var lensNamespace

    var body: some View {
        let content = HStack(spacing: 3) {
            ForEach(options) { option in
                let isSelected = selection == option.value
                Button {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        selection = option.value
                    }
                } label: {
                    Text(option.label)
                        .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? .primary : .secondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(Color.primary.opacity(0.08))
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(
                                                LinearGradient(
                                                    colors: [Color.white.opacity(0.55), Color.white.opacity(0.14)],
                                                    startPoint: .topLeading,
                                                    endPoint: .bottomTrailing
                                                ),
                                                lineWidth: 0.9
                                            )
                                    )
                                    .shadow(color: .black.opacity(0.08), radius: 4, x: 0, y: 1)
                                    .matchedGeometryEffect(id: "liquidGlassLens", in: lensNamespace)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)

        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: 4) {
                content
                    .glassEffect(.regular, in: Capsule())
            }
        } else {
            content
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(Color.primary.opacity(0.09), lineWidth: 1)
                )
        }
    }
}
