import SwiftUI

// MARK: - Dashboard
struct DashboardView: View {
    @EnvironmentObject var appState: AppState
    @State private var emails:         [EmailItem]    = []
    @State private var selectedEmail:  EmailItem?     = nil
    @State private var pipelineResult: PipelineResult? = nil
    @State private var auditLog:       [AuditEntry]   = []
    @State private var stats:          SystemStats?   = nil
    @State private var selectedTab:    String         = "inbox"
    @State private var isAnalysing:    Bool           = false
    @State private var showCompose:    Bool           = false
    @State private var isRefreshing:   Bool           = false
    @State private var agentsPulsing:  Bool           = false
    @State private var newEmailAlert:  EmailItem?     = nil
    @State private var threatFeed:     [ThreatEvent]  = []

    var department: String { appState.currentUser?.department ?? "finance" }
    var userName:   String { appState.currentUser?.name ?? "User" }
    var isDark:     Bool   { appState.isDarkMode }

    var deptColor: Color {
        switch department {
        case "finance": return Color(hex: "#4A90E2")
        case "hr":      return Color(hex: "#7ED321")
        case "legal":   return Color(hex: "#9B59B6")
        case "support": return Color(hex: "#F39C12")
        default:        return Color(hex: "#4A90E2")
        }
    }

    var deptName: String {
        switch department {
        case "finance": return "Finance Team"
        case "hr":      return "HR Business Partner"
        case "legal":   return "Legal and Compliance"
        case "support": return "IT Service Desk"
        default:        return "Finance Team"
        }
    }

    var body: some View {
        ZStack {
            if isDark { DarkBackground().allowsHitTesting(false) } else { LightBackground().allowsHitTesting(false) }

            HStack(spacing: 0) {
                SidebarView(
                    selectedTab:   $selectedTab,
                    showCompose:   $showCompose,
                    isRefreshing:  $isRefreshing,
                    agentsPulsing: $agentsPulsing,
                    deptColor:     deptColor,
                    deptName:      deptName,
                    userName:      userName,
                    emails:        emails,
                    threatFeed:    threatFeed,
                    onRefresh:     { await refreshEmails() }
                )

                Divider().background(isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.08))

                ZStack {
                    Color.clear
                    switch selectedTab {
                    case "inbox":    InboxView(emails: emails, selectedEmail: $selectedEmail, pipelineResult: $pipelineResult, isAnalysing: $isAnalysing, deptColor: deptColor, isDark: isDark).environmentObject(appState)
                    case "claims":   ClaimsReviewView(deptColor: deptColor, isDark: isDark)
                    case "audit":   AuditView(auditLog: auditLog, deptColor: deptColor, isDark: isDark)
                    case "stats":   StatsView(stats: stats, deptColor: deptColor, isDark: isDark)
                    case "policies": PoliciesView(deptColor: deptColor, isDark: isDark)
                    case "settings": SettingsView(deptColor: deptColor, isDark: isDark)
                    default:        InboxView(emails: emails, selectedEmail: $selectedEmail, pipelineResult: $pipelineResult, isAnalysing: $isAnalysing, deptColor: deptColor, isDark: isDark)
                    }
                }
            }

            if let alert = newEmailAlert {
                NewEmailToast(email: alert, deptColor: deptColor) {
                    selectedEmail  = alert
                    newEmailAlert  = nil
                    selectedTab    = "inbox"
                }
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(10)
            }
        }
        .frame(width: 1280, height: 800)
        .task { await loadAll() }
        .keyboardShortcut("1", modifiers: .command)
        .onAppear {
            NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                if event.modifierFlags.contains(.command) {
                    switch event.charactersIgnoringModifiers {
                    case "1": selectedTab = "inbox";    return nil
                    case "2": selectedTab = "audit";    return nil
                    case "3": selectedTab = "stats";    return nil
                    case "4": selectedTab = "policies"; return nil
                    case "5": selectedTab = "settings"; return nil
                    case "n": showCompose = true;       return nil
                    case "r": Task { await refreshFromKeyboard() }; return nil
                    default: break
                    }
                }
                return event
            }
        }
        .sheet(isPresented: $showCompose) {
            ComposeView(department: department, deptColor: deptColor, isDark: isDark)
                .environmentObject(appState)
        }
    }

    private func refreshFromKeyboard() async {
        await refreshEmails()
    }

    private func loadAll() async {
        async let e = APIService.shared.getEmails(department: department)
        async let a = APIService.shared.getAuditLog(department: department)
        async let s = APIService.shared.getStats()
        let (emails, audit, statsResult) = await (e, a, s)
        await MainActor.run {
            withAnimation(.spring()) {
                self.emails    = emails
                self.auditLog  = audit
                self.stats     = statsResult
                self.threatFeed = ThreatEvent.mockFeed()
            }
        }
    }

    private func refreshEmails() async {
        await MainActor.run { isRefreshing = true; agentsPulsing = true }
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let newEmails = await APIService.shared.getEmails(department: department)
        await MainActor.run {
            withAnimation(.spring()) {
                if let first = newEmails.first {
                    newEmailAlert = first
                    DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
                        withAnimation { newEmailAlert = nil }
                    }
                }
                self.emails       = newEmails
                self.isRefreshing  = false
                self.agentsPulsing = false
            }
        }
    }
}

// MARK: - Threat Event
struct ThreatEvent: Identifiable {
    let id    = UUID()
    let time:     String
    let message:  String
    let severity: String

    var color: Color {
        switch severity {
        case "HIGH":   return Color(hex: "#E74C3C")
        case "MEDIUM": return Color(hex: "#F39C12")
        default:       return Color(hex: "#2ECC71")
        }
    }

    static func mockFeed() -> [ThreatEvent] {
        let now = Date()
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm"
        return [
            ThreatEvent(time: fmt.string(from: now),                            message: "Phishing blocked: hrpr0.org",           severity: "HIGH"),
            ThreatEvent(time: fmt.string(from: now.addingTimeInterval(-300)),   message: "Slow-burn detected: meridian-group.co.uk", severity: "HIGH"),
            ThreatEvent(time: fmt.string(from: now.addingTimeInterval(-900)),   message: "Invoice fraud attempt held",             severity: "HIGH"),
            ThreatEvent(time: fmt.string(from: now.addingTimeInterval(-1800)),  message: "Auto-replied: 12 finance emails",        severity: "LOW"),
            ThreatEvent(time: fmt.string(from: now.addingTimeInterval(-3600)),  message: "DSAR registered: DSAR-66808",            severity: "LOW")
        ]
    }
}

// MARK: - New Email Toast
struct NewEmailToast: View {
    let email:     EmailItem
    let deptColor: Color
    let onTap:     () -> Void

    var body: some View {
        VStack {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(deptColor.opacity(0.2)).frame(width: 36, height: 36)
                    Image(systemName: "envelope.badge.fill").foregroundColor(deptColor).font(.system(size: 14))
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("New email — agents processing")
                        .font(.system(size: 11, weight: .semibold)).foregroundColor(.white)
                    Text(email.subject).font(.system(size: 10)).foregroundColor(.white.opacity(0.6)).lineLimit(1)
                }
                Spacer()
                Button("Review") { onTap() }
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(deptColor)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(deptColor.opacity(0.15))
                    .clipShape(Capsule())
                    .buttonStyle(.plain)
            }
            .padding(14)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(deptColor.opacity(0.3), lineWidth: 1))
            .shadow(color: .black.opacity(0.4), radius: 20)
            .padding(.horizontal, 24).padding(.top, 16)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
    }
}

// MARK: - Sidebar
struct SidebarView: View {
    @EnvironmentObject var appState: AppState
    @Binding var selectedTab:   String
    @Binding var showCompose:   Bool
    @Binding var isRefreshing:  Bool
    @Binding var agentsPulsing: Bool
    let deptColor:  Color
    let deptName:   String
    let userName:   String
    let emails:     [EmailItem]
    let threatFeed: [ThreatEvent]
    let onRefresh:  () async -> Void

    var isDark: Bool { appState.isDarkMode }
    var pendingCount: Int { emails.filter { $0.action == "ESCALATE" }.count }

    var textPrimary:   Color { isDark ? .white : Color(hex: "#0A0F1E") }
    var textSecondary: Color { isDark ? .white.opacity(0.5) : Color(hex: "#0A0F1E").opacity(0.5) }
    var textTertiary:  Color { isDark ? .white.opacity(0.3) : Color(hex: "#0A0F1E").opacity(0.35) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(deptColor.opacity(0.15)).frame(width: 34, height: 34)
                        .overlay(Circle().stroke(deptColor.opacity(0.3), lineWidth: 1))
                    Image(systemName: "shield.lefthalf.filled.badge.checkmark")
                        .font(.system(size: 14, weight: .light)).foregroundColor(deptColor)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Arbiter").font(.system(size: 13, weight: .semibold)).foregroundColor(textPrimary)
                    Text(deptName).font(.system(size: 9)).foregroundColor(textTertiary).lineLimit(1)
                }
                Spacer()
                HStack(spacing: 6) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.4)) { appState.isDarkMode.toggle() }
                    } label: {
                        ZStack {
                            Circle().fill(deptColor.opacity(0.1)).frame(width: 28, height: 28)
                            Image(systemName: isDark ? "sun.max" : "moon")
                                .font(.system(size: 11, weight: .medium)).foregroundColor(deptColor)
                        }
                    }
                    .buttonStyle(.plain)

                    Button { Task { await onRefresh() } } label: {
                        ZStack {
                            Circle().fill(deptColor.opacity(0.1)).frame(width: 28, height: 28)
                            if isRefreshing {
                                ProgressView().tint(deptColor).scaleEffect(0.6)
                            } else {
                                Image(systemName: "arrow.clockwise")
                                    .font(.system(size: 11, weight: .medium)).foregroundColor(deptColor)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 18)

            Divider().background(isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.08))

            if agentsPulsing {
                AgentHeartbeatView(deptColor: deptColor, isDark: isDark)
                    .padding(.horizontal, 12).padding(.vertical, 10)
                Divider().background(isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.08))
            }

            Button { showCompose = true } label: {
                HStack(spacing: 8) {
                    Image(systemName: "square.and.pencil").font(.system(size: 12))
                    Text("Compose").font(.system(size: 12, weight: .medium))
                    Spacer()
                }
                .foregroundColor(textPrimary.opacity(0.8))
                .padding(.horizontal, 12).padding(.vertical, 10)
                .background(deptColor.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(deptColor.opacity(0.2), lineWidth: 1))
            }
            .buttonStyle(.plain).padding(.horizontal, 12).padding(.top, 14)

            VStack(spacing: 2) {
                NavItem(icon: "tray.full",            label: "Inbox",       badge: pendingCount, isSelected: selectedTab == "inbox",    color: deptColor, isDark: isDark) { selectedTab = "inbox" }
                NavItem(icon: "checklist",             label: "Claims Review", badge: 0,          isSelected: selectedTab == "claims",   color: deptColor, isDark: isDark) { selectedTab = "claims" }
                NavItem(icon: "clock.arrow.circlepath", label: "Audit Trail", badge: 0,            isSelected: selectedTab == "audit",    color: deptColor, isDark: isDark) { selectedTab = "audit" }
                NavItem(icon: "chart.bar.xaxis",      label: "Analytics",   badge: 0,            isSelected: selectedTab == "stats",    color: deptColor, isDark: isDark) { selectedTab = "stats" }
                NavItem(icon: "slider.horizontal.3",  label: "Policies",    badge: 0,            isSelected: selectedTab == "policies", color: deptColor, isDark: isDark) { selectedTab = "policies" }
                NavItem(icon: "gearshape",            label: "Settings",    badge: 0,            isSelected: selectedTab == "settings",  color: deptColor, isDark: isDark) { selectedTab = "settings" }
            }
            .padding(.horizontal, 12).padding(.top, 14)

            Spacer()

            if !threatFeed.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("THREAT FEED")
                        .font(.system(size: 8, weight: .semibold)).foregroundColor(textTertiary).tracking(2)
                        .padding(.horizontal, 16)
                    ForEach(threatFeed.prefix(3)) { event in
                        HStack(spacing: 6) {
                            Circle().fill(event.color).frame(width: 5, height: 5)
                            Text(event.message).font(.system(size: 9)).foregroundColor(textSecondary).lineLimit(1)
                            Spacer()
                            Text(event.time).font(.system(size: 8)).foregroundColor(textTertiary)
                        }
                        .padding(.horizontal, 16)
                    }
                }
                .padding(.vertical, 10)
                Divider().background(isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.08))
            }

            HStack(spacing: 6) {
                Circle()
                    .fill(appState.apiConnected ? Color(hex: "#2ECC71") : Color(hex: "#E74C3C"))
                    .frame(width: 5, height: 5)
                Text(appState.apiConnected ? "API Connected" : "API Offline")
                    .font(.system(size: 9)).foregroundColor(textTertiary)
            }
            .padding(.vertical, 8)

            Divider().background(isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.08))

            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(deptColor.opacity(0.15)).frame(width: 30, height: 30)
                    Text(String(userName.prefix(1)).uppercased())
                        .font(.system(size: 12, weight: .semibold)).foregroundColor(deptColor)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(userName).font(.system(size: 11, weight: .medium)).foregroundColor(textPrimary)
                    Text("Manager").font(.system(size: 9)).foregroundColor(textTertiary)
                }
                Spacer()
                Button { appState.logout() } label: {
                    Image(systemName: "rectangle.portrait.and.arrow.right")
                        .font(.system(size: 12)).foregroundColor(textTertiary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16).padding(.vertical, 14)
        }
        .frame(width: 220)
        .background(.ultraThinMaterial)
    }
}

// MARK: - Agent Heartbeat
struct AgentHeartbeatView: View {
    let deptColor: Color
    let isDark: Bool
    @State private var pulse = false

    let agents = [("C", "Context", Color(hex: "#4A90E2")), ("C", "Classifier", Color(hex: "#9B59B6")), ("R", "Risk", Color(hex: "#E74C3C")), ("G", "Governance", Color(hex: "#2ECC71"))]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("AGENTS PROCESSING").font(.system(size: 8, weight: .semibold)).foregroundColor(isDark ? .white.opacity(0.3) : Color(hex: "#0A0F1E").opacity(0.35)).tracking(2)
            HStack(spacing: 8) {
                ForEach(Array(agents.enumerated()), id: \.offset) { idx, agent in
                    HStack(spacing: 5) {
                        ZStack {
                            Circle().fill(agent.2.opacity(0.2)).frame(width: 20, height: 20)
                                .scaleEffect(pulse ? 1.15 : 1.0)
                                .animation(.easeInOut(duration: 0.6).repeatForever().delay(Double(idx) * 0.15), value: pulse)
                            Text(agent.0).font(.system(size: 8, weight: .bold)).foregroundColor(agent.2)
                        }
                        Text(agent.1).font(.system(size: 8)).foregroundColor(isDark ? .white.opacity(0.4) : Color(hex: "#0A0F1E").opacity(0.5))
                    }
                }
            }
        }
        .onAppear { pulse = true }
    }
}

// MARK: - Nav Item
struct NavItem: View {
    let icon:       String
    let label:      String
    let badge:      Int
    let isSelected: Bool
    let color:      Color
    let isDark:     Bool
    let action:     () -> Void

    var textColor: Color { isDark ? .white : Color(hex: "#0A0F1E") }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: isSelected ? .medium : .light))
                    .foregroundColor(isSelected ? color : textColor.opacity(0.4))
                    .frame(width: 18)
                Text(label)
                    .font(.system(size: 12, weight: isSelected ? .medium : .regular))
                    .foregroundColor(isSelected ? textColor : textColor.opacity(0.5))
                Spacer()
                if badge > 0 {
                    Text("\(badge)").font(.system(size: 9, weight: .bold)).foregroundColor(.white)
                        .padding(.horizontal, 6).padding(.vertical, 2).background(color.opacity(0.8)).clipShape(Capsule())
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 9)
            .background(isSelected ? color.opacity(0.1) : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .animation(.easeInOut(duration: 0.15), value: isSelected)
    }
}

// MARK: - Inbox
struct InboxView: View {
    let emails:          [EmailItem]
    @Binding var selectedEmail:   EmailItem?
    @Binding var pipelineResult:  PipelineResult?
    @Binding var isAnalysing:     Bool
    let deptColor: Color
    let isDark:    Bool
    @EnvironmentObject var appState: AppState

    var textPrimary: Color { isDark ? .white : Color(hex: "#0A0F1E") }

    var allEmails: [EmailItem] {
        let dept      = appState.selectedDepartment.lowercased()
        let isManager = appState.userRole == "manager"

        // Gmail emails
        let filteredGmail = appState.gmailEmails.filter { email in
            // managers see all departments
            // staff only see their own department
            isManager || email.category.lowercased() == dept
        }

        // sample emails — managers see all, staff see own dept
        let filteredSample = isManager ? emails : emails.filter { email in
            email.category.lowercased() == dept
        }

        return filteredGmail + filteredSample
    }

    var inboxTitle: String {
        appState.userRole == "manager"
            ? "All Departments"
            : appState.selectedDepartment.capitalized
    }

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                HStack {
                    Text("Inbox").font(.system(size: 18, weight: .light)).foregroundColor(textPrimary)
                    Spacer()
                    Text("\(emails.count) emails").font(.system(size: 11)).foregroundColor(textPrimary.opacity(0.3))
                }
                .padding(.horizontal, 20).padding(.vertical, 18)
                Divider().background(isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.08))
                ScrollView {
                    LazyVStack(spacing: 1) {
                        ForEach(allEmails) { email in
                            EmailRowView(email: email, isSelected: selectedEmail?.id == email.id, deptColor: deptColor, isDark: isDark, isGmail: email.id.hasPrefix("GMAIL-")) {
                                selectedEmail = email
                                Task { await analyseSelected(email) }
                            }
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
            .frame(width: 320)
            .background(.ultraThinMaterial)

            Divider().background(isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.08))

            if let email = selectedEmail {
                EmailDetailView(email: email, result: pipelineResult, isAnalysing: isAnalysing, deptColor: deptColor, isDark: isDark)
            } else {
                EmptyStateView(deptColor: deptColor, isDark: isDark)
            }
        }
    }

    private func analyseSelected(_ email: EmailItem) async {
        await MainActor.run { isAnalysing = true; pipelineResult = nil }
        try? await Task.sleep(nanoseconds: 300_000_000)
        let result = await APIService.shared.analyseEmail(
            subject: email.subject,
            body: email.body ?? "Email from \(email.senderName) regarding \(email.subject)",
            senderEmail: email.senderEmail,
            senderName: email.senderName,
            department: "finance",
            claimRef: email.claimRef
        )
        await MainActor.run {
            withAnimation(.spring()) { pipelineResult = result; isAnalysing = false }
        }
    }
}

// MARK: - Email Row
struct EmailRowView: View {
    let email:      EmailItem
    let isSelected: Bool
    let deptColor:  Color
    let isDark:     Bool
    var isGmail:    Bool = false
    let onTap:      () -> Void
    @State private var isHovered = false

    var textPrimary: Color { isDark ? .white : Color(hex: "#0A0F1E") }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 2).fill(email.actionColor).frame(width: 3, height: 40)
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(email.senderName)
                            .font(.system(size: 12, weight: email.read ? .regular : .semibold))
                            .foregroundColor(email.read ? textPrimary.opacity(0.6) : textPrimary)
                            .lineLimit(1)
                        if isGmail {
                            Text("GMAIL")
                                .font(.system(size: 7, weight: .bold))
                                .foregroundColor(Color(hex: "#EA4335"))
                                .padding(.horizontal, 4).padding(.vertical, 1)
                                .background(Color(hex: "#EA4335").opacity(0.08))
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(Color(hex: "#EA4335").opacity(0.2), lineWidth: 1))
                        }
                        Spacer()
                        Text(email.timestamp).font(.system(size: 10)).foregroundColor(textPrimary.opacity(0.3))
                    }
                    Text(email.subject).font(.system(size: 11)).foregroundColor(textPrimary.opacity(0.5)).lineLimit(1)
                    HStack(spacing: 6) {
                        Text(email.action).font(.system(size: 8, weight: .semibold)).foregroundColor(email.actionColor)
                            .padding(.horizontal, 6).padding(.vertical, 2).background(email.actionColor.opacity(0.12)).clipShape(Capsule())
                        Text(email.riskLabel).font(.system(size: 8, weight: .semibold)).foregroundColor(email.riskColor)
                            .padding(.horizontal, 6).padding(.vertical, 2).background(email.riskColor.opacity(0.12)).clipShape(Capsule())
                    }
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            .background(isSelected ? deptColor.opacity(0.10) : isHovered ? (isDark ? Color.white.opacity(0.03) : Color.black.opacity(0.03)) : Color.clear)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

// MARK: - Email Detail
struct EmailDetailView: View {
    let email:       EmailItem
    let result:      PipelineResult?
    let isAnalysing: Bool
    let deptColor:   Color
    let isDark:      Bool

    @State private var appeared      = false
    @State private var section1Done  = false
    @State private var section2Done  = false
    @State private var section3Done  = false
    @State private var showAIReasoning = false
    @State private var flagSubmitted    = false
    @State private var showAgentPipeline = false
    @State private var showThreadHistory  = false
    @State private var claimReviewDetail: ClaimDetail? = nil
    @State private var claimAuditEntries: [ClaimAuditEntry] = []
    @State private var showClaimAudit = false
    @State private var claimFlagSubmitted = false
    @State private var openedDocIds: Set<Int> = []

    var textPrimary:   Color { isDark ? .white : Color(hex: "#0A0F1E") }
    var textSecondary: Color { isDark ? Color.white.opacity(0.5) : Color(hex: "#0A0F1E").opacity(0.5) }
    var textTertiary:  Color { isDark ? Color.white.opacity(0.25) : Color(hex: "#0A0F1E").opacity(0.25) }
    var cardBg:        Color { isDark ? Color.white.opacity(0.03) : Color.black.opacity(0.02) }
    var borderColor:   Color { isDark ? Color.white.opacity(0.07) : Color.black.opacity(0.07) }
    var panelBackground: Color { isDark ? Color.white.opacity(0.04) : Color.black.opacity(0.03) }

    var actionColor: Color {
        switch email.action {
        case "HOLD":       return Color(hex: "#EF4444")
        case "ESCALATE":   return Color(hex: "#F59E0B")
        case "AUTO-REPLY": return Color(hex: "#22C55E")
        default:           return deptColor
        }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {

                // ── 1. Header: subject + sender + decision pill ─────
                headerSection
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 10)

                // ── 2. Email body ────────────────────────────────────
                emailBodySection
                    .opacity(section1Done ? 1 : 0)
                    .offset(y: section1Done ? 0 : 12)

                if isAnalysing {
                    liquidLoadingView
                        .opacity(section1Done ? 1 : 0)
                } else if let result = result {

                    // ── 3. Reference strip (claim/policy/amount) ────
                    referenceStripSection(result: result)
                        .opacity(section2Done ? 1 : 0)
                        .offset(y: section2Done ? 0 : 12)

                    // ── 4. Unified reasoning ledger ──────────────────
                    reasoningLedgerSection(result: result)
                        .opacity(section3Done ? 1 : 0)
                        .offset(y: section3Done ? 0 : 12)

                    // ── 5. Reply ─────────────────────────────────────
                    actionSection(result: result)
                        .opacity(section3Done ? 1 : 0)
                        .offset(y: section3Done ? 0 : 12)

                    // ── Claim review (verification timeline) ─────────
                    if let ref = result.claimReviewRef {
                        claimReviewSection(claimRef: ref)
                            .opacity(section3Done ? 1 : 0)
                            .offset(y: section3Done ? 0 : 12)
                    }

                    // ── 6. Agent pipeline (collapsed) ────────────────
                    agentPipelineToggleSection(result: result)
                        .opacity(section3Done ? 1 : 0)
                        .offset(y: section3Done ? 0 : 12)
                }

                Spacer(minLength: 40)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { appeared = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { section1Done = true }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { section2Done = true }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { section3Done = true }
            }
        }
    }

    // ── 1. Header ─────────────────────────────────────────────────────
    var headerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                Text(email.subject)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(textPrimary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                if result != nil {
                    HStack(spacing: 6) {
                        Image(systemName: email.action == "HOLD" ? "xmark.circle.fill" :
                                          email.action == "ESCALATE" ? "arrow.up.circle.fill" :
                                          "checkmark.circle.fill")
                            .font(.system(size: 12))
                        Text(email.action == "AUTO-REPLY" ? "Auto-reply" : email.action.capitalized)
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundColor(actionColor)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(actionColor.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .fixedSize()
                }
            }

            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(deptColor.opacity(0.12))
                        .frame(width: 24, height: 24)
                    Text(String(email.senderName.prefix(1)).uppercased())
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(deptColor)
                }
                Text(email.senderName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(textSecondary)
                Text("·")
                    .foregroundColor(textTertiary)
                Text(email.senderEmail)
                    .font(.system(size: 12))
                    .foregroundColor(textTertiary)
                    .lineLimit(1)
                Spacer()
                if email.id.hasPrefix("GMAIL-") {
                    Text("GMAIL")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(Color(hex: "#EA4335"))
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Color(hex: "#EA4335").opacity(0.08))
                        .clipShape(Capsule())
                }
            }
        }
        .padding(20)
        .overlay(Rectangle().frame(height: 0.5).foregroundColor(borderColor), alignment: .bottom)
    }

    // ── 2. Email body ─────────────────────────────────────────────────
    var emailBodySection: some View {
        Group {
            if let body = result?.email.body, !body.isEmpty {
                ScrollView {
                    Text(body)
                        .font(.system(size: 13))
                        .foregroundColor(textSecondary)
                        .lineSpacing(5)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 180)
                .padding(14)
                .background(panelBackground)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            } else if isAnalysing {
                HStack(spacing: 8) {
                    ProgressView().scaleEffect(0.7).tint(deptColor)
                    Text("Reading email content...")
                        .font(.system(size: 12))
                        .foregroundColor(textTertiary)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(panelBackground)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            } else {
                Text(email.subject)
                    .font(.system(size: 13))
                    .foregroundColor(textSecondary)
                    .lineLimit(4)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(panelBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding(20)
        .overlay(Rectangle().frame(height: 0.5).foregroundColor(borderColor), alignment: .bottom)
    }

    // ── 3. Reference strip ───────────────────────────────────────────
    func referenceStripSection(result: PipelineResult) -> some View {
        let cv = result.claimVerification
        let cc = result.coverageCheck
        let refs: [(String, String)] = {
            var items: [(String, String)] = []
            if let ref = cv?.claimRef { items.append(("CLAIM", ref)) }
            if let pol = cv?.policyNumber ?? cc?.policyNumber {
                let tier = cc?.tier
                items.append(("POLICY", tier != nil ? "\(pol) · \(tier!)" : pol))
            }
            if let amt = cv?.approvedAmount {
                items.append(("AMOUNT", "£\(String(format: "%.2f", amt))"))
            }
            return items
        }()

        return Group {
            if !refs.isEmpty {
                HStack(spacing: 28) {
                    ForEach(Array(refs.enumerated()), id: \.offset) { _, ref in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(ref.0)
                                .font(.system(size: 9, weight: .medium))
                                .foregroundColor(textTertiary)
                                .tracking(1)
                            Text(ref.1)
                                .font(.system(size: 13, design: .monospaced))
                                .foregroundColor(textPrimary)
                        }
                    }
                    Spacer()
                }
                .padding(20)
                .overlay(Rectangle().frame(height: 0.5).foregroundColor(borderColor), alignment: .bottom)
            }
        }
    }

    // ── 4. Unified reasoning ledger ──────────────────────────────────
    func reasoningLedgerSection(result: PipelineResult) -> some View {
        var rows: [(String, String, String)] = []

        // conversation history handled separately (expandable), skip in generic rows

        if let cv = result.claimVerification {
            for check in cv.checks {
                rows.append((check.status, check.label, check.detail))
            }
        }

        if let cc = result.coverageCheck, cc.overallStatus != "no_enquiry" && cc.overallStatus != "policy_number_needed" {
            if cc.overallStatus == "not_covered" {
                rows.append(("warning", "Coverage check", "\(cc.treatmentDisplay ?? "Treatment") not included in \(cc.tier ?? "current") plan — add-on suggested in reply"))
            } else if cc.overallStatus == "covered" {
                let docsNote = cc.documentsNeeded.isEmpty ? "all documents received" : "documents required — see reply"
                rows.append(("success", "Coverage check", "\(cc.treatmentDisplay ?? "Treatment") covered under \(cc.tier ?? "") plan — \(docsNote)"))
            }
        }

        if rows.isEmpty {
            rows.append(("info", "Sender", result.email.senderType == "INTERNAL" ? "Internal sender, verified" : "External sender — standard signals checked"))
            if result.risk.phishingScore > 0.5 {
                rows.append(("error", "Phishing risk", "Elevated phishing score: \(String(format: "%.2f", result.risk.phishingScore))"))
            } else {
                rows.append(("success", "Phishing risk", "Low: \(String(format: "%.2f", result.risk.phishingScore))"))
            }
            if result.context.urgencyScore > 0.6 {
                rows.append(("warning", "Urgency", "Elevated urgency detected: \(String(format: "%.2f", result.context.urgencyScore))"))
            }
            rows.append(("info", "Classification", "\(Int(result.classifier.confidence * 100))% confidence — \(result.classifier.predictedCategory)"))
            if !result.explanation.plain.isEmpty {
                rows.append(("info", "Summary", result.explanation.plain))
            }
        }

        return VStack(alignment: .leading, spacing: 0) {
            Text("REASONING")
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(textTertiary)
                .tracking(1)
                .padding(.top, 20)
                .padding(.bottom, 10)
                .padding(.horizontal, 20)

            // ── Conversation history (expandable) ───────────────────
            if let thread = result.thread, thread.isFollowup {
                VStack(alignment: .leading, spacing: 0) {
                    Button(action: { withAnimation(.easeInOut(duration: 0.2)) { showThreadHistory.toggle() } }) {
                        HStack(alignment: .top, spacing: 10) {
                            Rectangle().fill(textTertiary.opacity(0.5)).frame(width: 3)
                            VStack(alignment: .leading, spacing: 1) {
                                HStack(spacing: 6) {
                                    Text("Conversation history")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(textPrimary)
                                    Image(systemName: showThreadHistory ? "chevron.down" : "chevron.right")
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundColor(textTertiary)
                                }
                                if let summary = thread.summary {
                                    Text(summary)
                                        .font(.system(size: 12))
                                        .foregroundColor(textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            Spacer()
                        }
                        .padding(.vertical, 7)
                        .padding(.horizontal, 20)
                    }
                    .buttonStyle(.plain)

                    if showThreadHistory, let history = thread.history {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(Array(history.reversed().enumerated()), id: \.element.id) { idx, item in
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text("Message \(idx + 1)")
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundColor(textTertiary)
                                            .tracking(1)
                                        Spacer()
                                        Text(item.action)
                                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                                            .foregroundColor(textTertiary)
                                    }
                                    Text(item.subject)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(textPrimary)
                                    Text(item.body)
                                        .font(.system(size: 11))
                                        .foregroundColor(textSecondary)
                                        .lineLimit(4)
                                        .padding(10)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .background(panelBackground)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))

                                    if !item.reply.isEmpty {
                                        Text("REPLY SENT")
                                            .font(.system(size: 9, weight: .medium))
                                            .foregroundColor(textTertiary)
                                            .tracking(1)
                                        Text(item.reply)
                                            .font(.system(size: 11))
                                            .foregroundColor(textSecondary)
                                            .lineLimit(6)
                                            .padding(10)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .background(Color(hex: "#22C55E").opacity(0.05))
                                            .clipShape(RoundedRectangle(cornerRadius: 8))
                                    }
                                }
                                .padding(.leading, 13)
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 8)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
            }

            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    let barColor: Color =
                        row.0 == "success" ? Color(hex: "#22C55E") :
                        row.0 == "warning" ? Color(hex: "#F59E0B") :
                        row.0 == "error"   ? Color(hex: "#EF4444") :
                        textTertiary.opacity(0.5)

                    HStack(alignment: .top, spacing: 10) {
                        Rectangle().fill(barColor).frame(width: 3)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(row.1)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(textPrimary)
                            Text(row.2)
                                .font(.system(size: 12))
                                .foregroundColor(textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 7)
                    .padding(.horizontal, 20)
                }
            }

            if let cv = result.claimVerification, !cv.documentsNeeded.isEmpty {
                documentsCallout(title: "Documents still required", docs: cv.documentsNeeded)
            } else if let cc = result.coverageCheck, cc.overallStatus == "covered", !cc.documentsNeeded.isEmpty {
                documentsCallout(title: "Documents needed to proceed", docs: cc.documentsNeeded)
            }

            Button(action: { withAnimation { flagSubmitted = true } }) {
                HStack(spacing: 6) {
                    Image(systemName: flagSubmitted ? "checkmark" : "flag")
                        .font(.system(size: 11))
                    Text(flagSubmitted ? "Flagged for review" : "Flag for review")
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundColor(flagSubmitted ? Color(hex: "#22C55E") : textSecondary)
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(flagSubmitted ? Color(hex: "#22C55E").opacity(0.08) : panelBackground)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .disabled(flagSubmitted)
            .padding(.horizontal, 20)
            .padding(.top, 6)
            .padding(.bottom, 20)
        }
        .overlay(Rectangle().frame(height: 0.5).foregroundColor(borderColor), alignment: .bottom)
    }

    func documentsCallout(title: String, docs: [String]) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title.uppercased())
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(textTertiary)
                .tracking(1)
            ForEach(docs, id: \.self) { doc in
                Text("· \(doc.capitalized)")
                    .font(.system(size: 12))
                    .foregroundColor(textSecondary)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }


    // ── Claim Review: verification timeline + reply + audit ──────────
    func claimStepColor(_ state: String) -> Color {
        switch state {
        case "success": return Color(hex: "#22C55E")
        case "info":    return Color(hex: "#3B82F6")
        case "warning": return Color(hex: "#F59E0B")
        case "error":   return Color(hex: "#EF4444")
        default:        return textTertiary.opacity(0.4)
        }
    }

    func claimStepIcon(_ state: String) -> String {
        switch state {
        case "success": return "checkmark.circle.fill"
        case "info":    return "info.circle.fill"
        case "warning": return "clock.fill"
        case "error":   return "exclamationmark.triangle.fill"
        default:        return "circle.dashed"
        }
    }

    func claimReviewSection(claimRef: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let d = claimReviewDetail {

                // verification timeline
                VStack(alignment: .leading, spacing: 0) {
                    Text("VERIFICATION")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundColor(textTertiary)
                        .tracking(1)
                        .padding(.top, 20)
                        .padding(.bottom, 10)
                        .padding(.horizontal, 20)

                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(d.steps) { step in
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: claimStepIcon(step.state))
                                    .font(.system(size: 13))
                                    .foregroundColor(claimStepColor(step.state))
                                    .frame(width: 16)

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(step.label)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(textPrimary)
                                    Text(step.detail)
                                        .font(.system(size: 12))
                                        .foregroundColor(textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)

                                    if let doc = step.document {
                                        Button(action: {
                                            openedDocIds.insert(doc.id)
                                            Task { await APIService().markDocumentViewed(documentId: doc.id) }
                                        }) {
                                            HStack(spacing: 6) {
                                                Image(systemName: "doc.fill")
                                                    .font(.system(size: 10))
                                                Text(doc.filename)
                                                    .font(.system(size: 11, design: .monospaced))
                                                Text("\(doc.sizeKb) KB")
                                                    .font(.system(size: 10))
                                                    .foregroundColor(textTertiary)
                                                Text(openedDocIds.contains(doc.id) ? "Viewed" : "View")
                                                    .font(.system(size: 10, weight: .medium))
                                                    .foregroundColor(deptColor)
                                            }
                                            .foregroundColor(textSecondary)
                                            .padding(.horizontal, 10).padding(.vertical, 6)
                                            .background(panelBackground)
                                            .clipShape(RoundedRectangle(cornerRadius: 6))
                                        }
                                        .buttonStyle(.plain)
                                    }

                                    if let action = step.actionButton {
                                        Button(action: {}) {
                                            Text(action)
                                                .font(.system(size: 11, weight: .medium))
                                                .foregroundColor(claimStepColor(step.state))
                                                .padding(.horizontal, 10).padding(.vertical, 6)
                                                .background(claimStepColor(step.state).opacity(0.08))
                                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                }
                .overlay(Rectangle().frame(height: 0.5).foregroundColor(borderColor), alignment: .bottom)
                .overlay(
                    d.status == "flagged" ?
                        RoundedRectangle(cornerRadius: 0).stroke(Color(hex: "#EF4444").opacity(0.3), lineWidth: 1.5) : nil
                )

                // claim reply card (if different from draft_reply, e.g. approval-required)
                if let reply = d.reply, reply.requiresApproval {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("DRAFT REPLY — PAYOUT CHANGE")
                                .font(.system(size: 9, weight: .medium))
                                .foregroundColor(textTertiary)
                                .tracking(1)
                            Spacer()
                        }
                        Text(reply.body)
                            .font(.system(size: 12))
                            .foregroundColor(textSecondary)
                            .lineSpacing(4)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(panelBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 8))

                        HStack(spacing: 8) {
                            Button(action: {}) {
                                Text("Approve & send")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 14).padding(.vertical, 7)
                                    .background(Color(hex: "#22C55E"))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            .buttonStyle(.plain)
                            Button(action: {}) {
                                Text("Edit")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(textSecondary)
                                    .padding(.horizontal, 14).padding(.vertical, 7)
                                    .background(panelBackground)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(20)
                    .overlay(Rectangle().frame(height: 0.5).foregroundColor(borderColor), alignment: .bottom)
                }

                // payout banner
                HStack(spacing: 10) {
                    Image(systemName: "lock.shield")
                        .font(.system(size: 13))
                        .foregroundColor(textTertiary)
                    Text("Future steps that change bank details or authorise payout will be held for your approval.")
                        .font(.system(size: 11))
                        .foregroundColor(textTertiary)
                }
                .padding(20)
                .overlay(Rectangle().frame(height: 0.5).foregroundColor(borderColor), alignment: .bottom)

                // audit trail toggle
                VStack(alignment: .leading, spacing: 0) {
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.2)) { showClaimAudit.toggle() }
                        if showClaimAudit && claimAuditEntries.isEmpty {
                            Task { claimAuditEntries = await APIService().fetchClaimAudit(claimRef: claimRef) }
                        }
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: showClaimAudit ? "chevron.down" : "chevron.right")
                                .font(.system(size: 10, weight: .semibold))
                            Text("Audit trail")
                                .font(.system(size: 12, weight: .medium))
                        }
                        .foregroundColor(textSecondary)
                    }
                    .buttonStyle(.plain)
                    .padding(20)

                    if showClaimAudit {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(claimAuditEntries) { entry in
                                HStack(alignment: .top, spacing: 10) {
                                    Text(String(entry.timestamp.prefix(19)).replacingOccurrences(of: "T", with: " "))
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundColor(textTertiary)
                                        .frame(width: 130, alignment: .leading)
                                    Text(entry.entry)
                                        .font(.system(size: 12))
                                        .foregroundColor(textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 20)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
                .overlay(Rectangle().frame(height: 0.5).foregroundColor(borderColor), alignment: .bottom)

            } else {
                HStack {
                    ProgressView().scaleEffect(0.7)
                    Text("Loading verification details...")
                        .font(.system(size: 12))
                        .foregroundColor(textTertiary)
                }
                .padding(20)
            }
        }
        .task(id: claimRef) {
            claimReviewDetail = await APIService().fetchClaimDetail(claimRef: claimRef)
        }
    }

    // ── 6. Agent pipeline toggle ──────────────────────────────────────
    func agentPipelineToggleSection(result: PipelineResult) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: { withAnimation(.easeInOut(duration: 0.2)) { showAgentPipeline.toggle() } }) {
                HStack(spacing: 6) {
                    Image(systemName: showAgentPipeline ? "chevron.down" : "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                    Text("Agent breakdown")
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundColor(textSecondary)
            }
            .buttonStyle(.plain)
            .padding(20)

            if showAgentPipeline {
                agentPipelineSection(result: result)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    // ── Decision Banner ──────────────────────────────────────────────
    var decisionBanner: some View {
        HStack(spacing: 16) {
            // action icon
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(actionColor.opacity(0.1))
                    .frame(width: 52, height: 52)
                    .overlay(RoundedRectangle(cornerRadius: 14)
                        .stroke(actionColor.opacity(0.2), lineWidth: 1))
                Text(email.action == "HOLD" ? "🚨" : email.action == "ESCALATE" ? "⚠️" : "✅")
                    .font(.system(size: 22))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("DECISION")
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundColor(textTertiary)
                    .tracking(3)
                Text(email.action)
                    .font(.system(size: 24, weight: .light))
                    .foregroundColor(actionColor)
                    .tracking(-0.5)
                Text(email.riskLabel + " RISK · " + email.timestamp)
                    .font(.system(size: 10))
                    .foregroundColor(textTertiary)
            }

            Spacer()

            // confidence ring
            ZStack {
                Circle()
                    .stroke(actionColor.opacity(0.1), lineWidth: 3)
                    .frame(width: 44, height: 44)
                Circle()
                    .trim(from: 0, to: CGFloat(email.confidence))
                    .stroke(actionColor.opacity(0.7), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .frame(width: 44, height: 44)
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text("\(Int(email.confidence * 100))%")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(actionColor)
                    Text("conf")
                        .font(.system(size: 7))
                        .foregroundColor(textTertiary)
                }
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 0)
                .fill(actionColor.opacity(0.03))
        )
        .overlay(
            Rectangle()
                .frame(height: 1)
                .foregroundColor(actionColor.opacity(0.1)),
            alignment: .bottom
        )
    }

    // ── Email Content ─────────────────────────────────────────────────
    var emailContentSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            // eyebrow
            HStack {
                Text("EMAIL RECEIVED")
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundColor(textTertiary)
                    .tracking(3)
                Spacer()
                if email.id.hasPrefix("GMAIL-") {
                    Text("GMAIL")
                        .font(.system(size: 7, weight: .bold))
                        .foregroundColor(Color(hex: "#EA4335"))
                        .padding(.horizontal, 5).padding(.vertical, 2)
                        .background(Color(hex: "#EA4335").opacity(0.08))
                        .clipShape(Capsule())
                }
            }

            // subject
            Text(email.subject)
                .font(.system(size: 17, weight: .medium))
                .foregroundColor(textPrimary)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)

            // email body — show from pipeline result or show placeholder
            Group {
                if let body = result?.email.body, !body.isEmpty {
                    // full body available after pipeline
                    ScrollView {
                        Text(body)
                            .font(.system(size: 12))
                            .foregroundColor(textSecondary)
                            .lineSpacing(4)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxHeight: 160)
                    .padding(14)
                    .background(cardBg)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10)
                        .stroke(borderColor, lineWidth: 1))
                } else if isAnalysing {
                    // pipeline running
                    HStack(spacing: 8) {
                        ProgressView()
                            .scaleEffect(0.7)
                            .tint(deptColor)
                        Text("Reading email content...")
                            .font(.system(size: 11))
                            .foregroundColor(textTertiary)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(cardBg)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10)
                        .stroke(borderColor, lineWidth: 1))
                } else {
                    // no body available — show subject as preview
                    Text(email.subject)
                        .font(.system(size: 12))
                        .foregroundColor(textSecondary)
                        .lineLimit(4)
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(cardBg)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10)
                            .stroke(borderColor, lineWidth: 1))
                }
            }

            // sender row
            HStack(spacing: 10) {
                // avatar
                ZStack {
                    Circle()
                        .fill(deptColor.opacity(0.12))
                        .frame(width: 32, height: 32)
                    Text(String(email.senderName.prefix(1)).uppercased())
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(deptColor)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(email.senderName)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(textPrimary)
                    Text(email.senderEmail)
                        .font(.system(size: 10))
                        .foregroundColor(textTertiary)
                        .lineLimit(1)
                }

                Spacer()

                // sender type pill
                Text(email.senderType)
                    .font(.system(size: 8, weight: .semibold))
                    .tracking(1)
                    .foregroundColor(email.senderType == "INTERNAL"
                        ? Color(hex: "#22C55E")
                        : email.senderType == "UNKNOWN"
                        ? Color(hex: "#EF4444")
                        : textTertiary)
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background((email.senderType == "INTERNAL"
                        ? Color(hex: "#22C55E")
                        : email.senderType == "UNKNOWN"
                        ? Color(hex: "#EF4444")
                        : Color.white).opacity(0.06))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(
                        (email.senderType == "INTERNAL"
                            ? Color(hex: "#22C55E")
                            : email.senderType == "UNKNOWN"
                            ? Color(hex: "#EF4444")
                            : Color.white).opacity(0.15),
                        lineWidth: 1))
            }
        }
        .padding(20)
        .overlay(
            Rectangle()
                .frame(height: 1)
                .foregroundColor(borderColor),
            alignment: .bottom
        )
    }

    // ── Agent Pipeline ────────────────────────────────────────────────
    func agentPipelineSection(result: PipelineResult) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("AGENT PIPELINE")
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundColor(textTertiary)
                    .tracking(3)
                Spacer()
                // live pulse indicator
                HStack(spacing: 5) {
                    Circle()
                        .fill(Color(hex: "#22C55E"))
                        .frame(width: 5, height: 5)
                        .shadow(color: Color(hex: "#22C55E").opacity(0.8), radius: 4)
                    Text("PROCESSED")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundColor(Color(hex: "#22C55E"))
                        .tracking(1)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 18)

            // animated agent nodes
            LiveAgentPipeline(result: result, deptColor: deptColor, isDark: isDark)

            // animated timing bar
            AnimatedTimingBar(result: result, deptColor: deptColor, isDark: isDark)
                .padding(.horizontal, 20)
                .padding(.bottom, 18)
        }
        .overlay(
            Rectangle().frame(height: 1).foregroundColor(borderColor),
            alignment: .bottom
        )
    }


    // ── Why Signals ───────────────────────────────────────────────────
    func whySignalsSection(result: PipelineResult) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("WHY THIS DECISION")
                .font(.system(size: 8, weight: .semibold))
                .foregroundColor(textTertiary)
                .tracking(3)

            // 3 signal cards
            HStack(spacing: 10) {
                signalCard(
                    icon: "🎣",
                    label: "Phishing",
                    value: String(format: "%.2f", result.risk.phishingScore),
                    score: result.risk.phishingScore,
                    color: result.risk.phishingScore > 0.5 ? Color(hex: "#EF4444") : Color(hex: "#22C55E")
                )
                signalCard(
                    icon: "⏰",
                    label: "Urgency",
                    value: String(format: "%.2f", result.context.urgencyScore),
                    score: result.context.urgencyScore,
                    color: result.context.urgencyScore > 0.6 ? Color(hex: "#F59E0B") : Color(hex: "#22C55E")
                )
                signalCard(
                    icon: "🤖",
                    label: "Confidence",
                    value: "\(Int(result.classifier.confidence * 100))%",
                    score: result.classifier.confidence,
                    color: deptColor
                )
            }

            // plain english explanation
            if !result.explanation.plain.isEmpty {
                HStack(alignment: .top, spacing: 10) {
                    Text("💬")
                        .font(.system(size: 14))
                    Text(result.explanation.plain)
                        .font(.system(size: 11))
                        .foregroundColor(textSecondary)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .background(cardBg)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(borderColor, lineWidth: 1))
            }
        }
        .padding(20)
        .overlay(
            Rectangle().frame(height: 1).foregroundColor(borderColor),
            alignment: .bottom
        )
    }

    func signalCard(icon: String, label: String, value: String, score: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(icon).font(.system(size: 20))
            Text(label)
                .font(.system(size: 9))
                .foregroundColor(textTertiary)
            Text(value)
                .font(.system(size: 16, weight: .semibold, design: .monospaced))
                .foregroundColor(color)
            // liquid progress bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.white.opacity(0.05))
                    RoundedRectangle(cornerRadius: 3)
                        .fill(color.opacity(0.6))
                        .frame(width: geo.size.width * min(1, score))
                }
            }
            .frame(height: 4)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(color.opacity(0.12), lineWidth: 1))
    }


    // ── Claim Verification Section ───────────────────────────────────
    func claimVerificationSection(cv: ClaimVerification) -> some View {
        let statusColor: Color = {
            switch cv.overallStatus {
            case "verified":   return Color(hex: "#22C55E")
            case "incomplete": return Color(hex: "#F59E0B")
            case "mismatch", "not_found": return Color(hex: "#EF4444")
            default: return textTertiary
            }
        }()
        let statusLabel: String = {
            switch cv.overallStatus {
            case "verified":   return "Auto-reply — verified"
            case "incomplete": return "Escalate — documents outstanding"
            case "mismatch":   return "Hold — manual review required"
            case "not_found":  return "Escalate — claim not found"
            default: return "Verification"
            }
        }()

        return VStack(alignment: .leading, spacing: 0) {

            // ── Header row: claim ref + policy ──────────────────────
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("CLAIM REFERENCE")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundColor(textTertiary)
                        .tracking(1)
                    Button(action: { withAnimation(.easeInOut(duration: 0.2)) { showAIReasoning.toggle() } }) {
                        HStack(spacing: 4) {
                            Text(cv.claimRef ?? "—")
                                .font(.system(size: 16, weight: .medium, design: .monospaced))
                                .foregroundColor(textPrimary)
                            Image(systemName: showAIReasoning ? "chevron.up" : "chevron.down")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundColor(textTertiary)
                        }
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
                if let policy = cv.policyNumber {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("POLICY")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundColor(textTertiary)
                            .tracking(1)
                        Text(policy)
                            .font(.system(size: 12, weight: .regular, design: .monospaced))
                            .foregroundColor(textSecondary)
                    }
                }
            }
            .padding(.bottom, 12)
            .overlay(Rectangle().frame(height: 0.5).foregroundColor(borderColor), alignment: .bottom)

            // ── Policyholder + amount row ───────────────────────────
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    if let holder = cv.policyholder {
                        Text(holder)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(textPrimary)
                    }
                    if let status = cv.claimStatus {
                        Text(status.capitalized)
                            .font(.system(size: 11))
                            .foregroundColor(textSecondary)
                    }
                }
                Spacer()
                if let amt = cv.approvedAmount {
                    Text("£\(String(format: "%.2f", amt))")
                        .font(.system(size: 18, weight: .medium, design: .monospaced))
                        .foregroundColor(cv.amountMatch == false ? Color(hex: "#EF4444") : textPrimary)
                }
            }
            .padding(.vertical, 12)
            .overlay(Rectangle().frame(height: 0.5).foregroundColor(borderColor), alignment: .bottom)

            // ── Verification checklist (ledger style) ───────────────
            VStack(alignment: .leading, spacing: 0) {
                Text("VERIFICATION")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundColor(textTertiary)
                    .tracking(1)
                    .padding(.top, 12)
                    .padding(.bottom, 8)

                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(cv.checks.enumerated()), id: \.offset) { _, check in
                        let barColor: Color =
                            check.status == "success" ? Color(hex: "#22C55E") :
                            check.status == "warning" ? Color(hex: "#F59E0B") :
                            Color(hex: "#EF4444")

                        HStack(alignment: .top, spacing: 10) {
                            Rectangle()
                                .fill(barColor)
                                .frame(width: 3)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(check.label)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(textPrimary)
                                Text(check.detail)
                                    .font(.system(size: 11))
                                    .foregroundColor(textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer()
                        }
                        .padding(.vertical, 6)
                    }
                }
            }
            .padding(.bottom, 12)
            .overlay(Rectangle().frame(height: 0.5).foregroundColor(borderColor), alignment: .bottom)

            // ── Why the AI decided this (expandable) ─────────────────
            if showAIReasoning {
                VStack(alignment: .leading, spacing: 8) {
                    Text("WHY THE AI DECIDED THIS")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundColor(textTertiary)
                        .tracking(1)
                        .padding(.top, 12)

                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(cv.checks.enumerated()), id: \.offset) { _, check in
                            HStack(alignment: .top, spacing: 8) {
                                Rectangle()
                                    .fill(check.status == "success" ? Color(hex: "#22C55E") : Color(hex: "#F59E0B").opacity(0.6))
                                    .frame(width: 3)
                                Text(check.detail)
                                    .font(.system(size: 11))
                                    .foregroundColor(textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                    HStack(spacing: 8) {
                        Image(systemName: "flag")
                            .font(.system(size: 11))
                        Text("If this decision looks wrong, flag it for review — it will be logged for retraining.")
                            .font(.system(size: 11))
                            .foregroundColor(textSecondary)
                    }
                    .padding(10)
                    .background(panelBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                    Button(action: {
                        withAnimation { flagSubmitted = true }
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: flagSubmitted ? "checkmark" : "flag.fill")
                                .font(.system(size: 10))
                            Text(flagSubmitted ? "Flagged for review" : "Flag for review")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundColor(flagSubmitted ? Color(hex: "#22C55E") : textPrimary)
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(flagSubmitted ? Color(hex: "#22C55E").opacity(0.08) : panelBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(borderColor, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .disabled(flagSubmitted)
                }
                .padding(.bottom, 12)
                .overlay(Rectangle().frame(height: 0.5).foregroundColor(borderColor), alignment: .bottom)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            // ── Documents still required ─────────────────────────────
            if !cv.documentsNeeded.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("DOCUMENTS STILL REQUIRED")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundColor(textTertiary)
                        .tracking(1)
                        .padding(.top, 12)
                    ForEach(cv.documentsNeeded, id: \.self) { doc in
                        Text("· \(doc.capitalized)")
                            .font(.system(size: 12))
                            .foregroundColor(textSecondary)
                    }
                }
                .padding(.bottom, 12)
                .overlay(Rectangle().frame(height: 0.5).foregroundColor(borderColor), alignment: .bottom)
            }

            // ── Decision footer ──────────────────────────────────────
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("DECISION")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundColor(textTertiary)
                        .tracking(1)
                    Text(statusLabel)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(statusColor)
                }
                Spacer()
            }
            .padding(.top, 12)
        }
        .padding(20)
        .overlay(
            Rectangle().frame(height: 1).foregroundColor(borderColor),
            alignment: .bottom
        )
    }

    // ── Thread Context Section ───────────────────────────────────────
    func threadContextSection(thread: ThreadInfo) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("CONVERSATION HISTORY")
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundColor(textTertiary)
                    .tracking(3)
                Spacer()
                Text("\(thread.emailCount) previous message\(thread.emailCount == 1 ? "" : "s")")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(Color(hex: "#8B5CF6"))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Color(hex: "#8B5CF6").opacity(0.08))
                    .clipShape(Capsule())
            }

            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 14))
                    .foregroundColor(Color(hex: "#8B5CF6"))
                if let summary = thread.summary {
                    Text(summary)
                        .font(.system(size: 11))
                        .foregroundColor(textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(12)
            .background(Color(hex: "#8B5CF6").opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: "#8B5CF6").opacity(0.12), lineWidth: 1))

            if !thread.receivedDocs.isEmpty || !thread.missingDocs.isEmpty {
                HStack(spacing: 16) {
                    if !thread.receivedDocs.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("RECEIVED").font(.system(size: 8, weight: .semibold)).foregroundColor(Color(hex: "#22C55E")).tracking(1)
                            ForEach(thread.receivedDocs, id: \.self) { doc in
                                Text("✓ \(doc.capitalized)").font(.system(size: 10)).foregroundColor(textSecondary)
                            }
                        }
                    }
                    if !thread.missingDocs.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("STILL NEEDED").font(.system(size: 8, weight: .semibold)).foregroundColor(Color(hex: "#F59E0B")).tracking(1)
                            ForEach(thread.missingDocs, id: \.self) { doc in
                                Text("○ \(doc.capitalized)").font(.system(size: 10)).foregroundColor(textSecondary)
                            }
                        }
                    }
                    Spacer()
                }
            }
        }
        .padding(20)
        .overlay(
            Rectangle().frame(height: 1).foregroundColor(borderColor),
            alignment: .bottom
        )
    }

    // ── Action Section ────────────────────────────────────────────────
    func actionSection(result: PipelineResult) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("ACTION")
                .font(.system(size: 8, weight: .semibold))
                .foregroundColor(textTertiary)
                .tracking(3)

            DraftReplyCard(
                reply:      result.draftReply,
                action:     result.governance.action,
                deptColor:  deptColor,
                isDark:     isDark,
                decisionId: result.governance.winningRule,
                routedTo:   result.governance.routedTo
            )
        }
        .padding(20)
    }

    // ── Liquid Loading ────────────────────────────────────────────────
    var liquidLoadingView: some View {
        VStack(spacing: 20) {
            HStack(spacing: 8) {
                ForEach(0..<5) { i in
                    LiquidDot(delay: Double(i) * 0.15, color: deptColor)
                }
            }
            Text("Agents processing...")
                .font(.system(size: 11))
                .foregroundColor(textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(40)
    }
}

// MARK: - Live Animated Agent Pipeline
struct LiveAgentPipeline: View {
    let result:    PipelineResult
    let deptColor: Color
    let isDark:    Bool

    @State private var activeAgent: Int = -1
    @State private var shownAgents: [Bool] = Array(repeating: false, count: 5)
    @State private var countedValues: [Double] = Array(repeating: 0, count: 5)

    var textTertiary: Color { isDark ? Color.white.opacity(0.25) : Color.black.opacity(0.25) }
    var textSecondary: Color { isDark ? Color.white.opacity(0.5) : Color.black.opacity(0.5) }

    struct AgentInfo {
        let icon:    String
        let name:    String
        let value:   String
        let score:   Double
        let isAlert: Bool
        let color:   Color
        let ms:      Int
    }

    var agents: [AgentInfo] {[
        AgentInfo(
            icon:    "🔍",
            name:    "Context",
            value:   "\(result.context.entityCount) entities",
            score:   result.context.urgencyScore,
            isAlert: result.context.urgencyScore > 0.6,
            color:   Color(hex: "#6366F1"),
            ms:      result.timings?.contextMs ?? 0
        ),
        AgentInfo(
            icon:    "🧠",
            name:    "Classify",
            value:   result.classifier.predictedCategory.uppercased(),
            score:   result.classifier.confidence,
            isAlert: result.classifier.confidence < 0.75,
            color:   deptColor,
            ms:      result.timings?.classifierMs ?? 0
        ),
        AgentInfo(
            icon:    "⚠️",
            name:    "Risk",
            value:   result.risk.riskLabel,
            score:   result.risk.riskScore,
            isAlert: result.risk.riskScore > 0.5,
            color:   result.risk.riskScore > 0.5 ? Color(hex: "#EF4444") : Color(hex: "#22C55E"),
            ms:      result.timings?.riskMs ?? 0
        ),
        AgentInfo(
            icon:    "⚖️",
            name:    "Debate",
            value:   "\(Int(result.debate.disagreementIndex * 100))% conflict",
            score:   result.debate.disagreementIndex,
            isAlert: result.debate.disagreementIndex > 0.4,
            color:   Color(hex: "#8B5CF6"),
            ms:      result.timings?.debateMs ?? 0
        ),
        AgentInfo(
            icon:    "🔒",
            name:    "Govern",
            value:   result.governance.action,
            score:   1.0,
            isAlert: result.governance.action == "HOLD",
            color:   result.governance.action == "HOLD" ? Color(hex: "#EF4444") :
                     result.governance.action == "ESCALATE" ? Color(hex: "#F59E0B") :
                     Color(hex: "#22C55E"),
            ms:      result.timings?.governanceMs ?? 0
        ),
    ]}

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(agents.enumerated()), id: \.offset) { idx, agent in
                VStack(spacing: 6) {
                    // agent node with liquid animation
                    ZStack {
                        // background glow when active
                        if shownAgents[idx] {
                            RoundedRectangle(cornerRadius: 14)
                                .fill(agent.color.opacity(0.15))
                                .frame(width: 52, height: 52)
                                .blur(radius: 8)
                        }

                        RoundedRectangle(cornerRadius: 14)
                            .fill(shownAgents[idx]
                                ? agent.color.opacity(0.1)
                                : Color.white.opacity(0.03))
                            .frame(width: 48, height: 48)
                            .overlay(RoundedRectangle(cornerRadius: 14)
                                .stroke(shownAgents[idx]
                                    ? agent.color.opacity(0.4)
                                    : Color.white.opacity(0.06),
                                    lineWidth: shownAgents[idx] ? 1.5 : 1))

                        Text(agent.icon)
                            .font(.system(size: 20))
                            .scaleEffect(shownAgents[idx] ? 1.0 : 0.7)
                            .opacity(shownAgents[idx] ? 1.0 : 0.3)

                        // alert badge
                        if shownAgents[idx] && agent.isAlert {
                            Circle()
                                .fill(Color(hex: "#EF4444"))
                                .frame(width: 12, height: 12)
                                .overlay(
                                    Text("!")
                                        .font(.system(size: 7, weight: .black))
                                        .foregroundColor(.white)
                                )
                                .offset(x: 18, y: -18)
                        }
                    }
                    .scaleEffect(activeAgent == idx ? 1.08 : 1.0)
                    .animation(.spring(response: 0.3), value: activeAgent)
                    .animation(.spring(response: 0.4, dampingFraction: 0.7), value: shownAgents[idx])

                    // agent name
                    Text(agent.name)
                        .font(.system(size: 8, weight: .medium))
                        .foregroundColor(shownAgents[idx] ? textSecondary : textTertiary)

                    // animated value
                    if shownAgents[idx] {
                        Text(agent.value)
                            .font(.system(size: 8, weight: .semibold, design: .monospaced))
                            .foregroundColor(agent.color)
                            .lineLimit(1)
                            .transition(.opacity.combined(with: .scale))
                    } else {
                        Text("···")
                            .font(.system(size: 8))
                            .foregroundColor(textTertiary)
                    }

                    // timing badge
                    if shownAgents[idx] && agent.ms > 0 {
                        Text("\(agent.ms)ms")
                            .font(.system(size: 7, design: .monospaced))
                            .foregroundColor(agent.color.opacity(0.6))
                            .transition(.opacity)
                    }
                }
                .frame(maxWidth: .infinity)

                // connector line between agents
                if idx < 4 {
                    ZStack {
                        Rectangle()
                            .fill(Color.white.opacity(0.06))
                            .frame(height: 1.5)

                        // animated fill
                        if shownAgents[idx] {
                            Rectangle()
                                .fill(LinearGradient(
                                    colors: [agent.color.opacity(0.6), agents[idx+1].color.opacity(0.3)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ))
                                .frame(height: 1.5)
                                .transition(.move(edge: .leading))
                        }
                    }
                    .frame(maxWidth: 28)
                    .padding(.bottom, 38)
                    .clipped()
                }
            }
        }
        .padding(.horizontal, 16)
        .onAppear {
            // animate agents one by one with timing
            for i in 0..<5 {
                let delay = Double(i) * 0.18
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
                        activeAgent    = i
                        shownAgents[i] = true
                    }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + delay + 0.15) {
                    if i == 4 { activeAgent = -1 }
                }
            }
        }
    }
}

// MARK: - Animated Timing Bar
struct AnimatedTimingBar: View {
    let result:    PipelineResult
    let deptColor: Color
    let isDark:    Bool

    @State private var fillProgress: CGFloat = 0

    var textTertiary: Color { isDark ? Color.white.opacity(0.25) : Color.black.opacity(0.25) }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                HStack(spacing: 5) {
                    Circle()
                        .fill(deptColor)
                        .frame(width: 5, height: 5)
                    Text("PIPELINE TIMING")
                        .font(.system(size: 8)).foregroundColor(textTertiary).tracking(2)
                }
                Spacer()
                Text(result.timings.map { "\($0.totalMs)ms CPU" } ?? "—")
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundColor(deptColor)
            }

            // segmented timing bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.white.opacity(0.04))
                        .frame(height: 8)

                    if let t = result.timings {
                        let total = Double(max(1, t.totalMs))
                        HStack(spacing: 1) {
                            let segs: [(Double, Color, String)] = [
                                (Double(t.contextMs),    Color(hex: "#6366F1"), "CTX"),
                                (Double(t.classifierMs), deptColor,            "CLF"),
                                (Double(t.riskMs),       Color(hex: "#EF4444"),"RSK"),
                                (Double(t.debateMs),     Color(hex: "#8B5CF6"),"DBT"),
                                (Double(t.governanceMs), Color(hex: "#22C55E"),"GOV"),
                            ]
                            ForEach(Array(segs.enumerated()), id: \.offset) { idx, seg in
                                let (ms, color, _) = seg
                                let width = geo.size.width * CGFloat(ms / total) * fillProgress
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(color.opacity(0.8))
                                    .frame(width: max(3, width), height: 8)
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                    }
                }
            }
            .frame(height: 8)
            .onAppear {
                withAnimation(.easeOut(duration: 0.8).delay(0.5)) {
                    fillProgress = 1.0
                }
            }

            // legend
            if let t = result.timings {
                HStack(spacing: 10) {
                    ForEach([
                        ("CTX", t.contextMs,    Color(hex: "#6366F1")),
                        ("CLF", t.classifierMs, deptColor),
                        ("RSK", t.riskMs,       Color(hex: "#EF4444")),
                        ("DBT", t.debateMs,     Color(hex: "#8B5CF6")),
                        ("GOV", t.governanceMs, Color(hex: "#22C55E")),
                    ], id: \.0) { label, ms, color in
                        HStack(spacing: 3) {
                            Circle().fill(color).frame(width: 4, height: 4)
                            Text("\(label):\(ms)ms")
                                .font(.system(size: 7, design: .monospaced))
                                .foregroundColor(textTertiary)
                        }
                    }
                    Spacer()
                }
            }
        }
    }
}


// ── Liquid Loading Dot ────────────────────────────────────────────────
struct LiquidDot: View {
    let delay: Double
    let color: Color
    @State private var scale: CGFloat = 0.6
    @State private var opacity: Double = 0.3

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 8, height: 8)
            .scaleEffect(scale)
            .opacity(opacity)
            .onAppear {
                withAnimation(
                    Animation.easeInOut(duration: 0.6)
                        .repeatForever()
                        .delay(delay)
                ) {
                    scale   = 1.2
                    opacity = 1.0
                }
            }
    }
}



// MARK: - Sender Type Badge
struct SenderTypeBadge: View {
    let type: String
    var color: Color {
        switch type {
        case "INTERNAL": return Color(hex: "#2ECC71")
        case "EXTERNAL": return Color(hex: "#F39C12")
        default:         return Color(hex: "#E74C3C")
        }
    }
    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 5, height: 5)
            Text(type).font(.system(size: 9, weight: .semibold)).foregroundColor(color)
        }
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(color.opacity(0.1)).clipShape(Capsule())
    }
}

// MARK: - Agent Pipeline Loading
struct AgentPipelineLoadingView: View {
    let deptColor: Color
    let isDark:    Bool
    @State private var activeAgent = 0

    let agents = [
        ("text.magnifyingglass",        "Context Agent",     "Extracting signals..."),
        ("brain",                        "Classifier",        "Reading email content..."),
        ("shield.lefthalf.filled",       "Risk Agent",        "Scoring risk factors..."),
        ("arrow.triangle.2.circlepath",  "Debate Controller", "Agents deliberating..."),
        ("checkmark.seal",               "Governance Engine", "Applying policy rules...")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("AGENT PIPELINE — PROCESSING")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(isDark ? .white.opacity(0.4) : Color(hex: "#0A0F1E").opacity(0.5))
                .tracking(3)
            VStack(spacing: 8) {
                ForEach(Array(agents.enumerated()), id: \.offset) { idx, agent in
                    AgentLoadingRow(
                        name: agent.1, icon: agent.0, status: agent.2,
                        state: idx < activeAgent ? .done : idx == activeAgent ? .active : .waiting,
                        color: deptColor, isDark: isDark
                    )
                }
            }
        }
        .padding(20)
        .glassCard(isDark: isDark, cornerRadius: 16)
        .onAppear {
            for i in 0..<agents.count {
                DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.65) {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { activeAgent = i }
                }
            }
        }
    }
}

enum AgentState { case waiting, active, done }

struct AgentLoadingRow: View {
    let name:   String
    let icon:   String
    let status: String
    let state:  AgentState
    let color:  Color
    let isDark: Bool

    var stateColor: Color {
        switch state {
        case .waiting: return isDark ? .white.opacity(0.2) : Color(hex: "#0A0F1E").opacity(0.2)
        case .active:  return color
        case .done:    return Color(hex: "#2ECC71")
        }
    }

    var textColor: Color { isDark ? .white : Color(hex: "#0A0F1E") }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(stateColor.opacity(0.15)).frame(width: 34, height: 34)
                if state == .active { ProgressView().tint(color).scaleEffect(0.7) }
                else { Image(systemName: state == .done ? "checkmark" : icon).font(.system(size: 12, weight: .medium)).foregroundColor(stateColor) }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.system(size: 12, weight: .medium)).foregroundColor(state == .waiting ? textColor.opacity(0.3) : textColor)
                Text(state == .done ? "Complete" : status).font(.system(size: 10)).foregroundColor(stateColor.opacity(0.8))
            }
            Spacer()
            if state == .done {
                Image(systemName: "checkmark.circle.fill").foregroundColor(Color(hex: "#2ECC71")).font(.system(size: 14))
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(state == .active ? color.opacity(0.06) : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(state == .active ? color.opacity(0.2) : Color.clear, lineWidth: 1))
    }
}

// MARK: - Pipeline Result View
struct PipelineResultView: View {
    let result:    PipelineResult
    let deptColor: Color
    let isDark:    Bool
    @State private var activeTab = "decision"

    var decisionId: String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MMdd-HHmm"
        return "DEC-\(fmt.string(from: Date()))"
    }

    var actionColor: Color {
        switch result.governance.action {
        case "AUTO-REPLY": return Color(hex: "#2ECC71")
        case "ESCALATE":   return Color(hex: "#F39C12")
        case "HOLD":       return Color(hex: "#E74C3C")
        default:           return deptColor
        }
    }

    var riskColor: Color {
        switch result.risk.riskLabel {
        case "LOW":    return Color(hex: "#2ECC71")
        case "MEDIUM": return Color(hex: "#F39C12")
        case "HIGH":   return Color(hex: "#E74C3C")
        default:       return Color(hex: "#4A90E2")
        }
    }

    var textPrimary: Color { isDark ? .white : Color(hex: "#0A0F1E") }

    var agentCardsRow: some View {
        let debateValue = result.debate.debateWinner.replacingOccurrences(of: "_agent", with: "").uppercased()
        let debateDetail = "Disagreement " + String(format: "%.2f", result.debate.disagreementIndex)
        let contextDetail = "Urgency " + String(Int(result.context.urgencyScore * 100)) + "%"
        let classifierDetail = String(Int(result.classifier.confidence * 100)) + "% confident"
        let riskDetail = "Score " + String(format: "%.2f", result.risk.riskScore)
        return HStack(spacing: 10) {
            AgentCard(title: "Context",    icon: "text.magnifyingglass",        color: Color(hex: "#4A90E2"), value: "\(result.context.entityCount) entities", detail: contextDetail,    gauge: result.context.urgencyScore,         isDark: isDark)
            AgentCard(title: "Classifier", icon: "brain",                       color: Color(hex: "#9B59B6"), value: result.classifier.predictedCategory.uppercased(), detail: classifierDetail, gauge: result.classifier.confidence,        isDark: isDark)
            AgentCard(title: "Risk Agent", icon: "shield.lefthalf.filled",      color: riskColor,            value: result.risk.riskLabel,                    detail: riskDetail,       gauge: result.risk.riskScore,               isDark: isDark)
            AgentCard(title: "Debate",     icon: "arrow.triangle.2.circlepath", color: Color(hex: "#F39C12"), value: debateValue,                              detail: debateDetail,     gauge: result.debate.disagreementIndex,     isDark: isDark)
        }
    }

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text("AGENT PIPELINE RESULTS")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(textPrimary.opacity(0.4))
                    .tracking(3)
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(decisionId).font(.system(size: 9, weight: .bold, design: .monospaced)).foregroundColor(deptColor.opacity(0.8))
                    Text(result.timestamp.prefix(19)).font(.system(size: 9)).foregroundColor(textPrimary.opacity(0.2))
                }
            }

            // tabs
            HStack(spacing: 0) {
                ForEach([("pipeline","Agent Pipeline","cpu"),("debate","Debate","arrow.triangle.2.circlepath"),("decision","Decision","checkmark.seal"),("reply","Reply","envelope.badge")], id: \.0) { tab in
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { activeTab = tab.0 }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: tab.2).font(.system(size: 10))
                            Text(tab.1).font(.system(size: 11, weight: activeTab == tab.0 ? .semibold : .regular))
                        }
                        .foregroundColor(activeTab == tab.0 ? textPrimary : textPrimary.opacity(0.4))
                        .padding(.horizontal, 12).padding(.vertical, 9)
                        .background(activeTab == tab.0 ? deptColor.opacity(0.15) : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
                Text(result.governance.action)
                    .font(.system(size: 10, weight: .bold)).foregroundColor(actionColor)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(actionColor.opacity(0.15)).clipShape(Capsule())
                    .overlay(Capsule().stroke(actionColor.opacity(0.3), lineWidth: 1))
            }
            .padding(4)
            .background(isDark ? Color.white.opacity(0.03) : Color.black.opacity(0.03))
            .clipShape(RoundedRectangle(cornerRadius: 10))

            switch activeTab {
            case "pipeline":
                VStack(spacing: 12) {
                    if let t = result.timings {
                        AgentTimingStrip(timings: t, deptColor: deptColor, isDark: isDark)
                            .id("timing-\(result.timestamp)")
                    }
                    agentCardsRow
                    ExplanationCard(explanation: result.explanation, deptColor: deptColor, isDark: isDark)
                }
                .transition(.opacity)

            case "debate":
                AgentDebateView(debate: result.debate, deptColor: deptColor, isDark: isDark)
                    .transition(.opacity)

            case "decision":
                VStack(spacing: 12) {
                    GovernanceCard(governance: result.governance, deptColor: deptColor, isDark: isDark, decisionId: decisionId)
                    RiskBreakdownCard(result: result, deptColor: deptColor, isDark: isDark)
                }
                .transition(.opacity)

            default:
                DraftReplyCard(
                    reply:      result.draftReply,
                    action:     result.governance.action,
                    deptColor:  deptColor,
                    isDark:     isDark,
                    decisionId: decisionId,
                    routedTo:   result.governance.routedTo
                )
                .transition(.opacity)
            }
        }
    }
}

// MARK: - Agent Card
struct AgentCard: View {
    let title:  String
    let icon:   String
    let color:  Color
    let value:  String
    let detail: String
    let gauge:  Double
    let isDark: Bool
    var timing: Int? = nil
    @State private var animateGauge  = false
    @State private var displayTiming = 0
    @State private var timerDone     = false

    var textPrimary: Color { isDark ? .white : Color(hex: "#0A0F1E") }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                ZStack {
                    Circle().fill(color.opacity(0.15)).frame(width: 28, height: 28)
                    Image(systemName: icon).font(.system(size: 11, weight: .medium)).foregroundColor(color)
                }
                Text(title).font(.system(size: 10, weight: .semibold)).foregroundColor(textPrimary.opacity(0.5)).tracking(1)
            }
            Text(value).font(.system(size: 14, weight: .semibold)).foregroundColor(textPrimary)
            HStack {
                Text(detail).font(.system(size: 10)).foregroundColor(color.opacity(0.8))
                Spacer()
                if let t = timing {
                    Text(timerDone ? "\(t)ms" : "\(displayTiming)ms")
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundColor(timerDone ? color : color.opacity(0.5))
                        .onAppear { animateTiming(target: t) }
                        .animation(.easeOut(duration: 0.2), value: displayTiming)
                }
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3).fill(Color.white.opacity(0.06)).frame(height: 4)
                    RoundedRectangle(cornerRadius: 3).fill(color)
                        .frame(width: animateGauge ? geo.size.width * min(gauge, 1.0) : 0, height: 4)
                        .animation(.easeOut(duration: 0.8).delay(0.2), value: animateGauge)
                }
            }
            .frame(height: 4)
            .onAppear { animateGauge = true }
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(isDark: isDark, cornerRadius: 14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(color.opacity(0.2), lineWidth: 1))
    }

    private func animateTiming(target: Int) {
        let steps    = 30
        let duration = min(Double(target) / 1000.0 * 0.8, 1.2)
        let interval = duration / Double(steps)
        for i in 0...steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * interval) {
                if i == steps {
                    displayTiming = target
                    timerDone     = true
                } else {
                    let progress  = Double(i) / Double(steps)
                    let eased     = 1 - pow(1 - progress, 3)
                    displayTiming = Int(Double(target) * eased)
                }
            }
        }
    }
}

// MARK: - Agent Timing Strip
struct AgentTimingStrip: View {
    let timings:   AgentTimings
    let deptColor: Color
    let isDark:    Bool

    @State private var animateBar = false

    var textPrimary:  Color { isDark ? .white              : Color(hex: "#0A0F1E") }
    var textTertiary: Color { isDark ? .white.opacity(0.4) : Color(hex: "#0A0F1E").opacity(0.4) }

    let agentData: [(String, Color, KeyPath<AgentTimings, Int>)] = [
        ("Context",    Color(hex: "#4A90E2"), \.contextMs),
        ("Classifier", Color(hex: "#9B59B6"), \.classifierMs),
        ("Risk",       Color(hex: "#E74C3C"), \.riskMs),
        ("Debate",     Color(hex: "#F39C12"), \.debateMs),
        ("Governance", Color(hex: "#2ECC71"), \.governanceMs),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "stopwatch")
                        .font(.system(size: 11))
                        .foregroundColor(deptColor)
                    Text("PIPELINE TIMING")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(textTertiary)
                        .tracking(2)
                }
                Spacer()
                HStack(spacing: 6) {
                    Text("Total:")
                        .font(.system(size: 10))
                        .foregroundColor(textTertiary)
                    Text("\(timings.totalMs)ms")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(deptColor)
                    Text("·")
                        .foregroundColor(textTertiary)
                    Text(timings.mode)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(textTertiary)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(textTertiary.opacity(0.1))
                        .clipShape(Capsule())
                }
            }

            // timing bars
            VStack(spacing: 6) {
                ForEach(Array(agentData.enumerated()), id: \.offset) { idx, agent in
                    let ms = timings[keyPath: agent.2]
                    let fraction = Double(ms) / Double(timings.totalMs)
                    HStack(spacing: 10) {
                        Text(agent.0)
                            .font(.system(size: 10))
                            .foregroundColor(textTertiary)
                            .frame(width: 70, alignment: .leading)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.05))
                                    .frame(height: 6)
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(agent.1)
                                    .frame(width: animateBar ? geo.size.width * fraction : 0, height: 6)
                                    .animation(.easeOut(duration: 0.6).delay(Double(idx) * 0.1), value: animateBar)
                            }
                        }
                        .frame(height: 6)
                        Text("\(ms)ms")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundColor(agent.1)
                            .frame(width: 55, alignment: .trailing)
                    }
                }
            }
        }
        .padding(14)
        .glassCard(isDark: isDark, cornerRadius: 14)
        .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { animateBar = true } }
    }
}

// MARK: - Risk Breakdown
struct RiskBreakdownCard: View {
    let result:    PipelineResult
    let deptColor: Color
    let isDark:    Bool
    @State private var animate = false

    var textPrimary: Color { isDark ? .white : Color(hex: "#0A0F1E") }

    var factors: [(String, Double, Color)] {[
        ("Phishing Score",  result.risk.phishingScore,          Color(hex: "#E74C3C")),
        ("Urgency Level",   result.context.urgencyScore,        Color(hex: "#F39C12")),
        ("Classifier Conf", result.classifier.confidence,       Color(hex: "#9B59B6")),
        ("Disagreement",    result.debate.disagreementIndex,    Color(hex: "#4A90E2"))
    ]}

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "chart.bar.fill").font(.system(size: 12)).foregroundColor(deptColor)
                Text("RISK FACTOR BREAKDOWN").font(.system(size: 10, weight: .semibold)).foregroundColor(textPrimary.opacity(0.4)).tracking(3)
            }
            VStack(spacing: 10) {
                ForEach(Array(factors.enumerated()), id: \.offset) { idx, factor in
                    HStack(spacing: 12) {
                        Text(factor.0).font(.system(size: 11)).foregroundColor(textPrimary.opacity(0.6)).frame(width: 120, alignment: .leading)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 4).fill(isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.05)).frame(height: 8)
                                RoundedRectangle(cornerRadius: 4).fill(factor.2)
                                    .frame(width: animate ? geo.size.width * min(factor.1, 1.0) : 0, height: 8)
                                    .animation(.easeOut(duration: 0.7).delay(Double(idx) * 0.1), value: animate)
                            }
                        }
                        .frame(height: 8)
                        Text("\(Int(factor.1 * 100))%").font(.system(size: 10, weight: .semibold)).foregroundColor(factor.2).frame(width: 35, alignment: .trailing)
                    }
                }
            }
        }
        .padding(18)
        .glassCard(isDark: isDark, cornerRadius: 16)
        .onAppear { animate = true }
    }
}

// MARK: - Governance Card
struct GovernanceCard: View {
    let governance: GovernanceOutput
    let deptColor:  Color
    let isDark:     Bool
    let decisionId: String

    var actionColor: Color {
        switch governance.action {
        case "AUTO-REPLY": return Color(hex: "#2ECC71")
        case "ESCALATE":   return Color(hex: "#F39C12")
        case "HOLD":       return Color(hex: "#E74C3C")
        default:           return deptColor
        }
    }

    var actionIcon: String {
        switch governance.action {
        case "AUTO-REPLY": return "checkmark.circle.fill"
        case "ESCALATE":   return "person.badge.clock.fill"
        case "HOLD":       return "exclamationmark.shield.fill"
        default:           return "questionmark.circle"
        }
    }

    var textPrimary: Color { isDark ? .white : Color(hex: "#0A0F1E") }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 16) {
                ZStack {
                    Circle().fill(actionColor.opacity(0.15)).frame(width: 56, height: 56)
                        .overlay(Circle().stroke(actionColor.opacity(0.35), lineWidth: 1.5))
                    Image(systemName: actionIcon).font(.system(size: 24)).foregroundColor(actionColor)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("GOVERNANCE DECISION").font(.system(size: 9, weight: .semibold)).foregroundColor(textPrimary.opacity(0.35)).tracking(3)
                    Text(governance.action).font(.system(size: 28, weight: .light)).foregroundColor(actionColor)
                    Text(governance.ruleName).font(.system(size: 11)).foregroundColor(textPrimary.opacity(0.5))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 8) {
                    VStack(alignment: .trailing, spacing: 3) {
                        Text("DECISION ID").font(.system(size: 8, weight: .semibold)).foregroundColor(textPrimary.opacity(0.3)).tracking(2)
                        Text(decisionId).font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundColor(actionColor)
                    }
                    HStack(spacing: 6) {
                        Text("Rule").font(.system(size: 10)).foregroundColor(textPrimary.opacity(0.4))
                        Text(governance.winningRule).font(.system(size: 10, weight: .bold)).foregroundColor(actionColor)
                            .padding(.horizontal, 8).padding(.vertical, 3).background(actionColor.opacity(0.1)).clipShape(Capsule())
                    }
                    HStack(spacing: 6) {
                        Text("SLA").font(.system(size: 10)).foregroundColor(textPrimary.opacity(0.4))
                        Text(governance.slaHours == 0 ? "Instant" : "\(governance.slaHours)h").font(.system(size: 10, weight: .semibold)).foregroundColor(textPrimary.opacity(0.7))
                    }
                }
            }

            if governance.action == "ESCALATE" {
                HStack(spacing: 10) {
                    Image(systemName: "clock.badge.exclamationmark").foregroundColor(Color(hex: "#F39C12")).font(.system(size: 13))
                    Text("Human review required within \(governance.slaHours) hours").font(.system(size: 11)).foregroundColor(textPrimary.opacity(0.5))
                    Spacer()
                }
                .padding(12)
                .background(Color(hex: "#F39C12").opacity(0.05))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: "#F39C12").opacity(0.15), lineWidth: 1))
            }

            Divider().background(isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.08))
            Text(governance.reason).font(.system(size: 12)).foregroundColor(textPrimary.opacity(0.6)).fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                Text("RULES FIRED").font(.system(size: 9, weight: .semibold)).foregroundColor(textPrimary.opacity(0.3)).tracking(2)
                ForEach(governance.firedRules, id: \.self) { rule in
                    Text(rule).font(.system(size: 9, weight: .bold))
                        .foregroundColor(rule == governance.winningRule ? actionColor : textPrimary.opacity(0.4))
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(rule == governance.winningRule ? actionColor.opacity(0.12) : Color.white.opacity(0.04))
                        .clipShape(Capsule())
                }
            }
        }
        .padding(20)
        .background(actionColor.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(actionColor.opacity(0.2), lineWidth: 1))
        .shadow(color: actionColor.opacity(0.08), radius: 20, x: 0, y: 8)
    }
}

// MARK: - Explanation Card
struct ExplanationCard: View {
    let explanation: ExplanationOutput
    let deptColor:   Color
    let isDark:      Bool

    var textPrimary: Color { isDark ? .white : Color(hex: "#0A0F1E") }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "text.bubble").font(.system(size: 12)).foregroundColor(deptColor)
                Text("EXPLAINABILITY").font(.system(size: 10, weight: .semibold)).foregroundColor(textPrimary.opacity(0.4)).tracking(3)
            }
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Plain English", systemImage: "doc.text").font(.system(size: 10, weight: .semibold)).foregroundColor(textPrimary.opacity(0.4))
                    Text(explanation.plain).font(.system(size: 12)).foregroundColor(textPrimary.opacity(0.7)).fixedSize(horizontal: false, vertical: true)
                }
                Divider().background(isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.08))
                VStack(alignment: .leading, spacing: 6) {
                    Label("Counterfactual", systemImage: "arrow.triangle.branch").font(.system(size: 10, weight: .semibold)).foregroundColor(textPrimary.opacity(0.4))
                    Text(explanation.counterfactual)
                        .font(.system(size: 12)).foregroundColor(textPrimary.opacity(0.7)).fixedSize(horizontal: false, vertical: true)
                        .padding(12)
                        .background(deptColor.opacity(0.06))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(deptColor.opacity(0.15), lineWidth: 1))
                }
            }
        }
        .padding(20)
        .glassCard(isDark: isDark, cornerRadius: 16)
    }
}

// MARK: - Draft Reply Card
struct DraftReplyCard: View {
    let reply:      String
    let action:     String
    let deptColor:  Color
    let isDark:     Bool
    let decisionId: String
    let routedTo:   String

    @State private var approved     = false
    @State private var rejected     = false
    @State private var isEditing    = false
    @State private var editedReply  = ""
    @State private var sentTime     = ""
    @State private var selectedDept: String = ""

    var borderColor: Color { isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.08) }

    var textPrimary:   Color { isDark ? .white              : Color(hex: "#0A0F1E") }
    var textSecondary: Color { isDark ? .white.opacity(0.6) : Color(hex: "#0A0F1E").opacity(0.6) }
    var textTertiary:  Color { isDark ? .white.opacity(0.4) : Color(hex: "#0A0F1E").opacity(0.4) }
    var governanceFooter: String { "Reviewed by Arbiter AI Governance — \(decisionId)" }

    func currentTime() -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm"
        return fmt.string(from: Date())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            switch action {
            case "AUTO-REPLY": autoReplyView
            case "ESCALATE":   escalateView
            default:           holdView
            }
        }
        .padding(20)
        .glassCard(isDark: isDark, cornerRadius: 16)
        .onAppear {
            selectedDept = routedTo
        }
    }

    var autoReplyView: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(Color(hex: "#2ECC71").opacity(0.15)).frame(width: 44, height: 44)
                        .overlay(Circle().stroke(Color(hex: "#2ECC71").opacity(0.3), lineWidth: 1))
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 18)).foregroundColor(Color(hex: "#2ECC71"))
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("AUTO-REPLIED BY AI")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(Color(hex: "#2ECC71")).tracking(2)
                    Text("Sent instantly — no human action required")
                        .font(.system(size: 11)).foregroundColor(textTertiary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(currentTime())
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Color(hex: "#2ECC71"))
                    Text("< 2 seconds").font(.system(size: 9)).foregroundColor(textTertiary)
                }
            }
            .padding(14)
            .background(Color(hex: "#2ECC71").opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#2ECC71").opacity(0.15), lineWidth: 1))

            Text("REPLY SENT")
                .font(.system(size: 9, weight: .semibold)).foregroundColor(textTertiary).tracking(2)

            Text(reply)
                .font(.system(size: 12, design: .monospaced)).foregroundColor(textPrimary.opacity(0.55))
                .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                .background(isDark ? Color.white.opacity(0.02) : Color.black.opacity(0.02))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: "#2ECC71").opacity(0.08), lineWidth: 1))

            HStack(spacing: 6) {
                Image(systemName: "shield.lefthalf.filled")
                    .font(.system(size: 10)).foregroundColor(Color(hex: "#2ECC71").opacity(0.4))
                Text(governanceFooter).font(.system(size: 10)).foregroundColor(textTertiary)
            }
        }
    }

    var escalateView: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(Color(hex: "#F39C12").opacity(0.15)).frame(width: 44, height: 44)
                        .overlay(Circle().stroke(Color(hex: "#F39C12").opacity(0.3), lineWidth: 1))
                    Image(systemName: "person.badge.clock.fill")
                        .font(.system(size: 18)).foregroundColor(Color(hex: "#F39C12"))
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("AI DRAFTED — AWAITING YOUR APPROVAL")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(Color(hex: "#F39C12")).tracking(1)
                    Text("Routed to \(routedTo) for review")
                        .font(.system(size: 11)).foregroundColor(textTertiary)
                }
            }
            .padding(14)
            .background(Color(hex: "#F39C12").opacity(0.05))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#F39C12").opacity(0.15), lineWidth: 1))

            if approved {
                HStack(spacing: 10) {
                    ZStack {
                        Circle().fill(Color(hex: "#2ECC71").opacity(0.15)).frame(width: 36, height: 36)
                        Image(systemName: "checkmark.shield.fill").font(.system(size: 16)).foregroundColor(Color(hex: "#2ECC71"))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Reply sent successfully")
                            .font(.system(size: 13, weight: .semibold)).foregroundColor(Color(hex: "#2ECC71"))
                        Text("Approved · \(sentTime) · \(governanceFooter)")
                            .font(.system(size: 10)).foregroundColor(Color(hex: "#2ECC71").opacity(0.7)).lineLimit(2)
                    }
                }
                .padding(14)
                .background(Color(hex: "#2ECC71").opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#2ECC71").opacity(0.2), lineWidth: 1))
                .transition(.scale.combined(with: .opacity))

            } else if rejected {
                HStack(spacing: 10) {
                    ZStack {
                        Circle().fill(Color(hex: "#E74C3C").opacity(0.15)).frame(width: 36, height: 36)
                        Image(systemName: "xmark.shield.fill").font(.system(size: 16)).foregroundColor(Color(hex: "#E74C3C"))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Reply rejected")
                            .font(.system(size: 13, weight: .semibold)).foregroundColor(Color(hex: "#E74C3C"))
                        Text("Escalated to \(routedTo) for manual response")
                            .font(.system(size: 10)).foregroundColor(Color(hex: "#E74C3C").opacity(0.7))
                    }
                }
                .padding(14)
                .background(Color(hex: "#E74C3C").opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#E74C3C").opacity(0.2), lineWidth: 1))
                .transition(.scale.combined(with: .opacity))

            } else if isEditing {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("EDITING REPLY")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(deptColor.opacity(0.8)).tracking(2)
                        Spacer()
                        Button { withAnimation { isEditing = false } } label: {
                            Text("Cancel").font(.system(size: 11)).foregroundColor(textTertiary)
                        }.buttonStyle(.plain)
                    }
                    TextEditor(text: $editedReply)
                        .font(.system(size: 12, design: .monospaced)).foregroundColor(textPrimary)
                        .scrollContentBackground(.hidden).frame(minHeight: 120).padding(12)
                        .background(deptColor.opacity(0.04)).clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(deptColor.opacity(0.2), lineWidth: 1))
                    Button {
                        withAnimation(.spring()) {
                            isEditing = false
                            approved  = true
                            sentTime  = currentTime()
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "paperplane.fill").font(.system(size: 11))
                            Text("Send Modified Reply").font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundColor(.white).padding(.horizontal, 16).padding(.vertical, 10)
                        .background(deptColor.opacity(0.85)).clipShape(RoundedRectangle(cornerRadius: 8))
                        .shadow(color: deptColor.opacity(0.3), radius: 8, x: 0, y: 4)
                    }
                    .buttonStyle(.plain)
                }

            } else {
                Text(reply)
                    .font(.system(size: 12, design: .monospaced)).foregroundColor(textPrimary.opacity(0.75))
                    .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(hex: "#F39C12").opacity(0.03))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: "#F39C12").opacity(0.12), lineWidth: 1))

                HStack(spacing: 6) {
                    Image(systemName: "shield.lefthalf.filled")
                        .font(.system(size: 10)).foregroundColor(deptColor.opacity(0.4))
                    Text(governanceFooter).font(.system(size: 10)).foregroundColor(textTertiary).lineLimit(1)
                }

                // department re-routing picker
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("ROUTE TO DEPARTMENT")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(textTertiary).tracking(2)
                        Spacer()
                        if selectedDept != routedTo {
                            Text("↑ Re-routed from \(routedTo)")
                                .font(.system(size: 9))
                                .foregroundColor(Color(hex: "#F39C12"))
                        }
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach([
                                ("💰", "Finance Team"),
                                ("👥", "HR Business Partner"),
                                ("⚖️", "Legal and Compliance"),
                                ("💻", "IT Service Desk"),
                                ("🔒", "Security Team"),
                                ("🏢", "Executive Team"),
                            ], id: \.1) { icon, dept in
                                Button {
                                    withAnimation(.spring()) { selectedDept = dept }
                                } label: {
                                    HStack(spacing: 4) {
                                        Text(icon).font(.system(size: 11))
                                        Text(dept.components(separatedBy: " ").first ?? dept)
                                            .font(.system(size: 10, weight: .semibold))
                                    }
                                    .foregroundColor(selectedDept == dept ? .white : textSecondary)
                                    .padding(.horizontal, 10).padding(.vertical, 6)
                                    .background(selectedDept == dept
                                        ? Color(hex: "#F39C12").opacity(0.85)
                                        : (isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.04)))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                    .overlay(RoundedRectangle(cornerRadius: 8)
                                        .stroke(selectedDept == dept
                                            ? Color(hex: "#F39C12").opacity(0.4)
                                            : borderColor, lineWidth: 1))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if selectedDept != routedTo {
                        HStack(spacing: 5) {
                            Image(systemName: "arrow.triangle.turn.up.right.circle.fill")
                                .foregroundColor(Color(hex: "#F39C12"))
                                .font(.system(size: 11))
                            Text("Will be forwarded to \(selectedDept)")
                                .font(.system(size: 11))
                                .foregroundColor(Color(hex: "#F39C12").opacity(0.8))
                        }
                        .padding(8)
                        .background(Color(hex: "#F39C12").opacity(0.06))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8)
                            .stroke(Color(hex: "#F39C12").opacity(0.15), lineWidth: 1))
                    }
                }

                HStack(spacing: 8) {
                    Button {
                        withAnimation(.spring()) { approved = true; sentTime = currentTime() }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "checkmark").font(.system(size: 11))
                            Text("Approve & Send to \(selectedDept.components(separatedBy: " ").first ?? selectedDept)")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundColor(.white).padding(.horizontal, 14).padding(.vertical, 9)
                        .background(Color(hex: "#2ECC71").opacity(0.85)).clipShape(RoundedRectangle(cornerRadius: 8))
                        .shadow(color: Color(hex: "#2ECC71").opacity(0.3), radius: 6, x: 0, y: 3)
                    }
                    .buttonStyle(.plain)

                    Button {
                        editedReply = reply
                        withAnimation(.spring()) { isEditing = true }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "pencil").font(.system(size: 11))
                            Text("Edit").font(.system(size: 12, weight: .medium))
                        }
                        .foregroundColor(textSecondary).padding(.horizontal, 14).padding(.vertical, 9)
                        .background(isDark ? Color.white.opacity(0.07) : Color.black.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(isDark ? Color.white.opacity(0.1) : Color.black.opacity(0.08), lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    Button {
                        withAnimation(.spring()) { rejected = true }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "xmark").font(.system(size: 11))
                            Text("Reject").font(.system(size: 12, weight: .medium))
                        }
                        .foregroundColor(Color(hex: "#E74C3C").opacity(0.8)).padding(.horizontal, 14).padding(.vertical, 9)
                        .background(Color(hex: "#E74C3C").opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(hex: "#E74C3C").opacity(0.15), lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    Spacer()
                    Text("Requires human approval").font(.system(size: 10)).foregroundColor(textTertiary)
                }
            }
        }
    }

    var holdView: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(Color(hex: "#E74C3C").opacity(0.15)).frame(width: 48, height: 48)
                        .overlay(Circle().stroke(Color(hex: "#E74C3C").opacity(0.4), lineWidth: 1.5))
                    Image(systemName: "exclamationmark.shield.fill")
                        .font(.system(size: 22)).foregroundColor(Color(hex: "#E74C3C"))
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("EMAIL QUARANTINED")
                        .font(.system(size: 12, weight: .bold)).foregroundColor(Color(hex: "#E74C3C")).tracking(1)
                    Text("High-risk content detected — no reply sent")
                        .font(.system(size: 11)).foregroundColor(textTertiary)
                    Text("Routed to Security Team for investigation")
                        .font(.system(size: 11)).foregroundColor(textTertiary)
                }
            }
            .padding(16)
            .background(Color(hex: "#E74C3C").opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(hex: "#E74C3C").opacity(0.2), lineWidth: 1))

            VStack(alignment: .leading, spacing: 8) {
                Text("WHY QUARANTINED")
                    .font(.system(size: 9, weight: .semibold)).foregroundColor(textTertiary).tracking(2)
                QuarantineReason(icon: "globe", text: "Sender domain flagged as suspicious", isDark: isDark)
                QuarantineReason(icon: "exclamationmark.triangle", text: "Phishing score exceeds 0.70 threshold", isDark: isDark)
                QuarantineReason(icon: "lock.shield", text: "All agents raised simultaneous concern", isDark: isDark)
            }

            HStack(spacing: 10) {
                Button { } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.forward.circle.fill").font(.system(size: 12))
                        Text("Forward to Security Team").font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundColor(.white).padding(.horizontal, 16).padding(.vertical, 10)
                    .background(Color(hex: "#E74C3C").opacity(0.8)).clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)

                Button { } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "trash").font(.system(size: 12))
                        Text("Delete").font(.system(size: 12, weight: .medium))
                    }
                    .foregroundColor(textSecondary).padding(.horizontal, 14).padding(.vertical, 10)
                    .background(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.04))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.08), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 6) {
                Image(systemName: "shield.lefthalf.filled").font(.system(size: 10)).foregroundColor(Color(hex: "#E74C3C").opacity(0.4))
                Text(governanceFooter).font(.system(size: 10)).foregroundColor(textTertiary)
            }
        }
    }
}

struct QuarantineReason: View {
    let icon:   String
    let text:   String
    let isDark: Bool
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon).font(.system(size: 11))
                .foregroundColor(Color(hex: "#E74C3C").opacity(0.7)).frame(width: 16)
            Text(text).font(.system(size: 11))
                .foregroundColor(isDark ? .white.opacity(0.6) : Color(hex: "#0A0F1E").opacity(0.6))
        }
    }
}


// MARK: - Agent Debate View
struct AgentDebateView: View {
    let debate:    DebateOutput
    let deptColor: Color
    let isDark:    Bool
    @State private var visibleRounds: Int  = 0
    @State private var showSummary:   Bool = false
    @State private var animateWinner: Bool = false

    var winnerColor: Color {
        switch debate.debateWinner {
        case "risk_agent":           return Color(hex: "#E74C3C")
        case "classification_agent": return Color(hex: "#9B59B6")
        default:                     return Color(hex: "#F39C12")
        }
    }

    var winnerLabel: String {
        switch debate.debateWinner {
        case "risk_agent":           return "Risk Agent"
        case "classification_agent": return "Classifier"
        default:                     return "Governance Engine"
        }
    }

    var winnerIcon: String {
        switch debate.debateWinner {
        case "risk_agent":           return "shield.lefthalf.filled"
        case "classification_agent": return "brain"
        default:                     return "checkmark.seal"
        }
    }

    var disagreementColor: Color {
        switch debate.disagreementLevel {
        case "HIGH":   return Color(hex: "#E74C3C")
        case "MEDIUM": return Color(hex: "#F39C12")
        default:       return Color(hex: "#2ECC71")
        }
    }

    var textPrimary: Color { isDark ? .white : Color(hex: "#0A0F1E") }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(Color(hex: "#F39C12").opacity(0.15)).frame(width: 32, height: 32)
                    Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 13, weight: .medium)).foregroundColor(Color(hex: "#F39C12"))
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("AGENT DEBATE").font(.system(size: 10, weight: .semibold)).foregroundColor(textPrimary.opacity(0.4)).tracking(3)
                    Text("\(debate.roundsCount) round\(debate.roundsCount > 1 ? "s" : "") · Disagreement \(String(format: "%.2f", debate.disagreementIndex))")
                        .font(.system(size: 11)).foregroundColor(textPrimary.opacity(0.5))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text(debate.disagreementLevel).font(.system(size: 9, weight: .bold)).foregroundColor(disagreementColor)
                        .padding(.horizontal, 8).padding(.vertical, 3).background(disagreementColor.opacity(0.15)).clipShape(Capsule())
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 3).fill(Color.white.opacity(0.08)).frame(height: 6)
                            RoundedRectangle(cornerRadius: 3).fill(disagreementColor).frame(width: geo.size.width * debate.disagreementIndex, height: 6)
                        }
                    }
                    .frame(width: 80, height: 6)
                }
            }

            HStack(spacing: 0) {
                HStack(spacing: 6) {
                    ZStack {
                        Circle().fill(Color(hex: "#9B59B6").opacity(0.15)).frame(width: 24, height: 24)
                        Image(systemName: "brain").font(.system(size: 10)).foregroundColor(Color(hex: "#9B59B6"))
                    }
                    Text("Classifier Agent").font(.system(size: 11, weight: .semibold)).foregroundColor(Color(hex: "#9B59B6"))
                }
                Spacer()
                HStack(spacing: 6) {
                    Text("Risk Agent").font(.system(size: 11, weight: .semibold)).foregroundColor(Color(hex: "#E74C3C"))
                    ZStack {
                        Circle().fill(Color(hex: "#E74C3C").opacity(0.15)).frame(width: 24, height: 24)
                        Image(systemName: "shield.lefthalf.filled").font(.system(size: 10)).foregroundColor(Color(hex: "#E74C3C"))
                    }
                }
            }
            .padding(.horizontal, 4)

            VStack(spacing: 12) {
                ForEach(Array(debate.rounds.enumerated()), id: \.offset) { idx, round in
                    if idx < visibleRounds {
                        DebateRoundView(round: round, index: idx, isDark: isDark)
                            .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity))
                    }
                }
            }

            if showSummary {
                VStack(spacing: 12) {
                    Divider().background(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.08))
                    HStack(spacing: 14) {
                        ZStack {
                            Circle().fill(winnerColor.opacity(0.2)).frame(width: 44, height: 44)
                                .overlay(Circle().stroke(winnerColor.opacity(0.4), lineWidth: 1.5))
                                .scaleEffect(animateWinner ? 1.08 : 1.0)
                                .animation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true), value: animateWinner)
                            Image(systemName: winnerIcon).font(.system(size: 18)).foregroundColor(winnerColor)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Text("WINNER").font(.system(size: 9, weight: .semibold)).foregroundColor(textPrimary.opacity(0.35)).tracking(2)
                                Image(systemName: "trophy.fill").font(.system(size: 9)).foregroundColor(Color(hex: "#F39C12"))
                            }
                            Text(winnerLabel).font(.system(size: 18, weight: .semibold)).foregroundColor(winnerColor)
                            Text(debate.debateSummary).font(.system(size: 11)).foregroundColor(textPrimary.opacity(0.55)).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                    }
                    .padding(16)
                    .background(winnerColor.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(winnerColor.opacity(0.2), lineWidth: 1))
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .padding(20)
        .glassCard(isDark: isDark, cornerRadius: 16)
        .onAppear {
            for i in 0..<debate.rounds.count {
                DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.8) {
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { visibleRounds = i + 1 }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(debate.rounds.count) * 0.8 + 0.4) {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) { showSummary = true; animateWinner = true }
            }
        }
    }
}

struct DebateRoundView: View {
    let round:  DebateRound
    let index:  Int
    let isDark: Bool

    var classifierColor: Color {
        switch round.classifierStance {
        case "defending": return Color(hex: "#F39C12")
        default:          return Color(hex: "#9B59B6")
        }
    }

    var riskStanceColor: Color {
        switch round.riskStance {
        case "agree":      return Color(hex: "#2ECC71")
        case "escalating": return Color(hex: "#E74C3C")
        default:           return Color(hex: "#E74C3C")
        }
    }

    var textPrimary: Color { isDark ? .white : Color(hex: "#0A0F1E") }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Rectangle().fill(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.06)).frame(height: 1)
                Text("Round \(round.round)").font(.system(size: 9, weight: .semibold)).foregroundColor(textPrimary.opacity(0.3)).tracking(2).padding(.horizontal, 8)
                Rectangle().fill(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.06)).frame(height: 1)
            }
            .padding(.bottom, 10)

            VStack(spacing: 8) {
                HStack(alignment: .top, spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8).fill(classifierColor.opacity(0.12))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(classifierColor.opacity(0.3), lineWidth: 1))
                        Image(systemName: "brain").font(.system(size: 11)).foregroundColor(classifierColor)
                    }
                    .frame(width: 32, height: 32)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(round.classifierStance.uppercased()).font(.system(size: 8, weight: .bold)).foregroundColor(classifierColor.opacity(0.8)).tracking(1)
                        Text(round.classifierClaim).font(.system(size: 12)).foregroundColor(textPrimary.opacity(0.8)).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(10)
                    .background(classifierColor.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(classifierColor.opacity(0.15), lineWidth: 1))
                    Spacer()
                }

                HStack { Spacer(); Text("⚡").font(.system(size: 14)); Spacer() }

                HStack(alignment: .top, spacing: 10) {
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(round.riskStance.uppercased()).font(.system(size: 8, weight: .bold)).foregroundColor(riskStanceColor.opacity(0.8)).tracking(1)
                        Text(round.riskClaim).font(.system(size: 12)).foregroundColor(textPrimary.opacity(0.8)).multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(10)
                    .background(riskStanceColor.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(riskStanceColor.opacity(0.15), lineWidth: 1))

                    ZStack {
                        RoundedRectangle(cornerRadius: 8).fill(riskStanceColor.opacity(0.12))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(riskStanceColor.opacity(0.3), lineWidth: 1))
                        Image(systemName: round.riskStance == "agree" ? "checkmark.circle" : "exclamationmark.triangle")
                            .font(.system(size: 11)).foregroundColor(riskStanceColor)
                    }
                    .frame(width: 32, height: 32)
                }

                HStack {
                    Spacer()
                    Text(round.outcomeLabel).font(.system(size: 9, weight: .semibold)).foregroundColor(round.outcomeColor)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(round.outcomeColor.opacity(0.1)).clipShape(Capsule())
                        .overlay(Capsule().stroke(round.outcomeColor.opacity(0.25), lineWidth: 1))
                    Spacer()
                }
            }
        }
    }
}



// MARK: - Email Thread View
struct EmailThreadView: View {
    let emails:    [EmailItem]
    @Binding var selectedEmail: EmailItem?
    let deptColor: Color
    let isDark:    Bool
    let onSelect:  (EmailItem) -> Void

    @State private var isExpanded = false

    var textPrimary:   Color { isDark ? .white              : Color(hex: "#0A0F1E") }
    var textSecondary: Color { isDark ? .white.opacity(0.6) : Color(hex: "#0A0F1E").opacity(0.6) }
    var textTertiary:  Color { isDark ? .white.opacity(0.35): Color(hex: "#0A0F1E").opacity(0.35) }

    // highest risk in thread
    var threadRisk: String {
        if emails.contains(where: { $0.action == "HOLD" })     { return "HOLD" }
        if emails.contains(where: { $0.action == "ESCALATE" }) { return "ESCALATE" }
        return "AUTO-REPLY"
    }

    var threadColor: Color {
        switch threadRisk {
        case "HOLD":       return Color(hex: "#E74C3C")
        case "ESCALATE":   return Color(hex: "#F39C12")
        default:           return Color(hex: "#2ECC71")
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // thread header
            Button {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 12) {
                    // threat indicator
                    RoundedRectangle(cornerRadius: 2)
                        .fill(threadColor)
                        .frame(width: 3, height: 44)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundColor(textTertiary)

                            Text(emails.first?.subject ?? "Thread")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(textPrimary)
                                .lineLimit(1)

                            Spacer()

                            Text("\(emails.count) emails")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundColor(textTertiary)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(textTertiary.opacity(0.1))
                                .clipShape(Capsule())
                        }

                        // mini timeline
                        HStack(spacing: 4) {
                            ForEach(emails) { email in
                                HStack(spacing: 3) {
                                    Circle()
                                        .fill(email.actionColor)
                                        .frame(width: 6, height: 6)
                                    if email.id != emails.last?.id {
                                        Rectangle()
                                            .fill(textTertiary.opacity(0.3))
                                            .frame(width: 12, height: 1)
                                    }
                                }
                            }
                            Spacer()

                            if threadRisk == "HOLD" {
                                HStack(spacing: 4) {
                                    Image(systemName: "exclamationmark.shield.fill")
                                        .font(.system(size: 9))
                                        .foregroundColor(Color(hex: "#E74C3C"))
                                    Text("Threat detected")
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundColor(Color(hex: "#E74C3C"))
                                }
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Color(hex: "#E74C3C").opacity(0.1))
                                .clipShape(Capsule())
                            }
                        }
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
                .background(isExpanded ? deptColor.opacity(0.06) : Color.clear)
            }
            .buttonStyle(.plain)

            // expanded emails
            if isExpanded {
                VStack(spacing: 0) {
                    ForEach(Array(emails.enumerated()), id: \.offset) { idx, email in
                        HStack(spacing: 0) {
                            // thread line
                            VStack(spacing: 0) {
                                Rectangle()
                                    .fill(textTertiary.opacity(0.2))
                                    .frame(width: 1)
                            }
                            .padding(.leading, 19)
                            .frame(width: 20)

                            // dot
                            Circle()
                                .fill(email.actionColor)
                                .frame(width: 8, height: 8)
                                .padding(.trailing, 8)

                            // email row
                            Button {
                                onSelect(email)
                            } label: {
                                HStack(spacing: 8) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack {
                                            Text(email.senderName)
                                                .font(.system(size: 11, weight: .medium))
                                                .foregroundColor(textPrimary)
                                                .lineLimit(1)
                                            Spacer()
                                            Text(email.timestamp)
                                                .font(.system(size: 9))
                                                .foregroundColor(textTertiary)
                                        }
                                        HStack(spacing: 4) {
                                            Text(email.action)
                                                .font(.system(size: 8, weight: .semibold))
                                                .foregroundColor(email.actionColor)
                                                .padding(.horizontal, 5).padding(.vertical, 2)
                                                .background(email.actionColor.opacity(0.12))
                                                .clipShape(Capsule())
                                            Text(email.riskLabel)
                                                .font(.system(size: 8, weight: .semibold))
                                                .foregroundColor(email.riskColor)
                                                .padding(.horizontal, 5).padding(.vertical, 2)
                                                .background(email.riskColor.opacity(0.12))
                                                .clipShape(Capsule())
                                        }
                                    }
                                }
                                .padding(.vertical, 10)
                                .padding(.trailing, 16)
                            }
                            .buttonStyle(.plain)
                            .background(selectedEmail?.id == email.id ? deptColor.opacity(0.08) : Color.clear)
                        }

                        if idx < emails.count - 1 {
                            Divider()
                                .background(textTertiary.opacity(0.1))
                                .padding(.leading, 40)
                        }
                    }
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            Divider()
                .background(isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.05))
        }
    }
}

// MARK: - Empty State
struct EmptyStateView: View {
    let deptColor: Color
    let isDark:    Bool
    var textPrimary: Color { isDark ? .white : Color(hex: "#0A0F1E") }
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "tray").font(.system(size: 40, weight: .ultraLight)).foregroundColor(textPrimary.opacity(0.15))
            Text("Select an email to analyse").font(.system(size: 14, weight: .light)).foregroundColor(textPrimary.opacity(0.2))
            Text("Agents will process it in real time").font(.system(size: 11)).foregroundColor(textPrimary.opacity(0.12))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Audit View
struct AuditView: View {
    let auditLog:  [AuditEntry]
    let deptColor: Color
    let isDark:    Bool
    @State private var riskFilter    = "ALL"
    @State private var searchText    = ""
    @State private var selectedEntry: AuditEntry? = nil
    @State private var showAuditDetail = false

    let filters = ["ALL", "HIGH", "MEDIUM", "LOW"]

    var filteredLog: [AuditEntry] {
        auditLog.filter { entry in
            let matchesRisk   = riskFilter == "ALL" || entry.riskLabel == riskFilter
            let matchesSearch = searchText.isEmpty || entry.emailId.localizedCaseInsensitiveContains(searchText) || entry.senderEmail.localizedCaseInsensitiveContains(searchText)
            return matchesRisk && matchesSearch
        }
    }

    var textPrimary: Color { isDark ? .white : Color(hex: "#0A0F1E") }

    func filterColor(_ f: String) -> Color {
        switch f {
        case "HIGH":   return Color(hex: "#E74C3C")
        case "MEDIUM": return Color(hex: "#F39C12")
        case "LOW":    return Color(hex: "#2ECC71")
        default:       return deptColor
        }
    }

    func isEven(_ n: Int) -> Bool { n % 2 == 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Audit Trail").font(.system(size: 18, weight: .light)).foregroundColor(textPrimary)
                    Text("All AI decisions with full reasoning chain").font(.system(size: 11)).foregroundColor(textPrimary.opacity(0.3))
                }
                Spacer()
                Text("\(filteredLog.count) of \(auditLog.count) entries").font(.system(size: 11)).foregroundColor(textPrimary.opacity(0.3))
            }
            .padding(.horizontal, 24).padding(.vertical, 20)

            HStack(spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").font(.system(size: 12)).foregroundColor(textPrimary.opacity(0.3))
                    TextField("Search by ID or sender...", text: $searchText)
                        .textFieldStyle(.plain).font(.system(size: 12)).foregroundColor(textPrimary)
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(isDark ? Color.white.opacity(0.04) : Color.black.opacity(0.04))
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.08), lineWidth: 1))
                .frame(maxWidth: 260)

                HStack(spacing: 6) {
                    ForEach(filters, id: \.self) { filter in
                        FilterButton(filter: filter, isSelected: riskFilter == filter, color: filterColor(filter), isDark: isDark) {
                            withAnimation(.easeInOut(duration: 0.2)) { riskFilter = filter }
                        }
                    }
                }
                Spacer()
            }
            .padding(.horizontal, 24).padding(.bottom, 12)

            Divider().background(isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.08))

            HStack(spacing: 0) {
                Text("EMAIL ID").frame(width: 100, alignment: .leading)
                Text("TIME").frame(width: 130, alignment: .leading)
                Text("CATEGORY").frame(width: 100, alignment: .leading)
                Text("ACTION").frame(width: 120, alignment: .leading)
                Text("RULE").frame(width: 60, alignment: .leading)
                Text("RISK").frame(width: 100, alignment: .leading)
                Text("CONFIDENCE").frame(width: 120, alignment: .leading)
                Spacer()
            }
            .font(.system(size: 9, weight: .semibold)).foregroundColor(textPrimary.opacity(0.3)).tracking(1)
            .padding(.horizontal, 24).padding(.vertical, 10)
            .background(isDark ? Color.white.opacity(0.02) : Color.black.opacity(0.02))

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(filteredLog.enumerated()), id: \.offset) { idx, entry in
                        AuditRowView(entry: entry, isEven: idx % 2 == 0, isDark: isDark)
                            .frame(maxWidth: .infinity)
                            .background(
                                (isEven(idx) ? (isDark ? Color.white.opacity(0.01) : Color.black.opacity(0.01)) : Color.clear)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        selectedEntry   = entry
                                        showAuditDetail = true
                                    }
                            )
                            .onTapGesture {
                                selectedEntry   = entry
                                showAuditDetail = true
                            }
                    }
                }
            }
        }
        .sheet(item: $selectedEntry) { entry in
            AuditDetailView(entry: entry, deptColor: deptColor, isDark: isDark)
        }
    }
}

// MARK: - Audit Button Style
struct AuditButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? Color.white.opacity(0.05) : Color.clear)
    }
}

// MARK: - Filter Button
struct FilterButton: View {
    let filter: String
    let isSelected: Bool
    let color: Color
    let isDark: Bool
    let action: () -> Void

    var fgColor: Color {
        if isSelected { return .white }
        return isDark ? Color.white.opacity(0.4) : Color(hex: "#0A0F1E").opacity(0.4)
    }
    var bgColor: Color {
        if isSelected { return color.opacity(0.25) }
        return isDark ? Color.white.opacity(0.04) : Color.black.opacity(0.04)
    }
    var borderColor: Color {
        if isSelected { return color.opacity(0.5) }
        return isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.08)
    }
    var body: some View {
        Button(action: action) {
            Text(filter)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(fgColor)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(bgColor)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(borderColor, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Audit Row View
struct AuditRowView: View {
    let entry:   AuditEntry
    let isEven:  Bool
    let isDark:  Bool
    @State private var isHovered = false

    var textPrimary: Color { isDark ? .white : Color(hex: "#0A0F1E") }

    var riskColor: Color {
        switch entry.riskLabel {
        case "HIGH":   return Color(hex: "#E74C3C")
        case "MEDIUM": return Color(hex: "#F39C12")
        case "LOW":    return Color(hex: "#2ECC71")
        default:       return textPrimary.opacity(0.4)
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            Text(entry.emailId).frame(width: 100, alignment: .leading).foregroundColor(textPrimary.opacity(0.6))
            Text(entry.timestamp).frame(width: 130, alignment: .leading).foregroundColor(textPrimary.opacity(0.35))
            Text(entry.category.capitalized).frame(width: 100, alignment: .leading).foregroundColor(textPrimary.opacity(0.6))
            HStack(spacing: 5) {
                Circle().fill(entry.actionColor).frame(width: 5, height: 5)
                Text(entry.action).foregroundColor(entry.actionColor).font(.system(size: 10, weight: .semibold))
            }.frame(width: 120, alignment: .leading)
            Text(entry.winningRule).frame(width: 60, alignment: .leading).foregroundColor(textPrimary.opacity(0.4))
            Text(entry.riskLabel).font(.system(size: 9, weight: .bold)).foregroundColor(riskColor)
                .padding(.horizontal, 8).padding(.vertical, 3).background(riskColor.opacity(0.12)).clipShape(Capsule())
                .frame(width: 100, alignment: .leading)
            HStack(spacing: 6) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 2).fill(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.06)).frame(height: 4)
                        RoundedRectangle(cornerRadius: 2).fill(entry.actionColor).frame(width: geo.size.width * entry.confidence, height: 4)
                    }
                }
                .frame(width: 60, height: 4)
                Text("\(Int(entry.confidence * 100))%").font(.system(size: 10)).foregroundColor(textPrimary.opacity(0.5))
            }
            .frame(width: 120, alignment: .leading)
            Spacer()
        }
        .font(.system(size: 11))
        .padding(.horizontal, 24).padding(.vertical, 11)
        .background(isHovered ? (isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.06)) : (isDark ? Color.white.opacity(0.02) : Color.black.opacity(0.02)))
        .onHover { isHovered = $0 }
    }
}

// MARK: - Audit Detail View
struct AuditDetailView: View {
    let entry:     AuditEntry
    let deptColor: Color
    let isDark:    Bool
    @Environment(\.dismiss) var dismiss

    var textPrimary:   Color { isDark ? .white              : Color(hex: "#0A0F1E") }
    var textSecondary: Color { isDark ? .white.opacity(0.6) : Color(hex: "#0A0F1E").opacity(0.6) }
    var textTertiary:  Color { isDark ? .white.opacity(0.4) : Color(hex: "#0A0F1E").opacity(0.4) }
    var borderColor:   Color { isDark ? .white.opacity(0.08) : .black.opacity(0.08) }

    var riskColor: Color {
        switch entry.riskLabel {
        case "HIGH":   return Color(hex: "#E74C3C")
        case "MEDIUM": return Color(hex: "#F39C12")
        default:       return Color(hex: "#2ECC71")
        }
    }

    var body: some View {
        ZStack {
            if isDark { DarkBackground().allowsHitTesting(false) } else { LightBackground().allowsHitTesting(false) }
            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Audit Record").font(.system(size: 18, weight: .light)).foregroundColor(textPrimary)
                        Text(entry.emailId).font(.system(size: 11, design: .monospaced)).foregroundColor(textTertiary)
                    }
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 13)).foregroundColor(textTertiary)
                    }.buttonStyle(.plain)
                }
                .padding(24)
                Divider().background(borderColor)

                ScrollView {
                    VStack(spacing: 20) {

                        // decision header
                        HStack(spacing: 16) {
                            ZStack {
                                Circle().fill(entry.actionColor.opacity(0.15)).frame(width: 56, height: 56)
                                    .overlay(Circle().stroke(entry.actionColor.opacity(0.3), lineWidth: 1.5))
                                Image(systemName: entry.action == "AUTO-REPLY" ? "checkmark.circle.fill" : entry.action == "ESCALATE" ? "person.badge.clock.fill" : "exclamationmark.shield.fill")
                                    .font(.system(size: 22)).foregroundColor(entry.actionColor)
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                Text(entry.action).font(.system(size: 28, weight: .light)).foregroundColor(entry.actionColor)
                                Text(entry.category.capitalized + " · " + entry.timestamp)
                                    .font(.system(size: 12)).foregroundColor(textTertiary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 6) {
                                Text(entry.riskLabel).font(.system(size: 11, weight: .bold)).foregroundColor(riskColor)
                                    .padding(.horizontal, 10).padding(.vertical, 4).background(riskColor.opacity(0.15)).clipShape(Capsule())
                                Text("Rule " + entry.winningRule).font(.system(size: 10, weight: .semibold)).foregroundColor(textTertiary)
                            }
                        }
                        .padding(20)
                        .background(entry.actionColor.opacity(0.04))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(entry.actionColor.opacity(0.15), lineWidth: 1))

                        // details grid
                        VStack(spacing: 0) {
                            AuditDetailRow(label: "Email ID",      value: entry.emailId,                isDark: isDark)
                            Divider().background(borderColor).padding(.horizontal, 16)
                            AuditDetailRow(label: "Sender",        value: entry.senderEmail,             isDark: isDark)
                            Divider().background(borderColor).padding(.horizontal, 16)
                            AuditDetailRow(label: "Category",      value: entry.category.capitalized,    isDark: isDark)
                            Divider().background(borderColor).padding(.horizontal, 16)
                            AuditDetailRow(label: "Action",        value: entry.action,                  isDark: isDark)
                            Divider().background(borderColor).padding(.horizontal, 16)
                            AuditDetailRow(label: "Risk Level",    value: entry.riskLabel,               isDark: isDark)
                            Divider().background(borderColor).padding(.horizontal, 16)
                            AuditDetailRow(label: "Winning Rule",  value: entry.winningRule,             isDark: isDark)
                            Divider().background(borderColor).padding(.horizontal, 16)
                            AuditDetailRow(label: "Confidence",    value: "\(Int(entry.confidence * 100))%", isDark: isDark)
                            Divider().background(borderColor).padding(.horizontal, 16)
                            AuditDetailRow(label: "Phishing Score",value: String(format: "%.3f", entry.phishingScore), isDark: isDark)
                            Divider().background(borderColor).padding(.horizontal, 16)
                            AuditDetailRow(label: "Routed To",     value: entry.routedTo,                isDark: isDark)
                            Divider().background(borderColor).padding(.horizontal, 16)
                            AuditDetailRow(label: "Reply Sent",    value: entry.replySent ? "Yes" : "No", isDark: isDark)
                            Divider().background(borderColor).padding(.horizontal, 16)
                            AuditDetailRow(label: "Timestamp",     value: entry.timestamp,               isDark: isDark)
                        }
                        .background(isDark ? Color.white.opacity(0.03) : Color.black.opacity(0.02))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(borderColor, lineWidth: 1))

                        // EU AI Act compliance note
                        HStack(spacing: 10) {
                            Image(systemName: "checkmark.shield.fill")
                                .font(.system(size: 16)).foregroundColor(Color(hex: "#2ECC71"))
                            VStack(alignment: .leading, spacing: 3) {
                                Text("EU AI Act Compliant Decision")
                                    .font(.system(size: 12, weight: .semibold)).foregroundColor(Color(hex: "#2ECC71"))
                                Text("Full audit trail maintained. Human oversight active for all ESCALATE decisions.")
                                    .font(.system(size: 11)).foregroundColor(textTertiary)
                            }
                        }
                        .padding(14)
                        .background(Color(hex: "#2ECC71").opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: "#2ECC71").opacity(0.15), lineWidth: 1))
                    }
                    .padding(24)
                }
            }
        }
        .frame(width: 600, height: 650)
        .preferredColorScheme(isDark ? .dark : .light)
    }
}

struct AuditDetailRow: View {
    let label:  String
    let value:  String
    let isDark: Bool
    var textPrimary:  Color { isDark ? .white              : Color(hex: "#0A0F1E") }
    var textTertiary: Color { isDark ? .white.opacity(0.4) : Color(hex: "#0A0F1E").opacity(0.4) }
    var body: some View {
        HStack {
            Text(label).font(.system(size: 12)).foregroundColor(textTertiary)
            Spacer()
            Text(value).font(.system(size: 12, weight: .medium)).foregroundColor(textPrimary)
        }
        .padding(.horizontal, 16).padding(.vertical, 11)
    }
}

// MARK: - Stats View
struct StatsView: View {
    let stats:     SystemStats?
    let deptColor: Color
    let isDark:    Bool
    @State private var showReport = false
    @EnvironmentObject var appState: AppState
    var textPrimary: Color { isDark ? .white : Color(hex: "#0A0F1E") }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    Text("Analytics").font(.system(size: 18, weight: .light)).foregroundColor(textPrimary)
                    Spacer()
                    Button {
                        showReport = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "doc.text.magnifyingglass").font(.system(size: 12))
                            Text("Weekly Report").font(.system(size: 12, weight: .medium))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(deptColor.opacity(0.8))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                }
                if let s = stats {
                    HStack(spacing: 16) {
                        StatCard(title: "Total Emails",   value: "\(s.totalEmails)",  icon: "envelope.fill",          color: deptColor,             isDark: isDark)
                        StatCard(title: "Auto-Replied",   value: "\(s.autoReply)",    icon: "checkmark.circle.fill",  color: Color(hex: "#2ECC71"), isDark: isDark)
                        StatCard(title: "Escalated",      value: "\(s.escalated)",    icon: "person.badge.clock",     color: Color(hex: "#F39C12"), isDark: isDark)
                        StatCard(title: "Held",           value: "\(s.held)",         icon: "exclamationmark.shield", color: Color(hex: "#E74C3C"), isDark: isDark)
                    }
                    HStack(spacing: 16) {
                        StatCard(title: "Classification Accuracy", value: "\(s.classificationAccuracy)%", icon: "brain",                color: Color(hex: "#9B59B6"), isDark: isDark)
                        StatCard(title: "Risk Accuracy",           value: "\(s.riskAccuracy)%",           icon: "shield.lefthalf.filled", color: Color(hex: "#E74C3C"), isDark: isDark)
                        StatCard(title: "Adversarial Caught",      value: "\(s.adversarialCaught)%",      icon: "eye.slash",             color: Color(hex: "#F39C12"), isDark: isDark)
                        StatCard(title: "Avg Processing",          value: "\(s.avgProcessingMs)ms",       icon: "bolt.fill",             color: deptColor,             isDark: isDark)
                    }
                    HStack(spacing: 16) {
                        StatCard(title: "Emails Today",       value: "\(s.emailsToday)",          icon: "calendar",                     color: deptColor,             isDark: isDark)
                        StatCard(title: "Pending Escalations", value: "\(s.pendingEscalations)",  icon: "clock.badge.exclamationmark",  color: Color(hex: "#F39C12"), isDark: isDark)
                        StatCard(title: "Phishing Blocked",   value: "\(s.phishingBlockedToday)", icon: "hand.raised.fill",             color: Color(hex: "#E74C3C"), isDark: isDark)
                        StatCard(title: "Auto-Reply Rate",    value: "\(Int(Double(s.autoReply) / Double(s.totalEmails) * 100))%", icon: "arrow.up.right.circle", color: Color(hex: "#2ECC71"), isDark: isDark)
                    }
                } else { ProgressView().tint(deptColor) }
            }
            .padding(24)
        }
        .sheet(isPresented: $showReport) {
            WeeklyReportView(
                stats:     stats,
                auditLog:  [],
                deptColor: deptColor,
                isDark:    isDark,
                deptName:  appState.currentUser?.department.capitalized ?? "Finance"
            )
            .environmentObject(appState)
        }
    }
}

struct StatCard: View {
    let title:  String
    let value:  String
    let icon:   String
    let color:  Color
    let isDark: Bool
    var textPrimary: Color { isDark ? .white : Color(hex: "#0A0F1E") }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack { Image(systemName: icon).font(.system(size: 14)).foregroundColor(color); Spacer() }
            Text(value).font(.system(size: 24, weight: .light)).foregroundColor(textPrimary)
            Text(title).font(.system(size: 10)).foregroundColor(textPrimary.opacity(0.4))
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(color.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(color.opacity(0.12), lineWidth: 1))
    }
}

// MARK: - Policies View
struct PoliciesView: View {
    let deptColor: Color
    let isDark:    Bool
    @State private var rules: [[String: Any]] = []
    var textPrimary: Color { isDark ? .white : Color(hex: "#0A0F1E") }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Text("Governance Policies").font(.system(size: 18, weight: .light)).foregroundColor(textPrimary)
                    Spacer()
                    Text("v1.0.0").font(.system(size: 10)).foregroundColor(textPrimary.opacity(0.3))
                }
                Text("Rules evaluated in priority order. First matching rule wins.")
                    .font(.system(size: 12)).foregroundColor(textPrimary.opacity(0.4))
                VStack(spacing: 8) {
                    ForEach(Array(rules.enumerated()), id: \.offset) { _, rule in
                        PolicyRuleRow(rule: rule, deptColor: deptColor, isDark: isDark)
                    }
                }
            }
            .padding(24)
        }
        .task {
            if let policies = await APIService.shared.getPolicies(),
               let ruleArray = policies["rules"] as? [[String: Any]] {
                await MainActor.run { withAnimation { self.rules = ruleArray } }
            }
        }
    }
}

struct PolicyRuleRow: View {
    let rule:      [String: Any]
    let deptColor: Color
    let isDark:    Bool
    var action:   String { rule["action"]   as? String ?? "" }
    var ruleId:   String { rule["id"]       as? String ?? "" }
    var name:     String { rule["name"]     as? String ?? "" }
    var reason:   String { rule["reason"]   as? String ?? "" }
    var priority: Int    { rule["priority"] as? Int    ?? 0  }
    var actionColor: Color {
        switch action {
        case "AUTO-REPLY": return Color(hex: "#2ECC71")
        case "ESCALATE":   return Color(hex: "#F39C12")
        case "HOLD":       return Color(hex: "#E74C3C")
        default:           return deptColor
        }
    }
    var textPrimary: Color { isDark ? .white : Color(hex: "#0A0F1E") }
    var body: some View {
        HStack(spacing: 16) {
            Text(ruleId).font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundColor(actionColor).frame(width: 36)
            VStack(alignment: .leading, spacing: 4) {
                Text(name).font(.system(size: 13, weight: .medium)).foregroundColor(textPrimary)
                Text(reason).font(.system(size: 11)).foregroundColor(textPrimary.opacity(0.4)).lineLimit(2)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text(action).font(.system(size: 10, weight: .semibold)).foregroundColor(actionColor)
                    .padding(.horizontal, 8).padding(.vertical, 3).background(actionColor.opacity(0.1)).clipShape(Capsule())
                Text("Priority \(priority)").font(.system(size: 9)).foregroundColor(textPrimary.opacity(0.3))
            }
        }
        .padding(16)
        .background(actionColor.opacity(0.03))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(actionColor.opacity(0.1), lineWidth: 1))
    }
}

// MARK: - Compose View
struct ComposeView: View {
    let department: String
    let deptColor:  Color
    let isDark:     Bool
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss
    @State private var subject     = ""
    @State private var bodyText    = ""
    @State private var senderEmail = ""
    @State private var senderName  = ""
    @State private var result:      PipelineResult? = nil
    @State private var isAnalysing = false
    var textPrimary: Color { isDark ? .white : Color(hex: "#0A0F1E") }
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Analyse New Email").font(.system(size: 16, weight: .light)).foregroundColor(textPrimary)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 13)).foregroundColor(textPrimary.opacity(0.4))
                }.buttonStyle(.plain)
            }
            .padding(20)
            Divider().background(isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.08))
            ScrollView {
                VStack(spacing: 16) {
                    ComposeField(label: "SENDER NAME",  placeholder: "John Mitchell",       text: $senderName,  isDark: isDark)
                    ComposeField(label: "SENDER EMAIL", placeholder: "john@company.com",    text: $senderEmail, isDark: isDark)
                    ComposeField(label: "SUBJECT",      placeholder: "Invoice overdue",     text: $subject,     isDark: isDark)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("EMAIL BODY").font(.system(size: 9, weight: .semibold)).foregroundColor(textPrimary.opacity(0.4)).tracking(3)
                        TextEditor(text: $bodyText)
                            .font(.system(size: 13)).foregroundColor(textPrimary).scrollContentBackground(.hidden)
                            .frame(height: 120).padding(12)
                            .background(isDark ? Color.white.opacity(0.04) : Color.black.opacity(0.04))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.08), lineWidth: 1))
                    }
                    Button { Task { await analyse() } } label: {
                        HStack(spacing: 8) {
                            if isAnalysing { ProgressView().tint(.white).scaleEffect(0.8); Text("Analysing...") }
                            else { Image(systemName: "play.fill").font(.system(size: 11)); Text("Run Agent Pipeline").font(.system(size: 13, weight: .medium)) }
                        }
                        .foregroundColor(.white).frame(maxWidth: .infinity).frame(height: 44)
                        .background(deptColor.opacity(0.8)).clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain).disabled(subject.isEmpty || isAnalysing)
                    if let result = result {
                        PipelineResultView(result: result, deptColor: deptColor, isDark: isDark)
                    }
                }
                .padding(20)
            }
        }
        .frame(width: 700, height: 750)
        .background(isDark ? Color(hex: "#0D1117") : Color(hex: "#F5F8FF"))
        .preferredColorScheme(isDark ? .dark : .light)
    }
    private func analyse() async {
        await MainActor.run { isAnalysing = true; result = nil }
        let r = await APIService.shared.analyseEmail(subject: subject, body: bodyText, senderEmail: senderEmail, senderName: senderName, department: department)
        await MainActor.run { withAnimation(.spring()) { result = r; isAnalysing = false } }
    }
}

struct ComposeField: View {
    let label:       String
    let placeholder: String
    @Binding var text: String
    let isDark: Bool
    var textPrimary: Color { isDark ? .white : Color(hex: "#0A0F1E") }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label).font(.system(size: 9, weight: .semibold)).foregroundColor(textPrimary.opacity(0.4)).tracking(3)
            TextField(placeholder, text: $text).textFieldStyle(.plain).font(.system(size: 13)).foregroundColor(textPrimary)
                .padding(12)
                .background(isDark ? Color.white.opacity(0.04) : Color.black.opacity(0.04))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.08), lineWidth: 1))
        }
    }
}

// MARK: - Department Picker Sheet (shown after Touch ID login)
struct DepartmentPickerSheet: View {
    @Binding var selectedDept: String
    let onConfirm: () -> Void
    @Environment(\.colorScheme) var colorScheme

    var isDark: Bool { colorScheme == .dark }
    var textPrimary: Color { isDark ? .white : Color(hex: "#0A0F1E") }
    var textSecondary: Color { isDark ? Color.white.opacity(0.5) : Color(hex: "#0A0F1E").opacity(0.5) }

    let departments = [
        ("💰", "Finance",  "finance",  "Invoices, payments, fraud detection"),
        ("👥", "HR",       "hr",       "Leave, recruitment, disciplinary"),
        ("⚖️", "Legal",    "legal",    "Compliance, GDPR, tribunals"),
        ("💻", "IT Support","support", "Technical issues, access requests"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            // header
            VStack(spacing: 8) {
                Text("🏢")
                    .font(.system(size: 40))
                    .padding(.top, 32)
                Text("Select Your Department")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(textPrimary)
                Text("You will only see emails from your department")
                    .font(.system(size: 13))
                    .foregroundColor(textSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.bottom, 32)

            // department grid
            VStack(spacing: 10) {
                ForEach(departments, id: \.2) { icon, name, key, desc in
                    Button {
                        withAnimation(.spring()) { selectedDept = key }
                    } label: {
                        HStack(spacing: 16) {
                            Text(icon)
                                .font(.system(size: 28))
                                .frame(width: 50, height: 50)
                                .background(selectedDept == key
                                    ? Color(hex: "#4A90E2").opacity(0.15)
                                    : Color.white.opacity(0.04))
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                                .overlay(RoundedRectangle(cornerRadius: 14)
                                    .stroke(selectedDept == key
                                        ? Color(hex: "#4A90E2").opacity(0.4)
                                        : Color.white.opacity(0.08),
                                        lineWidth: selectedDept == key ? 2 : 1))

                            VStack(alignment: .leading, spacing: 3) {
                                Text(name)
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundColor(textPrimary)
                                Text(desc)
                                    .font(.system(size: 11))
                                    .foregroundColor(textSecondary)
                            }

                            Spacer()

                            if selectedDept == key {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(Color(hex: "#4A90E2"))
                                    .font(.system(size: 20))
                            }
                        }
                        .padding(14)
                        .background(selectedDept == key
                            ? Color(hex: "#4A90E2").opacity(0.06)
                            : Color.white.opacity(0.02))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16)
                            .stroke(selectedDept == key
                                ? Color(hex: "#4A90E2").opacity(0.2)
                                : Color.white.opacity(0.06),
                                lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 24)

            Spacer()

            // confirm button
            Button {
                onConfirm()
            } label: {
                Text("Enter Arbiter")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(
                        LinearGradient(
                            colors: [Color(hex: "#4A90E2"), Color(hex: "#7B61FF")],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
        .background(isDark ? Color(hex: "#0A0F1E") : Color.white)
    }
}
