import LocalAuthentication
import SwiftUI

struct LoginView: View {
    @EnvironmentObject var appState: AppState

    @State private var email         = ""
    @State private var password      = ""
    @State private var isLoading     = false
    @State private var showPassword  = false
    @State private var errorMessage    = ""
    @State private var showTouchID:        Bool    = false
    @State private var showDeptPicker:     Bool    = false
    @State private var selectedLoginDept:  String  = "finance"
    @State private var touchIDSuccess: Bool    = false
    @State private var touchIDFailed:  Bool    = false
    @State private var cardScale:      CGFloat = 0.94
    @State private var cardOpacity:  CGFloat = 0.0
    @State private var buttonOpacity: CGFloat = 0.0
    @State private var pulseShield   = false
    @State private var animateBg     = false

    var canLogin: Bool { email.contains("@") && password.count >= 4 }

    var body: some View {
        ZStack {
            if appState.isDarkMode { DarkBackground() } else { LightBackground() }

            VStack(spacing: 0) {
                Spacer()

                VStack(spacing: 18) {
                    ZStack {
                        Circle()
                            .fill(.ultraThinMaterial)
                            .frame(width: 86, height: 86)
                            .overlay(
                                Circle().stroke(
                                    LinearGradient(
                                        colors: [Color(hex: "#4A90E2").opacity(0.9), Color(hex: "#9B59B6").opacity(0.9)],
                                        startPoint: .topLeading, endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 1.5
                                )
                            )
                            .shadow(color: Color(hex: "#4A90E2").opacity(pulseShield ? 0.5 : 0.15), radius: pulseShield ? 24 : 8)

                        Image(systemName: "shield.lefthalf.filled.badge.checkmark")
                            .font(.system(size: 34, weight: .light))
                            .foregroundStyle(LinearGradient(
                                colors: [Color(hex: "#4A90E2"), Color(hex: "#9B59B6")],
                                startPoint: .topLeading, endPoint: .bottomTrailing
                            ))
                            .scaleEffect(pulseShield ? 1.04 : 1.0)
                    }
                    .animation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true), value: pulseShield)

                    VStack(spacing: 8) {
                        Text("Arbiter")
                            .font(.system(size: 40, weight: .thin))
                            .foregroundColor(appState.isDarkMode ? .white : Color(hex: "#0A0F1E"))
                            .tracking(10)

                        Text("AI EMAIL GOVERNANCE")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(appState.isDarkMode ? .white.opacity(0.4) : Color(hex: "#0A0F1E").opacity(0.5))
                            .tracking(6)
                    }
                }
                .opacity(cardOpacity)
                .padding(.bottom, 36)

                VStack(spacing: 20) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("WORK EMAIL")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(appState.isDarkMode ? .white.opacity(0.4) : Color(hex: "#0A0F1E").opacity(0.5))
                            .tracking(3)

                        HStack(spacing: 10) {
                            Image(systemName: "envelope")
                                .foregroundColor(appState.isDarkMode ? .white.opacity(0.35) : Color(hex: "#0A0F1E").opacity(0.4))
                                .font(.system(size: 13))
                            TextField("harshil@arbiter.io", text: $email)
                                .textFieldStyle(.plain)
                                .foregroundColor(appState.isDarkMode ? .white : Color(hex: "#0A0F1E"))
                                .font(.system(size: 14, weight: .light))
                                .autocorrectionDisabled()
                        }
                        .padding(.horizontal, 16).padding(.vertical, 14)
                        .background(.ultraThinMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(email.contains("@") ? Color(hex: "#4A90E2").opacity(0.5) : .white.opacity(0.08), lineWidth: 1)
                        )
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("PASSWORD")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(appState.isDarkMode ? .white.opacity(0.4) : Color(hex: "#0A0F1E").opacity(0.5))
                            .tracking(3)

                        HStack(spacing: 10) {
                            Image(systemName: "lock")
                                .foregroundColor(appState.isDarkMode ? .white.opacity(0.35) : Color(hex: "#0A0F1E").opacity(0.4))
                                .font(.system(size: 13))
                            if showPassword {
                                TextField("Enter password", text: $password)
                                    .textFieldStyle(.plain)
                                    .foregroundColor(appState.isDarkMode ? .white : Color(hex: "#0A0F1E"))
                                    .font(.system(size: 14, weight: .light))
                            } else {
                                SecureField("Enter password", text: $password)
                                    .textFieldStyle(.plain)
                                    .foregroundColor(appState.isDarkMode ? .white : Color(hex: "#0A0F1E"))
                                    .font(.system(size: 14, weight: .light))
                            }
                            Button { showPassword.toggle() } label: {
                                Image(systemName: showPassword ? "eye.slash" : "eye")
                                    .foregroundColor(appState.isDarkMode ? .white.opacity(0.3) : Color(hex: "#0A0F1E").opacity(0.4))
                                    .font(.system(size: 12))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 16).padding(.vertical, 14)
                        .background(.ultraThinMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(password.count >= 4 ? Color(hex: "#4A90E2").opacity(0.5) : .white.opacity(0.08), lineWidth: 1)
                        )
                    }

                    if !errorMessage.isEmpty {
                        Text(errorMessage)
                            .font(.system(size: 11))
                            .foregroundColor(Color(hex: "#E74C3C"))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    Button { loginAction() } label: {
                        HStack(spacing: 12) {
                            if isLoading {
                                ProgressView().tint(.white).scaleEffect(0.85)
                                Text("Signing in...")
                                    .font(.system(size: 15, weight: .semibold))
                            } else {
                                Image(systemName: "shield.lefthalf.filled.badge.checkmark")
                                    .font(.system(size: 14))
                                Text("Continue")
                                    .font(.system(size: 15, weight: .semibold))
                                    .tracking(1)
                                Spacer()
                                Image(systemName: "arrow.right.circle.fill")
                                    .font(.system(size: 18))
                            }
                        }
                        .foregroundColor(canLogin ? .white : .white.opacity(0.2))
                        .padding(.horizontal, 22)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(
                            canLogin
                            ? LinearGradient(colors: [Color(hex: "#4A90E2"), Color(hex: "#7B4FD1"), Color(hex: "#9B59B6")], startPoint: .leading, endPoint: .trailing)
                            : LinearGradient(colors: [.white.opacity(0.04), .white.opacity(0.04)], startPoint: .leading, endPoint: .trailing)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .shadow(color: canLogin ? Color(hex: "#4A90E2").opacity(0.45) : .clear, radius: 16, x: 0, y: 8)
                    }
                    .buttonStyle(.plain)
                    .disabled(!canLogin || isLoading)
                    .opacity(buttonOpacity)
                    .animation(.easeInOut(duration: 0.25), value: canLogin)
                }
                .padding(32)
                .glassCard(isDark: appState.isDarkMode, cornerRadius: 28)
                .frame(width: 480)
                .scaleEffect(cardScale)
                .opacity(cardOpacity)
                .shadow(color: .black.opacity(0.5), radius: 60, x: 0, y: 30)

                Spacer()

                if showTouchID {
                    TouchIDButton(success: touchIDSuccess, failed: touchIDFailed, isDark: appState.isDarkMode) {
                        attemptTouchID()
                    }
                    .opacity(cardOpacity)
                    .padding(.bottom, 8)
                }

        Text("Secured by macOS Keychain  ·  EU AI Act Compliant  ·  v1.0.0")
                    .font(.system(size: 10))
                    .foregroundColor(appState.isDarkMode ? .white.opacity(0.17) : Color(hex: "#0A0F1E").opacity(0.3))
                    .padding(.bottom, 28)
                    .opacity(cardOpacity)
            }
        }
        .frame(width: 1280, height: 800)
        .task {
            withAnimation(.spring(response: 0.7, dampingFraction: 0.8).delay(0.1)) {
                cardScale   = 1.0
                cardOpacity = 1.0
            }
            withAnimation(.easeOut(duration: 0.5).delay(0.6)) { buttonOpacity = 1.0 }
            withAnimation(.easeInOut(duration: 2).repeatForever(autoreverses: true).delay(0.5)) { pulseShield = true }
            checkTouchIDAvailability()
        }
        .sheet(isPresented: $showDeptPicker) {
            DepartmentPickerSheet(
                selectedDept: $selectedLoginDeptLocal,
                onConfirm: {
                    showDeptPicker = false
                    KeychainService.shared.save(key: "user_department", value: selectedLoginDeptLocal)
                    appState.login(
                        name: KeychainService.shared.read(key: "user_email")?
                            .components(separatedBy: "@").first?.capitalized ?? "User",
                        department: selectedLoginDeptLocal,
                        role: KeychainService.shared.read(key: "user_role") ?? "staff"
                    )
                }
            )
        }
    }

    @State private var selectedLoginDeptLocal: String = "finance"

    private func checkTouchIDAvailability() {
        let hasCreds = KeychainService.shared.read(key: "user_email") != nil
        guard hasCreds else { return }
        let context = LAContext()
        var error: NSError?
        let canUse = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
        withAnimation(.spring()) { self.showTouchID = canUse }
    }

    private func attemptTouchID() {
        touchIDFailed  = false
        touchIDSuccess = false
        let context = LAContext()
        context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: "Sign in to Arbiter") { success, _ in
            DispatchQueue.main.async {
                if success {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { self.touchIDSuccess = true }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                        withAnimation(.spring()) { self.showDeptPicker = true }
                    }
                } else {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { self.touchIDFailed = true }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        withAnimation { self.touchIDFailed = false }
                    }
                }
            }
        }
    }

    private func loginAction() {
        guard canLogin else { return }
        isLoading    = true
        errorMessage = ""
        KeychainService.shared.save(key: "user_email",    value: email)
        KeychainService.shared.save(key: "user_password", value: password)
        _ = email.components(separatedBy: "@").first?.capitalized ?? "User"
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            isLoading = false
            // always show department picker on login
            withAnimation(.spring()) { showDeptPicker = true }
        }
    }
}


// MARK: - Touch ID Button
struct TouchIDButton: View {
    let success: Bool
    let failed:  Bool
    let isDark:  Bool
    let onTap:   () -> Void

    @State private var pulse        = false
    @State private var ringScale:   CGFloat = 1.0
    @State private var ringOpacity: CGFloat = 0.0

    var iconName: String {
        if success { return "checkmark.circle.fill" }
        if failed  { return "xmark.circle.fill" }
        return "touchid"
    }

    var iconColor: Color {
        if success { return Color(hex: "#2ECC71") }
        if failed  { return Color(hex: "#E74C3C") }
        return Color(hex: "#4A90E2")
    }

    var labelText: String {
        if success { return "Authenticated" }
        if failed  { return "Try again" }
        return "Sign in with Touch ID"
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                ZStack {
                    // pulse ring
                    Circle()
                        .stroke(iconColor.opacity(0.3), lineWidth: 1.5)
                        .frame(width: 48, height: 48)
                        .scaleEffect(ringScale)
                        .opacity(ringOpacity)

                    // background circle
                    Circle()
                        .fill(iconColor.opacity(success || failed ? 0.15 : 0.08))
                        .frame(width: 40, height: 40)
                        .overlay(
                            Circle()
                                .stroke(iconColor.opacity(0.4), lineWidth: 1.5)
                        )
                        .scaleEffect(success ? 1.1 : failed ? 0.95 : (pulse ? 1.05 : 1.0))
                        .animation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true), value: pulse)

                    Image(systemName: iconName)
                        .font(.system(size: 18, weight: .light))
                        .foregroundColor(iconColor)
                        .scaleEffect(success ? 1.15 : 1.0)
                        .animation(.spring(response: 0.4, dampingFraction: 0.6), value: success)
                }

                Text(labelText)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(isDark ? .white.opacity(0.65) : Color(hex: "#0A0F1E").opacity(0.65))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(iconColor.opacity(success || failed ? 0.08 : 0.04))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(iconColor.opacity(success || failed ? 0.3 : 0.12), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: success)
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: failed)
        .onAppear {
            pulse = true
            // animate ring
            withAnimation(.easeOut(duration: 1.5).repeatForever(autoreverses: false)) {
                ringScale   = 1.6
                ringOpacity = 0
            }
        }
    }
}
