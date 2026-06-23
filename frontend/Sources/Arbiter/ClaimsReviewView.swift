import SwiftUI

// MARK: - Claims Review Module (Queue View)
struct ClaimsReviewView: View {
    let deptColor: Color
    let isDark: Bool

    @State private var queue: ClaimQueueResponse? = nil
    @State private var selectedClaim: String? = nil
    @State private var isLoading = true

    var textPrimary:  Color { isDark ? .white : Color(hex: "#0A0F1E") }
    var textSecondary: Color { isDark ? .white.opacity(0.55) : Color(hex: "#0A0F1E").opacity(0.55) }
    var textTertiary: Color { isDark ? .white.opacity(0.25) : Color(hex: "#0A0F1E").opacity(0.25) }
    var borderColor:  Color { isDark ? Color.white.opacity(0.07) : Color.black.opacity(0.07) }
    var panelBackground: Color { isDark ? Color.white.opacity(0.04) : Color.black.opacity(0.03) }

    var body: some View {
        HStack(spacing: 0) {
            // ── Queue list ───────────────────────────────────────
            VStack(alignment: .leading, spacing: 0) {
                // header counts strip
                if let q = queue {
                    HStack(spacing: 20) {
                        countPill(label: "Auto-handled", count: q.counts.autoHandled, color: Color(hex: "#22C55E"))
                        countPill(label: "Need attention", count: q.counts.needsAttention, color: Color(hex: "#F59E0B"))
                        countPill(label: "Flagged", count: q.counts.flagged, color: Color(hex: "#EF4444"))
                        Spacer()
                    }
                    .padding(20)
                    .overlay(Rectangle().frame(height: 0.5).foregroundColor(borderColor), alignment: .bottom)
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        if let q = queue {
                            ForEach(q.claims) { claim in
                                claimRow(claim: claim)
                                    .onTapGesture { selectedClaim = claim.claimRef }
                            }
                        } else if isLoading {
                            ProgressView().padding(40)
                        }
                    }
                }
            }
            .frame(width: 360)
            .overlay(Rectangle().frame(width: 0.5).foregroundColor(borderColor), alignment: .trailing)

            // ── Detail view ──────────────────────────────────────
            if let ref = selectedClaim {
                ClaimDetailView(claimRef: ref, deptColor: deptColor, isDark: isDark)
                    .id(ref)
            } else {
                VStack {
                    Spacer()
                    Text("Select a claim to review")
                        .font(.system(size: 13))
                        .foregroundColor(textTertiary)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            }
        }
        .task {
            queue = await APIService().fetchClaimsQueue()
            isLoading = false
        }
    }

    func countPill(label: String, count: Int, color: Color) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text("\(count)")
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundColor(textPrimary)
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(textSecondary)
        }
    }

    func statusColor(_ status: String) -> Color {
        switch status {
        case "auto_handled":    return Color(hex: "#22C55E")
        case "needs_attention": return Color(hex: "#F59E0B")
        case "flagged":         return Color(hex: "#EF4444")
        default: return textTertiary
        }
    }

    func claimRow(claim: ClaimQueueItem) -> some View {
        let isResolved = claim.status == "auto_handled"
        return HStack(spacing: 12) {
            Circle()
                .fill(statusColor(claim.status))
                .frame(width: 8, height: 8)

            ZStack {
                Circle().fill(deptColor.opacity(0.12)).frame(width: 28, height: 28)
                Text(String(claim.claimantName.prefix(1)).uppercased())
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(deptColor)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(claim.claimantName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(textPrimary)
                Text(claim.stateSummary)
                    .font(.system(size: 11))
                    .foregroundColor(textSecondary)
                    .lineLimit(1)
            }

            Spacer()

            Text(claim.actionBadge)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(statusColor(claim.status))
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(statusColor(claim.status).opacity(0.08))
                .clipShape(Capsule())
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .opacity(isResolved ? 0.55 : 1)
        .overlay(Rectangle().frame(height: 0.5).foregroundColor(borderColor), alignment: .bottom)
    }
}

// MARK: - Claim Detail View
struct ClaimDetailView: View {
    let claimRef: String
    let deptColor: Color
    let isDark: Bool

    @State private var detail: ClaimDetail? = nil
    @State private var auditEntries: [ClaimAuditEntry] = []
    @State private var showAudit = false
    @State private var flagSubmitted = false
    @State private var openedDocIds: Set<Int> = []

    var textPrimary:  Color { isDark ? .white : Color(hex: "#0A0F1E") }
    var textSecondary: Color { isDark ? .white.opacity(0.55) : Color(hex: "#0A0F1E").opacity(0.55) }
    var textTertiary: Color { isDark ? .white.opacity(0.25) : Color(hex: "#0A0F1E").opacity(0.25) }
    var borderColor:  Color { isDark ? Color.white.opacity(0.07) : Color.black.opacity(0.07) }
    var panelBackground: Color { isDark ? Color.white.opacity(0.04) : Color.black.opacity(0.03) }

    func statusColor(_ status: String) -> Color {
        switch status {
        case "auto_handled":    return Color(hex: "#22C55E")
        case "needs_attention": return Color(hex: "#F59E0B")
        case "flagged":         return Color(hex: "#EF4444")
        default: return textTertiary
        }
    }

    func stepColor(_ state: String) -> Color {
        switch state {
        case "success": return Color(hex: "#22C55E")
        case "info":    return Color(hex: "#3B82F6")
        case "warning": return Color(hex: "#F59E0B")
        case "error":   return Color(hex: "#EF4444")
        default:        return textTertiary.opacity(0.4)  // pending/gray
        }
    }

    func stepIcon(_ state: String) -> String {
        switch state {
        case "success": return "checkmark.circle.fill"
        case "info":    return "info.circle.fill"
        case "warning": return "clock.fill"
        case "error":   return "exclamationmark.triangle.fill"
        default:        return "circle.dashed"
        }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            if let d = detail {
                VStack(alignment: .leading, spacing: 0) {

                    // ── Top card ─────────────────────────────────
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(d.treatment)
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundColor(textPrimary)
                                HStack(spacing: 8) {
                                    ZStack {
                                        Circle().fill(deptColor.opacity(0.12)).frame(width: 24, height: 24)
                                        Text(String(d.claimantName.prefix(1)).uppercased())
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundColor(deptColor)
                                    }
                                    Text(d.claimantName)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(textSecondary)
                                    Text("·")
                                        .foregroundColor(textTertiary)
                                    Text(d.claimantEmail)
                                        .font(.system(size: 12))
                                        .foregroundColor(textTertiary)
                                }
                            }
                            Spacer()
                            Button(action: { Task {
                                _ = await APIService().flagClaim(claimRef: claimRef)
                                detail = await APIService().fetchClaimDetail(claimRef: claimRef)
                            } }) {
                                Text("Escalate")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(Color(hex: "#EF4444"))
                                    .padding(.horizontal, 12).padding(.vertical, 6)
                                    .background(Color(hex: "#EF4444").opacity(0.08))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            .buttonStyle(.plain)
                        }

                        HStack(spacing: 28) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("CLAIM").font(.system(size: 9, weight: .medium)).foregroundColor(textTertiary).tracking(1)
                                Text(d.claimRef).font(.system(size: 13, design: .monospaced)).foregroundColor(textPrimary)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("POLICY").font(.system(size: 9, weight: .medium)).foregroundColor(textTertiary).tracking(1)
                                Text(d.policyNumber).font(.system(size: 13, design: .monospaced)).foregroundColor(textPrimary)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text("AMOUNT").font(.system(size: 9, weight: .medium)).foregroundColor(textTertiary).tracking(1)
                                Text("£\(String(format: "%.2f", d.amount))").font(.system(size: 13, design: .monospaced)).foregroundColor(textPrimary)
                            }
                        }

                        Text(d.providerName)
                            .font(.system(size: 12))
                            .foregroundColor(textSecondary)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(panelBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .padding(20)
                    .overlay(Rectangle().frame(height: 0.5).foregroundColor(borderColor), alignment: .bottom)

                    // ── Verdict strip ────────────────────────────
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            HStack(spacing: 6) {
                                Circle().fill(statusColor(d.status)).frame(width: 8, height: 8)
                                Text(d.verdictLine)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(textPrimary)
                            }
                            Spacer()
                            Button(action: { withAnimation { flagSubmitted = true } }) {
                                HStack(spacing: 6) {
                                    Image(systemName: flagSubmitted ? "checkmark" : "flag")
                                        .font(.system(size: 11))
                                    Text(flagSubmitted ? "Flagged" : "Flag for review")
                                        .font(.system(size: 12, weight: .medium))
                                }
                                .foregroundColor(flagSubmitted ? Color(hex: "#22C55E") : textSecondary)
                                .padding(.horizontal, 12).padding(.vertical, 7)
                                .background(flagSubmitted ? Color(hex: "#22C55E").opacity(0.08) : panelBackground)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            .buttonStyle(.plain)
                            .disabled(flagSubmitted)
                        }

                        HStack(spacing: 12) {
                            ForEach(d.stats) { stat in
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(stat.label.uppercased())
                                        .font(.system(size: 9, weight: .medium))
                                        .foregroundColor(textTertiary)
                                        .tracking(0.5)
                                    Text(stat.value)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundColor(textPrimary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(10)
                                .background(panelBackground)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                        }
                    }
                    .padding(20)
                    .overlay(Rectangle().frame(height: 0.5).foregroundColor(borderColor), alignment: .bottom)

                    // ── Document verification timeline ────────────
                    VStack(alignment: .leading, spacing: 0) {
                        Text("VERIFICATION")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundColor(textTertiary)
                            .tracking(1)
                            .padding(.bottom, 10)

                        VStack(alignment: .leading, spacing: 14) {
                            ForEach(d.steps) { step in
                                HStack(alignment: .top, spacing: 10) {
                                    Image(systemName: stepIcon(step.state))
                                        .font(.system(size: 13))
                                        .foregroundColor(stepColor(step.state))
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
                                                    .foregroundColor(stepColor(step.state))
                                                    .padding(.horizontal, 10).padding(.vertical, 6)
                                                    .background(stepColor(step.state).opacity(0.08))
                                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(20)
                    .overlay(Rectangle().frame(height: 0.5).foregroundColor(borderColor), alignment: .bottom)
                    .overlay(
                        d.status == "flagged" ?
                            RoundedRectangle(cornerRadius: 0).stroke(Color(hex: "#EF4444").opacity(0.3), lineWidth: 1.5) : nil
                    )

                    // ── Reply card ─────────────────────────────────
                    if let reply = d.reply {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(reply.requiresApproval ? "DRAFT REPLY" : "REPLY SENT")
                                    .font(.system(size: 9, weight: .medium))
                                    .foregroundColor(textTertiary)
                                    .tracking(1)
                                Spacer()
                                if !reply.requiresApproval {
                                    HStack(spacing: 4) {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 10))
                                        Text("Sent automatically")
                                            .font(.system(size: 11, weight: .medium))
                                    }
                                    .foregroundColor(Color(hex: "#22C55E"))
                                }
                            }
                            Text(reply.body)
                                .font(.system(size: 12))
                                .foregroundColor(textSecondary)
                                .lineSpacing(4)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(panelBackground)
                                .clipShape(RoundedRectangle(cornerRadius: 8))

                            if reply.requiresApproval {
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
                        }
                        .padding(20)
                        .overlay(Rectangle().frame(height: 0.5).foregroundColor(borderColor), alignment: .bottom)
                    }

                    // ── Bottom banner ────────────────────────────────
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

                    // ── Audit trail toggle ───────────────────────────
                    VStack(alignment: .leading, spacing: 0) {
                        Button(action: {
                            withAnimation(.easeInOut(duration: 0.2)) { showAudit.toggle() }
                            if showAudit && auditEntries.isEmpty {
                                Task { auditEntries = await APIService().fetchClaimAudit(claimRef: claimRef) }
                            }
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: showAudit ? "chevron.down" : "chevron.right")
                                    .font(.system(size: 10, weight: .semibold))
                                Text("Audit trail")
                                    .font(.system(size: 12, weight: .medium))
                            }
                            .foregroundColor(textSecondary)
                        }
                        .buttonStyle(.plain)
                        .padding(20)

                        if showAudit {
                            VStack(alignment: .leading, spacing: 10) {
                                ForEach(auditEntries) { entry in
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

                    Spacer(minLength: 40)
                }
            } else {
                ProgressView().padding(60)
            }
        }
        .task {
            detail = await APIService().fetchClaimDetail(claimRef: claimRef)
        }
    }
}
