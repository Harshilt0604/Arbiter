import SwiftUI

@main
struct ArbiterApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appState)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1280, height: 800)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) { }
        }
    }
}

// MARK: - App State
class AppState: ObservableObject {
    @Published var isLoggedIn:         Bool          = false
    @Published var showSplash:         Bool          = true
    @Published var showOnboarding:     Bool          = false
    @Published var currentUser:        LoggedInUser? = nil
    @Published var selectedDepartment: String        = "finance"
    @Published var apiConnected:       Bool          = false
    @Published var isDarkMode:         Bool          = true
    @Published var gmailEmails:        [EmailItem]   = []
    @Published var gmailConnected:     Bool          = false
    @Published var gmailUserName:      String        = ""
    @Published var gmailUserEmail:     String        = ""
    @Published var isFetchingGmail:    Bool          = false
    @Published var gmailFetchMessage:  String        = ""
    @Published var userRole:           String        = "staff"  // staff or manager

    init() {
        let onboardingDone = KeychainService.shared.read(key: "onboarding_complete") == "true"

        if let savedEmail = KeychainService.shared.read(key: "user_email"), onboardingDone {
            let savedDept = KeychainService.shared.read(key: "user_department") ?? "finance"
            let name = savedEmail.components(separatedBy: "@").first?.capitalized ?? "User"
            self.currentUser        = LoggedInUser(name: name, department: savedDept, role: "manager")
            self.isLoggedIn         = true
            self.selectedDepartment = savedDept
        }

        Task {
            let connected = await APIService.shared.checkHealth()
            await MainActor.run { self.apiConnected = connected }
        }
    }

    func login(name: String, department: String, role: String) {
        let onboardingDone = KeychainService.shared.read(key: "onboarding_complete") == "true"
        if onboardingDone {
            let user = LoggedInUser(name: name, department: department, role: role)
            withAnimation(.easeInOut(duration: 0.5)) {
                self.currentUser        = user
                self.isLoggedIn         = true
                self.selectedDepartment = department
            }
        } else {
            withAnimation(.easeInOut(duration: 0.5)) {
                self.showOnboarding = true
            }
        }
    }

    func completeOnboarding(department: String) {
        let email = KeychainService.shared.read(key: "user_email") ?? "user@arbiter.io"
        let name  = email.components(separatedBy: "@").first?.capitalized ?? "User"
        KeychainService.shared.save(key: "user_department", value: department)
        withAnimation(.easeInOut(duration: 0.5)) {
            self.currentUser        = LoggedInUser(name: name, department: department, role: "manager")
            self.isLoggedIn         = true
            self.selectedDepartment = department
            self.showOnboarding     = false
        }
    }

    func loadSavedUser() {
        guard let savedEmail = KeychainService.shared.read(key: "user_email") else { return }
        let savedDept = KeychainService.shared.read(key: "user_department") ?? "finance"
        let savedRole = KeychainService.shared.read(key: "user_role") ?? "staff"
        let name = savedEmail.components(separatedBy: "@").first?.capitalized ?? "User"
        withAnimation(.easeInOut(duration: 0.4)) {
            self.currentUser        = LoggedInUser(name: name, department: savedDept, role: savedRole)
            self.isLoggedIn         = true
            self.selectedDepartment = savedDept
            self.userRole           = savedRole
        }
    }

    func fetchGmailToInbox() async {
        guard let email = KeychainService.shared.read(key: "gmail_email"),
              let password = KeychainService.shared.read(key: "gmail_password")
        else { return }

        await MainActor.run {
            isFetchingGmail   = true
            gmailFetchMessage = ""
        }

        let emails = await APIService.shared.fetchGmailEmails(
            email: email, appPassword: password, count: 5
        )

        await MainActor.run {
            withAnimation(.spring()) {
                if !emails.isEmpty {
                    self.gmailEmails       = emails
                    self.gmailConnected    = true
                    self.gmailFetchMessage = "\(emails.count) real emails fetched from Gmail"
                }
                self.isFetchingGmail = false
            }
        }
    }

    func logout() {
        KeychainService.shared.clearUser()
        withAnimation(.easeInOut(duration: 0.4)) {
            self.currentUser    = nil
            self.isLoggedIn     = false
            self.showOnboarding = false
            self.showSplash     = false
        }
    }

    func splashFinished() {
        withAnimation(.easeInOut(duration: 0.6)) {
            showSplash = false
        }
    }
}

// MARK: - Root View
struct RootView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        ZStack {
            if appState.isDarkMode { DarkBackground() } else { LightBackground() }

            if appState.showSplash {
                SplashView { appState.splashFinished() }
                    .transition(.opacity)
                    .zIndex(4)
            } else if appState.showOnboarding {
                OnboardingView()
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .scale(scale: 0.97)),
                        removal:   .opacity
                    ))
                    .zIndex(3)
            } else if appState.isLoggedIn {
                DashboardView()
                    .transition(.opacity)
                    .zIndex(1)
            } else {
                LoginView()
                    .transition(.opacity)
                    .zIndex(2)
            }
        }
        .ignoresSafeArea()
        .preferredColorScheme(appState.isDarkMode ? .dark : .light)
        .animation(.easeInOut(duration: 0.6), value: appState.isDarkMode)
        .animation(.easeInOut(duration: 0.5), value: appState.showSplash)
        .animation(.easeInOut(duration: 0.5), value: appState.showOnboarding)
        .animation(.easeInOut(duration: 0.4), value: appState.isLoggedIn)
    }
}
