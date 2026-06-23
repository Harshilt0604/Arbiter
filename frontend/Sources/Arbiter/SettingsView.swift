import LocalAuthentication
import SwiftUI

struct SettingsView: View {
    let deptColor: Color
    let isDark:    Bool

    @EnvironmentObject var appState: AppState

    @State private var confidenceThreshold: Double = 0.85
    @State private var escalationSLA:       Int    = 4
    @State private var phishingSensitivity: String = "MEDIUM"
    @State private var accentColor:         String = "blue"

    // Gmail
    @State private var gmailEmail:           String = ""
    @State private var gmailPassword:        String = ""
    @State private var gmailStatus:          GmailStatus? = nil
    @State private var isConnecting:         Bool = false
    @State private var showGmailConnect:     Bool = false
    @State private var connectionError:      String = ""
    @State private var isFetching:           Bool = false
    @State private var fetchMessage:         String = ""
    @State private var gmailCredentialsSaved: Bool = false

    var textPrimary:   Color { isDark ? .white              : Color(hex: "#0A0F1E") }
    var textSecondary: Color { isDark ? .white.opacity(0.6) : Color(hex: "#0A0F1E").opacity(0.6) }
    var textTertiary:  Color { isDark ? .white.opacity(0.4) : Color(hex: "#0A0F1E").opacity(0.4) }
    var cardBg:        Color { isDark ? .white.opacity(0.04) : .black.opacity(0.03) }
    var borderColor:   Color { isDark ? .white.opacity(0.08) : .black.opacity(0.08) }

    let sensitivities = ["LOW", "MEDIUM", "HIGH"]
    let accentOptions: [(String, Color, String)] = [
        ("blue",   Color(hex: "#4A90E2"), "Blue"),
        ("purple", Color(hex: "#9B59B6"), "Purple"),
        ("green",  Color(hex: "#2ECC71"), "Green"),
        ("amber",  Color(hex: "#F39C12"), "Amber")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {

                Text("Settings")
                    .font(.system(size: 24, weight: .light))
                    .foregroundColor(textPrimary)

                // MARK: Account
                SettingsSection(title: "ACCOUNT", isDark: isDark) {
                    SettingsRow(label: "Name",       value: appState.currentUser?.name       ?? "User",    isDark: isDark)
                    SettingsDivider(isDark: isDark)
                    SettingsRow(label: "Email",      value: KeychainService.shared.read(key: "user_email") ?? "Not set", isDark: isDark)
                    SettingsDivider(isDark: isDark)
                    SettingsRow(label: "Department", value: appState.currentUser?.department.capitalized ?? "Finance", isDark: isDark)
                    SettingsDivider(isDark: isDark)
                    SettingsRow(label: "Role",       value: "Manager",                                   isDark: isDark)
                    SettingsDivider(isDark: isDark)
                    Button {
                        appState.logout()
                    } label: {
                        HStack {
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                                .font(.system(size: 13))
                                .foregroundColor(Color(hex: "#E74C3C"))
                            Text("Sign Out")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(Color(hex: "#E74C3C"))
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                    }
                    .buttonStyle(.plain)
                }

                // MARK: Appearance
                SettingsSection(title: "APPEARANCE", isDark: isDark) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Theme")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(textPrimary)
                            Text("Choose between dark and light mode")
                                .font(.system(size: 11))
                                .foregroundColor(textTertiary)
                        }
                        Spacer()
                        HStack(spacing: 8) {
                            ThemeButton(label: "Dark",  icon: "moon.fill",    isSelected: isDark,  color: deptColor) {
                                withAnimation(.easeInOut(duration: 0.4)) { appState.isDarkMode = true }
                            }
                            ThemeButton(label: "Light", icon: "sun.max.fill", isSelected: !isDark, color: deptColor) {
                                withAnimation(.easeInOut(duration: 0.4)) { appState.isDarkMode = false }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)

                    SettingsDivider(isDark: isDark)

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Accent Colour")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(textPrimary)
                            .padding(.horizontal, 16)

                        HStack(spacing: 12) {
                            ForEach(accentOptions, id: \.0) { option in
                                AccentColorButton(
                                    name:       option.2,
                                    color:      option.1,
                                    isSelected: accentColor == option.0
                                ) {
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                        accentColor = option.0
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 14)
                    }
                }

                // MARK: Governance
                SettingsSection(title: "GOVERNANCE", isDark: isDark) {

                    // confidence threshold
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Auto-Reply Confidence Threshold")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(textPrimary)
                                Text("Emails above this confidence are auto-replied")
                                    .font(.system(size: 11))
                                    .foregroundColor(textTertiary)
                            }
                            Spacer()
                            Text("\(Int(confidenceThreshold * 100))%")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(deptColor)
                                .frame(width: 44)
                        }
                        Slider(value: $confidenceThreshold, in: 0.70...0.99, step: 0.01)
                            .tint(deptColor)
                        HStack {
                            Text("70%").font(.system(size: 10)).foregroundColor(textTertiary)
                            Spacer()
                            Text("99%").font(.system(size: 10)).foregroundColor(textTertiary)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)

                    SettingsDivider(isDark: isDark)

                    // escalation SLA
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Escalation SLA")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(textPrimary)
                            Text("Hours before escalated email triggers alert")
                                .font(.system(size: 11))
                                .foregroundColor(textTertiary)
                        }
                        Spacer()
                        HStack(spacing: 12) {
                            Button {
                                if escalationSLA > 1 { escalationSLA -= 1 }
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .font(.system(size: 20))
                                    .foregroundColor(escalationSLA > 1 ? deptColor : textTertiary)
                            }
                            .buttonStyle(.plain)

                            Text("\(escalationSLA)h")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(textPrimary)
                                .frame(width: 36, alignment: .center)

                            Button {
                                if escalationSLA < 24 { escalationSLA += 1 }
                            } label: {
                                Image(systemName: "plus.circle.fill")
                                    .font(.system(size: 20))
                                    .foregroundColor(escalationSLA < 24 ? deptColor : textTertiary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)

                    SettingsDivider(isDark: isDark)

                    // phishing sensitivity
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Phishing Sensitivity")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(textPrimary)
                            Text("How aggressively to flag suspicious emails")
                                .font(.system(size: 11))
                                .foregroundColor(textTertiary)
                        }
                        Spacer()
                        HStack(spacing: 6) {
                            ForEach(sensitivities, id: \.self) { s in
                                Button {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        phishingSensitivity = s
                                    }
                                } label: {
                                    Text(s)
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundColor(phishingSensitivity == s ? .white : textTertiary)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(phishingSensitivity == s ? sensitivityColor(s).opacity(0.8) : Color.clear)
                                        .clipShape(Capsule())
                                        .overlay(Capsule().stroke(phishingSensitivity == s ? sensitivityColor(s) : borderColor, lineWidth: 1))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                }

                // MARK: Gmail
                SettingsSection(title: "GMAIL INTEGRATION", isDark: isDark) {
                    if let status = gmailStatus, status.connected {
                        // connected state
                        VStack(spacing: 0) {
                            HStack(spacing: 14) {
                                ZStack {
                                    Circle()
                                        .fill(Color(hex: "#EA4335").opacity(0.12))
                                        .frame(width: 44, height: 44)
                                        .overlay(Circle().stroke(Color(hex: "#EA4335").opacity(0.2), lineWidth: 1))
                                    Text(String((status.name ?? "G").prefix(1)).uppercased())
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundColor(Color(hex: "#EA4335"))
                                }
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Circle().fill(Color(hex: "#2ECC71")).frame(width: 6, height: 6)
                                            .shadow(color: Color(hex: "#2ECC71").opacity(0.6), radius: 4)
                                        Text("Gmail Connected")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundColor(Color(hex: "#2ECC71"))
                                    }
                                    Text(status.name ?? "")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundColor(textPrimary)
                                    Text(status.email ?? "")
                                        .font(.system(size: 11))
                                        .foregroundColor(textSecondary)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 3) {
                                    Text("\(status.count ?? 0) emails")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(textPrimary)
                                    Text("inbox")
                                        .font(.system(size: 10))
                                        .foregroundColor(textTertiary)
                                }
                            }
                            .padding(16)

                            SettingsDivider(isDark: isDark)

                            if !fetchMessage.isEmpty {
                                HStack(spacing: 6) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(Color(hex: "#2ECC71"))
                                        .font(.system(size: 12))
                                    Text(fetchMessage)
                                        .font(.system(size: 11))
                                        .foregroundColor(textSecondary)
                                }
                                .padding(.horizontal, 16).padding(.vertical, 10)

                                SettingsDivider(isDark: isDark)
                            }

                            HStack(spacing: 10) {
                                Button {
                                    Task { await fetchGmailEmails() }
                                } label: {
                                    HStack(spacing: 6) {
                                        if isFetching {
                                            ProgressView().tint(.white).scaleEffect(0.7)
                                            Text("Fetching...").font(.system(size: 12, weight: .medium))
                                        } else {
                                            Image(systemName: "arrow.down.circle.fill").font(.system(size: 12))
                                            Text("Fetch Latest Emails").font(.system(size: 12, weight: .medium))
                                        }
                                    }
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 14).padding(.vertical, 8)
                                    .background(Color(hex: "#EA4335").opacity(0.8))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                                .buttonStyle(.plain)
                                .disabled(isFetching)

                                Button {
                                    withAnimation(.spring()) {
                                        gmailStatus  = nil
                                        fetchMessage = ""
                                        // keep credentials saved for Touch ID reconnect
                                        // do NOT delete gmail_email or gmail_password
                                    }
                                } label: {
                                    Text("Disconnect")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(textTertiary)
                                        .padding(.horizontal, 14).padding(.vertical, 8)
                                        .background(isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.04))
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(borderColor, lineWidth: 1))
                                }
                                .buttonStyle(.plain)

                                Spacer()
                            }
                            .padding(.horizontal, 16).padding(.vertical, 12)
                        }

                    } else {
                        // not connected state
                        // if credentials saved — show Touch ID button directly
                        if gmailCredentialsSaved && !showGmailConnect {
                            HStack(spacing: 14) {
                                ZStack {
                                    Circle()
                                        .fill(Color(hex: "#EA4335").opacity(0.08))
                                        .frame(width: 44, height: 44)
                                        .overlay(Circle().stroke(Color(hex: "#EA4335").opacity(0.15), lineWidth: 1))
                                    Image(systemName: "touchid")
                                        .font(.system(size: 20))
                                        .foregroundColor(Color(hex: "#EA4335").opacity(0.7))
                                }
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Tap to reconnect Gmail")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundColor(textPrimary)
                                    Text(KeychainService.shared.read(key: "gmail_email") ?? "")
                                        .font(.system(size: 11))
                                        .foregroundColor(textTertiary)
                                }
                                Spacer()
                                Button {
                                    authenticateWithTouchID()
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: "touchid").font(.system(size: 12))
                                        Text("Connect").font(.system(size: 12, weight: .semibold))
                                    }
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 14).padding(.vertical, 7)
                                    .background(Color(hex: "#EA4335").opacity(0.8))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(16)

                            // option to use different account
                            Button {
                                withAnimation(.spring()) { showGmailConnect = true }
                            } label: {
                                Text("Use different account")
                                    .font(.system(size: 10))
                                    .foregroundColor(textTertiary)
                            }
                            .buttonStyle(.plain)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 12)

                        } else if showGmailConnect {
                            VStack(alignment: .leading, spacing: 12) {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("GMAIL ADDRESS")
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundColor(textTertiary).tracking(3)
                                    TextField("your@gmail.com", text: $gmailEmail)
                                        .textFieldStyle(.plain)
                                        .font(.system(size: 13)).foregroundColor(textPrimary)
                                        .padding(10)
                                        .background(isDark ? Color.white.opacity(0.04) : Color.black.opacity(0.03))
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(borderColor, lineWidth: 1))
                                }

                                VStack(alignment: .leading, spacing: 8) {
                                    Text("APP PASSWORD")
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundColor(textTertiary).tracking(3)
                                    SecureField("xxxx xxxx xxxx xxxx", text: $gmailPassword)
                                        .textFieldStyle(.plain)
                                        .font(.system(size: 13, design: .monospaced)).foregroundColor(textPrimary)
                                        .padding(10)
                                        .background(isDark ? Color.white.opacity(0.04) : Color.black.opacity(0.03))
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(borderColor, lineWidth: 1))
                                    Text("Create at myaccount.google.com/apppasswords")
                                        .font(.system(size: 10)).foregroundColor(textTertiary)
                                }

                                if !connectionError.isEmpty {
                                    HStack(spacing: 6) {
                                        Image(systemName: "exclamationmark.triangle.fill")
                                            .foregroundColor(Color(hex: "#E74C3C")).font(.system(size: 11))
                                        Text(connectionError).font(.system(size: 11)).foregroundColor(Color(hex: "#E74C3C"))
                                    }
                                }

                                HStack(spacing: 10) {
                                    Button {
                                        Task { await connectGmail() }
                                    } label: {
                                        HStack(spacing: 6) {
                                            if isConnecting {
                                                ProgressView().tint(.white).scaleEffect(0.7)
                                                Text("Connecting...").font(.system(size: 12, weight: .semibold))
                                            } else {
                                                Image(systemName: "envelope.badge.shield.half.filled").font(.system(size: 12))
                                                Text("Connect Gmail").font(.system(size: 12, weight: .semibold))
                                            }
                                        }
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 16).padding(.vertical, 9)
                                        .background(
                                            gmailEmail.contains("@") && gmailPassword.count >= 16
                                            ? Color(hex: "#EA4335").opacity(0.85)
                                            : Color.white.opacity(0.08)
                                        )
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(isConnecting || gmailEmail.isEmpty || gmailPassword.isEmpty)

                                    Button {
                                        withAnimation { showGmailConnect = false; connectionError = "" }
                                    } label: {
                                        Text("Cancel").font(.system(size: 12)).foregroundColor(textTertiary)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(16)
                            .transition(.move(edge: .top).combined(with: .opacity))

                        } else {
                            // first time — no saved credentials
                            HStack(spacing: 14) {
                                ZStack {
                                    Circle()
                                        .fill(Color(hex: "#EA4335").opacity(0.08))
                                        .frame(width: 44, height: 44)
                                        .overlay(Circle().stroke(Color(hex: "#EA4335").opacity(0.15), lineWidth: 1))
                                    Image(systemName: "envelope.badge")
                                        .font(.system(size: 18, weight: .light))
                                        .foregroundColor(Color(hex: "#EA4335").opacity(0.7))
                                }
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Connect Gmail")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundColor(textPrimary)
                                    Text("Fetch real emails through the AI pipeline")
                                        .font(.system(size: 11))
                                        .foregroundColor(textTertiary)
                                }
                                Spacer()
                                Button {
                                    withAnimation(.spring()) { showGmailConnect = true }
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: "plus.circle.fill").font(.system(size: 12))
                                        Text("Connect").font(.system(size: 12, weight: .semibold))
                                    }
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 14).padding(.vertical, 7)
                                    .background(Color(hex: "#EA4335").opacity(0.8))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(16)
                        }
                    }
                }

                // MARK: Role
                SettingsSection(title: "VIEW MODE", isDark: isDark) {
                    VStack(spacing: 0) {
                        HStack(spacing: 14) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Manager View")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(textPrimary)
                                Text(appState.userRole == "manager"
                                    ? "Seeing all departments"
                                    : "Seeing your department only")
                                    .font(.system(size: 11))
                                    .foregroundColor(textSecondary)
                            }
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { appState.userRole == "manager" },
                                set: { isManager in
                                    appState.userRole = isManager ? "manager" : "staff"
                                    KeychainService.shared.save(
                                        key: "user_role",
                                        value: isManager ? "manager" : "staff"
                                    )
                                }
                            ))
                            .toggleStyle(SwitchToggleStyle(tint: deptColor))
                        }
                        .padding(16)
                    }
                }

                // MARK: About
                SettingsSection(title: "ABOUT", isDark: isDark) {
                    SettingsRow(label: "Product",    value: "Arbiter",                      isDark: isDark)
                    SettingsDivider(isDark: isDark)
                    SettingsRow(label: "Version",    value: "1.0.0",                        isDark: isDark)
                    SettingsDivider(isDark: isDark)
                    SettingsRow(label: "Built by",   value: "Harshil Thamwala",             isDark: isDark)
                    SettingsDivider(isDark: isDark)
                    SettingsRow(label: "Institution",value: "ARU Cambridge",                isDark: isDark)
                    SettingsDivider(isDark: isDark)
                    SettingsRow(label: "Year",       value: "2026",                         isDark: isDark)
                    SettingsDivider(isDark: isDark)
                    SettingsRow(label: "Compliance", value: "EU AI Act Compliant",          isDark: isDark)
                    SettingsDivider(isDark: isDark)
                    SettingsRow(label: "Security",   value: "macOS Keychain AES-256",       isDark: isDark)
                }

                Spacer().frame(height: 40)
            }
            .padding(32)
        }
        .onAppear {
            // load saved gmail credentials
            if let savedEmail = KeychainService.shared.read(key: "gmail_email") {
                gmailEmail = savedEmail
                gmailCredentialsSaved = true
            }
            if let savedPass = KeychainService.shared.read(key: "gmail_password") {
                gmailPassword = savedPass
            }
            // auto reconnect if both saved
            if !gmailEmail.isEmpty && !gmailPassword.isEmpty {
                Task {
                    let status = await APIService.shared.checkGmailStatus(
                        email: gmailEmail, appPassword: gmailPassword)
                    await MainActor.run {
                        if let s = status, s.connected {
                            gmailStatus = s
                        }
                    }
                }
            }
        }
    }

    func authenticateWithTouchID() {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            connectionError = "Touch ID not available"
            return
        }
        context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics,
                               localizedReason: "Connect Gmail with saved credentials") { success, _ in
            DispatchQueue.main.async {
                if success {
                    let savedEmail = KeychainService.shared.read(key: "gmail_email") ?? self.gmailEmail
                    let savedPass  = KeychainService.shared.read(key: "gmail_password") ?? self.gmailPassword
                    print("Touch ID success — email: \(savedEmail) pass length: \(savedPass.count)")
                    print("All UserDefaults keys: \(UserDefaults.standard.dictionaryRepresentation().keys.filter { $0.contains("arbiter") })")
                    if !savedEmail.isEmpty && !savedPass.isEmpty {
                        self.gmailEmail    = savedEmail
                        self.gmailPassword = savedPass
                        self.isConnecting  = true
                        self.connectionError = ""
                        Task {
                            print("Starting connectGmail...")
                            await self.connectGmail()
                            await MainActor.run {
                                self.isConnecting = false
                                print("connectGmail done — status: \(String(describing: self.gmailStatus))")
                            }
                        }
                    } else {
                        self.connectionError = "No saved credentials found"
                        self.showGmailConnect = true
                    }
                } else {
                    self.connectionError = "Touch ID failed"
                    self.showGmailConnect = true
                }
            }
        }
    }

    func connectGmail() async {
        await MainActor.run { isConnecting = true; connectionError = "" }
        // save credentials immediately so Touch ID works next time
        KeychainService.shared.save(key: "gmail_email",    value: gmailEmail)
        KeychainService.shared.save(key: "gmail_password", value: gmailPassword)
        let status = await APIService.shared.checkGmailStatus(email: gmailEmail, appPassword: gmailPassword)
        await MainActor.run {
            isConnecting = false
            if let s = status, s.connected {
                KeychainService.shared.save(key: "gmail_email",    value: gmailEmail)
                KeychainService.shared.save(key: "gmail_password", value: gmailPassword)
                withAnimation(.spring()) {
                    gmailStatus      = s
                    showGmailConnect = false
                    connectionError  = ""
                }
            } else {
                connectionError = status?.error ?? "Connection failed. Check credentials."
            }
        }
    }

    func fetchGmailEmails() async {
        await MainActor.run { isFetching = true; fetchMessage = "" }
        await appState.fetchGmailToInbox()
        await MainActor.run {
            isFetching   = false
            fetchMessage = appState.gmailFetchMessage
        }
    }

    func sensitivityColor(_ s: String) -> Color {
        switch s {
        case "HIGH":   return Color(hex: "#E74C3C")
        case "MEDIUM": return Color(hex: "#F39C12")
        default:       return Color(hex: "#2ECC71")
        }
    }
}

// MARK: - Settings Section
struct SettingsSection<Content: View>: View {
    let title:   String
    let isDark:  Bool
    @ViewBuilder let content: Content

    var textTertiary: Color { isDark ? .white.opacity(0.35) : Color(hex: "#0A0F1E").opacity(0.35) }
    var cardBg:       Color { isDark ? .white.opacity(0.04) : .black.opacity(0.03) }
    var borderColor:  Color { isDark ? .white.opacity(0.08) : .black.opacity(0.08) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(textTertiary)
                .tracking(2)

            VStack(spacing: 0) {
                content
            }
            .background(cardBg)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(borderColor, lineWidth: 1))
        }
    }
}

// MARK: - Settings Row
struct SettingsRow: View {
    let label:  String
    let value:  String
    let isDark: Bool

    var textPrimary:   Color { isDark ? .white              : Color(hex: "#0A0F1E") }
    var textSecondary: Color { isDark ? .white.opacity(0.5) : Color(hex: "#0A0F1E").opacity(0.5) }

    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(textPrimary)
            Spacer()
            Text(value)
                .font(.system(size: 13))
                .foregroundColor(textSecondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

// MARK: - Settings Divider
struct SettingsDivider: View {
    let isDark: Bool
    var body: some View {
        Divider()
            .background(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.06))
            .padding(.horizontal, 16)
    }
}

// MARK: - Theme Button
struct ThemeButton: View {
    let label:      String
    let icon:       String
    let isSelected: Bool
    let color:      Color
    let action:     () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11))
                Text(label)
                    .font(.system(size: 12, weight: .medium))
            }
            .foregroundColor(isSelected ? .white : .white.opacity(0.4))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(isSelected ? color.opacity(0.8) : Color.white.opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(isSelected ? color : Color.white.opacity(0.08), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Accent Color Button
struct AccentColorButton: View {
    let name:       String
    let color:      Color
    let isSelected: Bool
    let action:     () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(color)
                        .frame(width: 32, height: 32)
                        .shadow(color: color.opacity(isSelected ? 0.5 : 0), radius: 8)

                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                    }
                }
                .overlay(
                    Circle()
                        .stroke(.white.opacity(isSelected ? 0.8 : 0), lineWidth: 2)
                )

                Text(name)
                    .font(.system(size: 10, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(isSelected ? color : .white.opacity(0.4))
            }
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isSelected)
    }
}
