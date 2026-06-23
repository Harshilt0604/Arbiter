import SwiftUI

struct SplashView: View {
    var onFinish: () -> Void

    @State private var logoScale:      CGFloat = 0.6
    @State private var logoOpacity:    CGFloat = 0.0
    @State private var titleOffset:    CGFloat = 20
    @State private var titleOpacity:   CGFloat = 0.0
    @State private var taglineOpacity: CGFloat = 0.0
    @State private var glowRadius:     CGFloat = 0.0
    @State private var ringScale:      CGFloat = 0.8
    @State private var ringOpacity:    CGFloat = 0.0
    @State private var pulse:          Bool    = false

    var body: some View {
        ZStack {
            Color(hex: "#080B14").ignoresSafeArea()

            RadialGradient(
                colors: [Color(hex: "#4A90E2").opacity(pulse ? 0.18 : 0.06), Color.clear],
                center: .center, startRadius: 0, endRadius: 400
            )
            .animation(.easeInOut(duration: 2.5).repeatForever(autoreverses: true), value: pulse)

            RadialGradient(
                colors: [Color(hex: "#9B59B6").opacity(pulse ? 0.12 : 0.04), Color.clear],
                center: .center, startRadius: 0, endRadius: 350
            )
            .animation(.easeInOut(duration: 3).repeatForever(autoreverses: true).delay(0.5), value: pulse)

            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .stroke(
                            LinearGradient(
                                colors: [Color(hex: "#4A90E2").opacity(0.15), Color(hex: "#9B59B6").opacity(0.08)],
                                startPoint: .topLeading, endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                        .frame(width: CGFloat(180 + i * 80), height: CGFloat(180 + i * 80))
                        .scaleEffect(ringScale + CGFloat(i) * 0.05)
                        .opacity(ringOpacity - CGFloat(i) * 0.15)
                }
            }

            VStack(spacing: 0) {
                ZStack {
                    Circle()
                        .fill(RadialGradient(
                            colors: [Color(hex: "#4A90E2").opacity(0.25), Color.clear],
                            center: .center, startRadius: 0, endRadius: 60
                        ))
                        .frame(width: 130, height: 130)
                        .blur(radius: glowRadius)

                    Circle()
                        .fill(.ultraThinMaterial)
                        .frame(width: 96, height: 96)
                        .overlay(
                            Circle().stroke(
                                LinearGradient(
                                    colors: [Color(hex: "#4A90E2"), Color(hex: "#9B59B6")],
                                    startPoint: .topLeading, endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.5
                            )
                        )
                        .shadow(color: Color(hex: "#4A90E2").opacity(0.5), radius: glowRadius)

                    Image(systemName: "shield.lefthalf.filled.badge.checkmark")
                        .font(.system(size: 38, weight: .light))
                        .foregroundStyle(LinearGradient(
                            colors: [Color(hex: "#4A90E2"), Color(hex: "#9B59B6")],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ))
                }
                .scaleEffect(logoScale)
                .opacity(logoOpacity)

                Spacer().frame(height: 32)

                Text("Arbiter")
                    .font(.system(size: 52, weight: .thin))
                    .foregroundColor(.white)
                    .tracking(14)
                    .offset(y: titleOffset)
                    .opacity(titleOpacity)

                Spacer().frame(height: 14)

                Text("AI EMAIL GOVERNANCE")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white.opacity(0.35))
                    .tracking(7)
                    .opacity(taglineOpacity)

                Spacer().frame(height: 52)

                HStack(spacing: 7) {
                    ForEach(0..<3, id: \.self) { i in
                        Circle()
                            .fill(Color(hex: "#4A90E2"))
                            .frame(width: 5, height: 5)
                            .scaleEffect(pulse ? 1.4 : 0.7)
                            .animation(
                                .easeInOut(duration: 0.5).repeatForever().delay(Double(i) * 0.15),
                                value: pulse
                            )
                    }
                }
                .opacity(taglineOpacity)
            }
        }
        .frame(width: 1280, height: 800)
        .onAppear { startAnimations() }
    }

    private func startAnimations() {
        withAnimation(.spring(response: 0.8, dampingFraction: 0.7).delay(0.2)) {
            logoScale   = 1.0
            logoOpacity = 1.0
        }
        withAnimation(.easeOut(duration: 1.2).delay(0.4)) {
            glowRadius  = 22
            ringScale   = 1.0
            ringOpacity = 0.9
        }
        withAnimation(.spring(response: 0.7, dampingFraction: 0.8).delay(0.65)) {
            titleOffset  = 0
            titleOpacity = 1.0
        }
        withAnimation(.easeOut(duration: 0.6).delay(1.05)) {
            taglineOpacity = 1.0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            pulse = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
            withAnimation(.easeInOut(duration: 0.5)) { onFinish() }
        }
    }
}
