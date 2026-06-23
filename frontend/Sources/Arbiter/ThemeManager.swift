import SwiftUI

struct ThemeColors {
    let background:    Color
    let sidebar:       Color
    let textPrimary:   Color
    let textSecondary: Color
    let textTertiary:  Color
    let border:        Color

    static let dark = ThemeColors(
        background:    Color(hex: "#080B14"),
        sidebar:       Color(hex: "#0D1117"),
        textPrimary:   .white,
        textSecondary: .white.opacity(0.65),
        textTertiary:  .white.opacity(0.35),
        border:        .white.opacity(0.08)
    )

    static let light = ThemeColors(
        background:    Color(hex: "#EEF3FF"),
        sidebar:       Color(hex: "#FFFFFF"),
        textPrimary:   Color(hex: "#0A0F1E"),
        textSecondary: Color(hex: "#0A0F1E").opacity(0.65),
        textTertiary:  Color(hex: "#0A0F1E").opacity(0.40),
        border:        Color(hex: "#0A0F1E").opacity(0.08)
    )
}

struct GlassCard: ViewModifier {
    let isDark: Bool
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(.ultraThinMaterial)
                    .shadow(
                        color: isDark ? .black.opacity(0.3) : .black.opacity(0.08),
                        radius: isDark ? 0 : 12, x: 0, y: 4
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(
                        isDark ? Color.white.opacity(0.10) : Color.white.opacity(0.80),
                        lineWidth: isDark ? 1 : 1.5
                    )
            )
    }
}

extension View {
    func glassCard(isDark: Bool, cornerRadius: CGFloat = 16) -> some View {
        modifier(GlassCard(isDark: isDark, cornerRadius: cornerRadius))
    }
}

struct DarkBackground: View {
    @State private var animate = false
    var body: some View {
        ZStack {
            Color(hex: "#080B14")
            RadialGradient(colors: [Color(hex: "#1a1f3a").opacity(animate ? 0.9 : 0.5), Color.clear],
                center: .center, startRadius: 0, endRadius: 700)
            RadialGradient(colors: [Color(hex: "#4A90E2").opacity(animate ? 0.15 : 0.07), Color.clear],
                center: .topLeading, startRadius: 0, endRadius: 600)
            RadialGradient(colors: [Color(hex: "#9B59B6").opacity(animate ? 0.12 : 0.05), Color.clear],
                center: .bottomTrailing, startRadius: 0, endRadius: 600)
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.easeInOut(duration: 4).repeatForever(autoreverses: true)) {
                animate = true
            }
        }
    }
}

struct LightBackground: View {
    @State private var animate = false
    var body: some View {
        ZStack {
            Color(hex: "#EEF3FF")
            RadialGradient(colors: [Color(hex: "#C8D8FF").opacity(animate ? 0.9 : 0.6), Color.clear],
                center: .topLeading, startRadius: 0, endRadius: 700)
            RadialGradient(colors: [Color(hex: "#E0CCFF").opacity(animate ? 0.7 : 0.4), Color.clear],
                center: .bottomTrailing, startRadius: 0, endRadius: 600)
            RadialGradient(colors: [Color(hex: "#CCF0FF").opacity(animate ? 0.5 : 0.3), Color.clear],
                center: .bottomLeading, startRadius: 0, endRadius: 500)
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.easeInOut(duration: 5).repeatForever(autoreverses: true)) {
                animate = true
            }
        }
    }
}
