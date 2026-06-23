import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var appState: AppState
    @State private var currentPage = 0
    @State private var selectedDepartment: Department? = nil
    @State private var departments: [Department] = []

    var body: some View {
        ZStack {
            DarkBackground()

            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    ForEach(0..<3, id: \.self) { i in
                        Capsule()
                            .fill(currentPage == i ? Color(hex: "#4A90E2") : Color.white.opacity(0.2))
                            .frame(width: currentPage == i ? 24 : 8, height: 4)
                            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: currentPage)
                    }
                }
                .padding(.top, 40)

                Spacer()

                Group {
                    switch currentPage {
                    case 0:  OnboardingPage1()
                    case 1:  OnboardingPage2()
                    default: OnboardingPage3(selectedDepartment: $selectedDepartment, departments: departments)
                    }
                }
                .animation(.easeInOut(duration: 0.4), value: currentPage)

                Spacer()

                HStack(spacing: 16) {
                    if currentPage > 0 {
                        Button {
                            withAnimation { currentPage -= 1 }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "chevron.left").font(.system(size: 12))
                                Text("Back").font(.system(size: 14, weight: .medium))
                            }
                            .foregroundColor(.white.opacity(0.5))
                            .padding(.horizontal, 20).padding(.vertical, 12)
                            .background(Color.white.opacity(0.06))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                    }

                    Spacer()

                    if currentPage < 2 {
                        Button {
                            withAnimation { currentPage += 1 }
                        } label: {
                            HStack(spacing: 8) {
                                Text(currentPage == 0 ? "Get Started" : "Next")
                                    .font(.system(size: 15, weight: .semibold))
                                Image(systemName: "arrow.right").font(.system(size: 13, weight: .semibold))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 28).padding(.vertical, 14)
                            .background(LinearGradient(
                                colors: [Color(hex: "#4A90E2"), Color(hex: "#9B59B6")],
                                startPoint: .leading, endPoint: .trailing
                            ))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .shadow(color: Color(hex: "#4A90E2").opacity(0.4), radius: 12, x: 0, y: 6)
                        }
                        .buttonStyle(.plain)
                    } else {
                        Button {
                            guard let dept = selectedDepartment else { return }
                            KeychainService.shared.save(key: "user_department", value: dept.id)
                            KeychainService.shared.save(key: "onboarding_complete", value: "true")
                            appState.completeOnboarding(department: dept.id)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "shield.lefthalf.filled.badge.checkmark").font(.system(size: 14))
                                Text("Enter Arbiter").font(.system(size: 15, weight: .semibold))
                            }
                            .foregroundColor(selectedDepartment != nil ? .white : .white.opacity(0.3))
                            .padding(.horizontal, 28).padding(.vertical, 14)
                            .background(
                                selectedDepartment != nil
                                ? LinearGradient(colors: [Color(hex: "#4A90E2"), Color(hex: "#9B59B6")], startPoint: .leading, endPoint: .trailing)
                                : LinearGradient(colors: [.white.opacity(0.06), .white.opacity(0.06)], startPoint: .leading, endPoint: .trailing)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .shadow(color: selectedDepartment != nil ? Color(hex: "#4A90E2").opacity(0.4) : .clear, radius: 12, x: 0, y: 6)
                        }
                        .buttonStyle(.plain)
                        .disabled(selectedDepartment == nil)
                        .animation(.easeInOut(duration: 0.2), value: selectedDepartment?.id)
                    }
                }
                .padding(.horizontal, 60)
                .padding(.bottom, 48)
            }
        }
        .frame(width: 1280, height: 800)
        .task {
            let depts = await APIService.shared.getDepartments()
            await MainActor.run { departments = depts }
        }
    }
}

// MARK: - Page 1
struct OnboardingPage1: View {
    @State private var logoScale:   CGFloat = 0.5
    @State private var logoOpacity: CGFloat = 0.0
    @State private var textOpacity: CGFloat = 0.0
    @State private var textOffset:  CGFloat = 20
    @State private var pulse:       Bool    = false

    var body: some View {
        VStack(spacing: 32) {
            ZStack {
                Circle()
                    .fill(Color(hex: "#4A90E2").opacity(0.08))
                    .frame(width: 160, height: 160)
                    .scaleEffect(pulse ? 1.15 : 1.0)
                    .animation(.easeInOut(duration: 2).repeatForever(autoreverses: true), value: pulse)

                Circle()
                    .fill(Color(hex: "#4A90E2").opacity(0.12))
                    .frame(width: 130, height: 130)
                    .scaleEffect(pulse ? 1.1 : 1.0)
                    .animation(.easeInOut(duration: 2).repeatForever(autoreverses: true).delay(0.3), value: pulse)

                Circle()
                    .fill(.ultraThinMaterial)
                    .frame(width: 100, height: 100)
                    .overlay(
                        Circle().stroke(
                            LinearGradient(
                                colors: [Color(hex: "#4A90E2"), Color(hex: "#9B59B6")],
                                startPoint: .topLeading, endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.5
                        )
                    )
                    .shadow(color: Color(hex: "#4A90E2").opacity(pulse ? 0.5 : 0.2), radius: pulse ? 24 : 10)

                Image(systemName: "shield.lefthalf.filled.badge.checkmark")
                    .font(.system(size: 44, weight: .light))
                    .foregroundStyle(LinearGradient(
                        colors: [Color(hex: "#4A90E2"), Color(hex: "#9B59B6")],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ))
            }
            .scaleEffect(logoScale)
            .opacity(logoOpacity)

            VStack(spacing: 12) {
                Text("Welcome to Arbiter")
                    .font(.system(size: 36, weight: .thin))
                    .foregroundColor(.white)
                    .tracking(2)

                Text("Your AI-powered email governance platform")
                    .font(.system(size: 16, weight: .light))
                    .foregroundColor(.white.opacity(0.5))
                    .multilineTextAlignment(.center)

                Text("Every email. Analysed. Governed. Explained.")
                    .font(.system(size: 14, weight: .light))
                    .foregroundColor(.white.opacity(0.35))
                    .multilineTextAlignment(.center)
            }
            .opacity(textOpacity)
            .offset(y: textOffset)
        }
        .onAppear {
            withAnimation(.spring(response: 0.8, dampingFraction: 0.7).delay(0.1)) {
                logoScale   = 1.0
                logoOpacity = 1.0
            }
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.5)) {
                textOpacity = 1.0
                textOffset  = 0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { pulse = true }
        }
    }
}

// MARK: - Page 2
struct OnboardingPage2: View {
    @State private var visibleAgents: Int = 0

    let agents: [(String, String, String, Color)] = [
        ("text.magnifyingglass", "Context",    "Extracts signals and URLs",   Color(hex: "#4A90E2")),
        ("brain",                "Classifier", "Categories by department",    Color(hex: "#9B59B6")),
        ("shield.lefthalf.filled","Risk Agent","Scores threat level",         Color(hex: "#E74C3C")),
        ("arrow.triangle.2.circlepath","Debate","Agents debate decision",     Color(hex: "#F39C12")),
        ("checkmark.seal",       "Governance", "Applies policy rules",        Color(hex: "#2ECC71"))
    ]

    var body: some View {
        VStack(spacing: 48) {
            VStack(spacing: 12) {
                Text("How Arbiter Works")
                    .font(.system(size: 32, weight: .thin))
                    .foregroundColor(.white)
                    .tracking(1)

                Text("Every email passes through 5 AI agents before you see it")
                    .font(.system(size: 15, weight: .light))
                    .foregroundColor(.white.opacity(0.5))
            }

            HStack(spacing: 0) {
                ForEach(Array(agents.enumerated()), id: \.offset) { idx, agent in
                    HStack(spacing: 0) {
                        VStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(agent.3.opacity(0.12))
                                    .frame(width: 64, height: 64)
                                    .overlay(Circle().stroke(agent.3.opacity(0.3), lineWidth: 1))

                                Image(systemName: agent.0)
                                    .font(.system(size: 24, weight: .light))
                                    .foregroundColor(agent.3)
                            }

                            Text(agent.1)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.white)

                            Text(agent.2)
                                .font(.system(size: 10))
                                .foregroundColor(.white.opacity(0.4))
                                .multilineTextAlignment(.center)
                        }
                        .opacity(idx < visibleAgents ? 1.0 : 0.0)
                        .scaleEffect(idx < visibleAgents ? 1.0 : 0.7)
                        .animation(.spring(response: 0.5, dampingFraction: 0.7).delay(Double(idx) * 0.15), value: visibleAgents)
                        .frame(width: 110)

                        if idx < agents.count - 1 {
                            Rectangle()
                                .fill(LinearGradient(
                                    colors: [agents[idx].3.opacity(0.5), agents[idx+1].3.opacity(0.5)],
                                    startPoint: .leading, endPoint: .trailing
                                ))
                                .frame(height: 1.5)
                                .opacity(idx + 1 < visibleAgents ? 1.0 : 0.0)
                                .animation(.easeOut(duration: 0.3).delay(Double(idx) * 0.15 + 0.2), value: visibleAgents)
                        }
                    }
                }
            }
            .padding(.horizontal, 40)

            HStack(spacing: 24) {
                OnboardingStatBadge(value: "95.75%", label: "Classification Accuracy", color: Color(hex: "#9B59B6"))
                OnboardingStatBadge(value: "99.5%",  label: "Adversarial Catch Rate",  color: Color(hex: "#E74C3C"))
                OnboardingStatBadge(value: "1.4s",   label: "Per Email Processing",    color: Color(hex: "#4A90E2"))
                OnboardingStatBadge(value: "8,000",  label: "Emails Trained On",       color: Color(hex: "#2ECC71"))
            }
            .opacity(visibleAgents >= agents.count ? 1.0 : 0.0)
            .animation(.easeIn(duration: 0.5), value: visibleAgents)
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                withAnimation { visibleAgents = agents.count }
            }
        }
    }
}

struct OnboardingStatBadge: View {
    let value: String
    let label: String
    let color: Color

    var body: some View {
        VStack(spacing: 6) {
            Text(value)
                .font(.system(size: 22, weight: .semibold))
                .foregroundColor(color)
            Text(label)
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.4))
                .multilineTextAlignment(.center)
        }
        .padding(16)
        .background(color.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(color.opacity(0.15), lineWidth: 1))
        .frame(width: 150)
    }
}

// MARK: - Page 3
struct OnboardingPage3: View {
    @Binding var selectedDepartment: Department?
    let departments: [Department]
    @State private var hoveredDept: String? = nil
    @State private var appeared = false

    var body: some View {
        VStack(spacing: 36) {
            VStack(spacing: 12) {
                Text("Choose Your Department")
                    .font(.system(size: 32, weight: .thin))
                    .foregroundColor(.white)
                    .tracking(1)

                Text("Saved securely to your device. You will not be asked again.")
                    .font(.system(size: 14, weight: .light))
                    .foregroundColor(.white.opacity(0.4))
            }

            if departments.isEmpty {
                HStack(spacing: 16) {
                    ForEach(0..<4, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 20)
                            .fill(.ultraThinMaterial)
                            .frame(height: 180)
                            .overlay(ProgressView().tint(.white.opacity(0.3)))
                    }
                }
                .padding(.horizontal, 60)
            } else {
                HStack(spacing: 16) {
                    ForEach(Array(departments.enumerated()), id: \.offset) { idx, dept in
                        OnboardingDeptCard(
                            department: dept,
                            isSelected: selectedDepartment?.id == dept.id,
                            isHovered:  hoveredDept == dept.id
                        ) {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                selectedDepartment = dept
                            }
                        }
                        .onHover { hovering in
                            withAnimation(.easeInOut(duration: 0.15)) {
                                hoveredDept = hovering ? dept.id : nil
                            }
                        }
                        .opacity(appeared ? 1.0 : 0.0)
                        .offset(y: appeared ? 0 : 30)
                        .animation(.spring(response: 0.6, dampingFraction: 0.8).delay(Double(idx) * 0.1), value: appeared)
                    }
                }
                .padding(.horizontal, 60)
            }
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                appeared = true
            }
        }
    }
}

struct OnboardingDeptCard: View {
    let department: Department
    let isSelected: Bool
    let isHovered:  Bool
    let onTap:      () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(department.accentColor.opacity(isSelected ? 0.3 : isHovered ? 0.18 : 0.10))
                        .frame(width: 64, height: 64)
                        .overlay(Circle().stroke(department.accentColor.opacity(isSelected ? 0.7 : 0), lineWidth: 2))
                        .shadow(color: department.accentColor.opacity(isSelected ? 0.5 : 0), radius: 14)

                    Image(systemName: department.icon)
                        .font(.system(size: 26, weight: .light))
                        .foregroundColor(isSelected || isHovered ? department.accentColor : .white.opacity(0.4))
                }

                VStack(spacing: 4) {
                    Text(department.name.components(separatedBy: " ").first ?? department.name)
                        .font(.system(size: 15, weight: isSelected ? .semibold : .medium))
                        .foregroundColor(isSelected ? .white : .white.opacity(isHovered ? 0.8 : 0.5))

                    Text(department.name)
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.3))
                        .multilineTextAlignment(.center)
                }

                if department.pending > 0 {
                    HStack(spacing: 4) {
                        Circle().fill(department.accentColor).frame(width: 5, height: 5)
                        Text("\(department.pending) pending")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(department.accentColor)
                    }
                }

                if isSelected {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundColor(department.accentColor)
                        Text("Selected")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(department.accentColor)
                    }
                    .transition(.scale.combined(with: .opacity))
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 200)
            .padding(16)
            .background(isSelected ? department.accentColor.opacity(0.12) : isHovered ? .white.opacity(0.06) : .white.opacity(0.03))
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(
                RoundedRectangle(cornerRadius: 20)
                    .stroke(
                        isSelected ? department.accentColor.opacity(0.6) : isHovered ? department.accentColor.opacity(0.25) : .white.opacity(0.08),
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
            .scaleEffect(isSelected ? 1.03 : isHovered ? 1.01 : 1.0)
            .shadow(color: isSelected ? department.accentColor.opacity(0.3) : .clear, radius: 20, x: 0, y: 8)
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.3, dampingFraction: 0.75), value: isSelected)
        .animation(.spring(response: 0.2, dampingFraction: 0.80), value: isHovered)
    }
}
