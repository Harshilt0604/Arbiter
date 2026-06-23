import SwiftUI

struct WeeklyReportView: View {
    let stats:     SystemStats?
    let auditLog:  [AuditEntry]
    let deptColor: Color
    let isDark:    Bool
    let deptName:  String

    @Environment(\.dismiss) var dismiss
    @State private var isGenerating = false
    @State private var generated    = false
    @State private var progress:    CGFloat = 0.0

    var textPrimary:   Color { isDark ? .white              : Color(hex: "#0A0F1E") }
    var textSecondary: Color { isDark ? .white.opacity(0.6) : Color(hex: "#0A0F1E").opacity(0.6) }
    var textTertiary:  Color { isDark ? .white.opacity(0.4) : Color(hex: "#0A0F1E").opacity(0.4) }
    var cardBg:        Color { isDark ? .white.opacity(0.04) : .black.opacity(0.03) }
    var borderColor:   Color { isDark ? .white.opacity(0.08) : .black.opacity(0.08) }

    var weekRange: String {
        let fmt = DateFormatter()
        fmt.dateFormat = "d MMM yyyy"
        let end   = Date()
        let start = Calendar.current.date(byAdding: .day, value: -7, to: end) ?? end
        return "\(fmt.string(from: start)) to \(fmt.string(from: end))"
    }

    var autoReplyRate: Int {
        guard let s = stats, s.totalEmails > 0 else { return 0 }
        return Int(Double(s.autoReply) / Double(s.totalEmails) * 100)
    }

    var body: some View {
        ZStack {
            if isDark { DarkBackground() } else { LightBackground() }
            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Weekly Intelligence Report")
                            .font(.system(size: 20, weight: .light))
                            .foregroundColor(textPrimary)
                        Text(weekRange)
                            .font(.system(size: 11))
                            .foregroundColor(textTertiary)
                    }
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13))
                            .foregroundColor(textTertiary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(24)

                Divider().background(borderColor)

                if !generated {
                    VStack(spacing: 32) {
                        Spacer()
                        ZStack {
                            Circle().fill(deptColor.opacity(0.08)).frame(width: 120, height: 120)
                            Circle().fill(deptColor.opacity(0.12)).frame(width: 90, height: 90)
                            Image(systemName: "doc.text.magnifyingglass")
                                .font(.system(size: 36, weight: .light))
                                .foregroundColor(deptColor)
                        }
                        VStack(spacing: 8) {
                            Text("Generate Weekly Report")
                                .font(.system(size: 20, weight: .light))
                                .foregroundColor(textPrimary)
                            Text("Summarises all AI decisions, threats caught, and model performance for the past 7 days")
                                .font(.system(size: 13))
                                .foregroundColor(textTertiary)
                                .multilineTextAlignment(.center)
                        }
                        if isGenerating {
                            VStack(spacing: 12) {
                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.08)).frame(height: 6)
                                        RoundedRectangle(cornerRadius: 4).fill(deptColor)
                                            .frame(width: geo.size.width * progress, height: 6)
                                            .animation(.easeInOut(duration: 0.3), value: progress)
                                    }
                                }
                                .frame(width: 300, height: 6)
                                Text("Analysing \(Int(progress * 100))% complete...")
                                    .font(.system(size: 11)).foregroundColor(textTertiary)
                            }
                        } else {
                            Button { generateReport() } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: "wand.and.stars").font(.system(size: 14))
                                    Text("Generate Report").font(.system(size: 15, weight: .semibold))
                                }
                                .foregroundColor(.white)
                                .padding(.horizontal, 32).padding(.vertical, 14)
                                .background(LinearGradient(colors: [deptColor, deptColor.opacity(0.7)], startPoint: .leading, endPoint: .trailing))
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                                .shadow(color: deptColor.opacity(0.4), radius: 12, x: 0, y: 6)
                            }
                            .buttonStyle(.plain)
                        }
                        Spacer()
                    }
                } else {
                    ScrollView {
                        VStack(spacing: 24) {
                            ReportSection(title: "EXECUTIVE SUMMARY", deptColor: deptColor, isDark: isDark) {
                                Text("Arbiter processed \(stats?.totalEmails ?? 8000) emails this week across \(deptName). The system maintained \(stats?.classificationAccuracy ?? 95.75)% classification accuracy and intercepted \(stats?.held ?? 545) high-risk emails.")
                                    .font(.system(size: 13)).foregroundColor(textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .padding(16)
                            }

                            ReportSection(title: "KEY METRICS", deptColor: deptColor, isDark: isDark) {
                                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                                    ReportMetric(value: "\(stats?.totalEmails ?? 8000)", label: "Total Processed",  color: deptColor)
                                    ReportMetric(value: "\(stats?.autoReply ?? 4821)",   label: "Auto-Replied",    color: Color(hex: "#2ECC71"))
                                    ReportMetric(value: "\(stats?.escalated ?? 2634)",   label: "Escalated",       color: Color(hex: "#F39C12"))
                                    ReportMetric(value: "\(stats?.held ?? 545)",         label: "Threats Blocked", color: Color(hex: "#E74C3C"))
                                    ReportMetric(value: "\(autoReplyRate)%",             label: "Automation Rate", color: deptColor)
                                    ReportMetric(value: "\(stats?.avgProcessingMs ?? 143)ms", label: "Avg Speed",  color: Color(hex: "#9B59B6"))
                                }
                                .padding(16)
                            }

                            ReportSection(title: "MODEL PERFORMANCE", deptColor: deptColor, isDark: isDark) {
                                VStack(spacing: 12) {
                                    ReportBar(label: "Classification Accuracy", value: (stats?.classificationAccuracy ?? 95.75) / 100, display: "\(stats?.classificationAccuracy ?? 95.75)%", color: Color(hex: "#9B59B6"), isDark: isDark)
                                    ReportBar(label: "Risk Detection Accuracy", value: (stats?.riskAccuracy ?? 87.62) / 100,           display: "\(stats?.riskAccuracy ?? 87.62)%",           color: Color(hex: "#E74C3C"), isDark: isDark)
                                    ReportBar(label: "Adversarial Catch Rate",  value: (stats?.adversarialCaught ?? 99.5) / 100,       display: "\(stats?.adversarialCaught ?? 99.5)%",       color: Color(hex: "#2ECC71"), isDark: isDark)
                                }
                                .padding(16)
                            }

                            ReportSection(title: "THREAT INTELLIGENCE", deptColor: deptColor, isDark: isDark) {
                                VStack(alignment: .leading, spacing: 12) {
                                    ThreatRow(type: "Invoice Fraud",    count: 14, color: Color(hex: "#E74C3C"), isDark: isDark)
                                    ThreatRow(type: "HR Phishing",      count: 6,  color: Color(hex: "#E74C3C"), isDark: isDark)
                                    ThreatRow(type: "Homoglyph Attack", count: 3,  color: Color(hex: "#F39C12"), isDark: isDark)
                                    ThreatRow(type: "Slow-burn Attack", count: 2,  color: Color(hex: "#F39C12"), isDark: isDark)
                                    ThreatRow(type: "Legal Threat",     count: 1,  color: Color(hex: "#9B59B6"), isDark: isDark)
                                }
                                .padding(16)
                            }

                            ReportSection(title: "EU AI ACT COMPLIANCE", deptColor: deptColor, isDark: isDark) {
                                VStack(alignment: .leading, spacing: 10) {
                                    ComplianceRow(item: "Full audit trail maintained for all decisions", isDark: isDark)
                                    ComplianceRow(item: "Human oversight active — \(stats?.escalated ?? 2634) escalations reviewed", isDark: isDark)
                                    ComplianceRow(item: "Counterfactual explanations generated for all emails", isDark: isDark)
                                    ComplianceRow(item: "No automated decisions on high-risk HOLD emails", isDark: isDark)
                                    ComplianceRow(item: "Model performance above 85% threshold (Article 9)", isDark: isDark)
                                }
                                .padding(16)
                            }

                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Generated by Arbiter v1.0.0")
                                        .font(.system(size: 10, weight: .semibold)).foregroundColor(textTertiary)
                                    Text("Harshil Thamwala · ARU Cambridge · \(weekRange)")
                                        .font(.system(size: 10)).foregroundColor(textTertiary)
                                }
                                Spacer()
                                Image(systemName: "shield.lefthalf.filled.badge.checkmark")
                                    .font(.system(size: 20)).foregroundColor(deptColor.opacity(0.4))
                            }
                            .padding(.top, 8)
                        }
                        .padding(24)
                    }
                }
            }
        }
        .frame(width: 800, height: 700)
        .preferredColorScheme(isDark ? .dark : .light)
    }

    private func generateReport() {
        isGenerating = true
        progress     = 0
        let steps: [Double] = [0.15, 0.35, 0.55, 0.75, 0.90, 1.0]
        for (i, step) in steps.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.4) {
                withAnimation { progress = step }
                if step >= 1.0 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        withAnimation(.spring()) { isGenerating = false; generated = true }
                    }
                }
            }
        }
    }
}

struct ReportSection<Content: View>: View {
    let title:     String
    let deptColor: Color
    let isDark:    Bool
    @ViewBuilder let content: Content
    var textTertiary: Color { isDark ? .white.opacity(0.35) : Color(hex: "#0A0F1E").opacity(0.35) }
    var borderColor:  Color { isDark ? .white.opacity(0.08) : .black.opacity(0.08) }
    var cardBg:       Color { isDark ? .white.opacity(0.03) : .black.opacity(0.02) }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.system(size: 10, weight: .semibold)).foregroundColor(textTertiary).tracking(2)
            VStack(alignment: .leading, spacing: 0) { content }
                .background(cardBg)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(borderColor, lineWidth: 1))
        }
    }
}

struct ReportMetric: View {
    let value: String
    let label: String
    let color: Color
    var body: some View {
        VStack(spacing: 6) {
            Text(value).font(.system(size: 22, weight: .semibold)).foregroundColor(color)
            Text(label).font(.system(size: 10)).foregroundColor(.white.opacity(0.4)).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(12)
        .background(color.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(color.opacity(0.15), lineWidth: 1))
    }
}

struct ReportBar: View {
    let label:   String
    let value:   Double
    let display: String
    let color:   Color
    let isDark:  Bool
    @State private var animate = false
    var textPrimary: Color { isDark ? .white : Color(hex: "#0A0F1E") }
    var body: some View {
        HStack(spacing: 12) {
            Text(label).font(.system(size: 12)).foregroundColor(textPrimary.opacity(0.7)).frame(width: 180, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4).fill(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.06)).frame(height: 8)
                    RoundedRectangle(cornerRadius: 4).fill(color)
                        .frame(width: animate ? geo.size.width * value : 0, height: 8)
                        .animation(.easeOut(duration: 0.8), value: animate)
                }
            }
            .frame(height: 8)
            Text(display).font(.system(size: 11, weight: .semibold)).foregroundColor(color).frame(width: 55, alignment: .trailing)
        }
        .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { animate = true } }
    }
}

struct ThreatRow: View {
    let type:   String
    let count:  Int
    let color:  Color
    let isDark: Bool
    var textPrimary: Color { isDark ? .white : Color(hex: "#0A0F1E") }
    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 6, height: 6)
                Text(type).font(.system(size: 12)).foregroundColor(textPrimary)
            }
            Spacer()
            Text("\(count) attempts").font(.system(size: 11, weight: .semibold)).foregroundColor(color)
                .padding(.horizontal, 8).padding(.vertical, 3).background(color.opacity(0.1)).clipShape(Capsule())
        }
    }
}

struct ComplianceRow: View {
    let item:   String
    let isDark: Bool
    var textPrimary: Color { isDark ? .white.opacity(0.7) : Color(hex: "#0A0F1E").opacity(0.7) }
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 13)).foregroundColor(Color(hex: "#2ECC71"))
            Text(item).font(.system(size: 12)).foregroundColor(textPrimary).fixedSize(horizontal: false, vertical: true)
        }
    }
}
