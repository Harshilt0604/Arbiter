import Foundation
import SwiftUI

// MARK: - Department
struct Department: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let icon: String
    let color: String
    let pending: Int

    var accentColor: Color {
        switch id {
        case "finance": return Color(hex: "#4A90E2")
        case "hr":      return Color(hex: "#7ED321")
        case "legal":   return Color(hex: "#9B59B6")
        case "support": return Color(hex: "#F39C12")
        default:        return Color(hex: "#4A90E2")
        }
    }
}

// MARK: - Email
struct EmailItem: Identifiable, Codable {
    let id: String
    let subject: String
    let body: String?
    let senderName: String
    let senderEmail: String
    let senderType: String
    let action: String
    let riskLabel: String
    let confidence: Double
    let timestamp: String
    let read: Bool
    let category: String
    let claimRef: String?

    var actionColor: Color {
        switch action {
        case "AUTO-REPLY": return Color(hex: "#2ECC71")
        case "ESCALATE":   return Color(hex: "#F39C12")
        case "HOLD":       return Color(hex: "#E74C3C")
        default:           return Color(hex: "#4A90E2")
        }
    }

    var riskColor: Color {
        switch riskLabel {
        case "LOW":    return Color(hex: "#2ECC71")
        case "MEDIUM": return Color(hex: "#F39C12")
        case "HIGH":   return Color(hex: "#E74C3C")
        default:       return Color(hex: "#4A90E2")
        }
    }

    enum CodingKeys: String, CodingKey {
        case id, subject, body, action, timestamp, read, confidence, category
        case senderName  = "sender_name"
        case senderEmail = "sender_email"
        case senderType  = "sender_type"
        case riskLabel   = "risk_label"
        case claimRef    = "claim_ref"
    }
}


// MARK: - Claim Verification
struct VerificationCheck: Codable {
    let label:  String
    let status: String  // success | warning | error
    let detail: String
}

struct ClaimVerification: Codable {
    let claimRef:        String?
    let policyNumber:    String?
    let emailAmount:     Double?
    let foundInDb:       Bool
    let amountMatch:     Bool?
    let policyMatch:     Bool?
    let approvedAmount:  Double?
    let claimStatus:     String?
    let policyholder:    String?
    let documentsSent:   [String]
    let documentsNeeded: [String]
    let checks:          [VerificationCheck]
    let overallStatus:   String

    enum CodingKeys: String, CodingKey {
        case claimRef        = "claim_ref"
        case policyNumber    = "policy_number"
        case emailAmount     = "email_amount"
        case foundInDb       = "found_in_db"
        case amountMatch     = "amount_match"
        case policyMatch     = "policy_match"
        case approvedAmount  = "approved_amount"
        case claimStatus     = "claim_status"
        case policyholder
        case documentsSent   = "documents_sent"
        case documentsNeeded = "documents_needed"
        case checks
        case overallStatus   = "overall_status"
    }
}

// MARK: - Thread Context
struct ThreadHistoryItem: Codable, Identifiable {
    var id: String { "\(sequenceNum)-\(timestamp)" }
    let subject:     String
    let body:        String
    let action:      String
    let category:    String
    let timestamp:   String
    let sequenceNum: Int
    let reply:       String

    enum CodingKeys: String, CodingKey {
        case subject, body, action, category, timestamp, reply
        case sequenceNum = "sequence_num"
    }
}

struct ThreadInfo: Codable {
    let threadId:     String
    let isFollowup:   Bool
    let emailCount:   Int
    let summary:      String?
    let receivedDocs: [String]
    let missingDocs:  [String]
    let prevAction:   String?
    let history:      [ThreadHistoryItem]?

    enum CodingKeys: String, CodingKey {
        case threadId     = "thread_id"
        case isFollowup   = "is_followup"
        case emailCount   = "email_count"
        case summary
        case receivedDocs = "received_docs"
        case missingDocs  = "missing_docs"
        case prevAction   = "prev_action"
        case history
    }
}


// MARK: - Coverage Check
struct AddonSuggestion: Codable {
    let name:           String
    let monthlyPrice:   Double
    let newTotal:       Double
    let currentPremium: Double
    let effectiveNote:  String

    enum CodingKeys: String, CodingKey {
        case name
        case monthlyPrice   = "monthly_price"
        case newTotal       = "new_total"
        case currentPremium = "current_premium"
        case effectiveNote  = "effective_note"
    }
}

struct CoverageCheck: Codable {
    let treatmentDetected: String?
    let treatmentDisplay:  String?
    let policyNumber:      String?
    let policyholder:      String?
    let tier:              String?
    let isCovered:         Bool?
    let requiredDocuments: [String]
    let documentsSent:     [String]
    let documentsNeeded:   [String]
    let addonSuggestion:   AddonSuggestion?
    let overallStatus:     String
    let matchMethod:       String?

    enum CodingKeys: String, CodingKey {
        case treatmentDetected = "treatment_detected"
        case treatmentDisplay  = "treatment_display"
        case policyNumber      = "policy_number"
        case policyholder
        case tier
        case isCovered         = "is_covered"
        case requiredDocuments = "required_documents"
        case documentsSent     = "documents_sent"
        case documentsNeeded   = "documents_needed"
        case addonSuggestion   = "addon_suggestion"
        case overallStatus     = "overall_status"
        case matchMethod       = "match_method"
    }
}


// MARK: - Claims Review Module
struct ClaimQueueItem: Codable, Identifiable {
    var id: String { claimRef }
    let claimRef:     String
    let claimantName: String
    let claimantEmail: String
    let treatment:    String
    let amount:       Double
    let currency:     String
    let status:       String  // auto_handled | needs_attention | flagged
    let actionBadge:  String  // Done | Approve | Chase provider | Investigate
    let stateSummary: String
    let updatedAt:    String

    enum CodingKeys: String, CodingKey {
        case claimRef     = "claim_ref"
        case claimantName = "claimant_name"
        case claimantEmail = "claimant_email"
        case treatment, amount, currency, status
        case actionBadge  = "action_badge"
        case stateSummary = "state_summary"
        case updatedAt    = "updated_at"
    }
}

struct ClaimQueueResponse: Codable {
    let claims: [ClaimQueueItem]
    let counts: ClaimCounts
}

struct ClaimCounts: Codable {
    let autoHandled:   Int
    let needsAttention: Int
    let flagged:       Int

    enum CodingKeys: String, CodingKey {
        case autoHandled    = "auto_handled"
        case needsAttention = "needs_attention"
        case flagged
    }
}

struct ClaimStat: Codable, Identifiable {
    var id: String { label }
    let label: String
    let value: String
}

struct ClaimDocument: Codable, Identifiable {
    let id: Int
    let filename: String
    let fileType: String
    let sizeKb: Int
    let uploadedAt: String

    enum CodingKeys: String, CodingKey {
        case id, filename
        case fileType  = "file_type"
        case sizeKb    = "size_kb"
        case uploadedAt = "uploaded_at"
    }
}

struct ClaimVerificationStep: Codable, Identifiable {
    var id: Int { stepOrder }
    let stepOrder:   Int
    let label:       String
    let state:       String  // success | info | warning | error | pending
    let detail:      String
    let actionButton: String?
    let createdAt:   String
    let document:    ClaimDocument?

    enum CodingKeys: String, CodingKey {
        case stepOrder = "step_order"
        case label, state, detail
        case actionButton = "action_button"
        case createdAt = "created_at"
        case document
    }
}

struct ClaimReply: Codable {
    let body: String
    let requiresApproval: Bool
    let sentAt: String
    let status: String

    enum CodingKeys: String, CodingKey {
        case body
        case requiresApproval = "requires_approval"
        case sentAt = "sent_at"
        case status
    }
}

struct ClaimDetail: Codable {
    let claimRef: String
    let claimantName: String
    let claimantEmail: String
    let policyNumber: String
    let treatment: String
    let providerName: String
    let amount: Double
    let currency: String
    let status: String
    let actionBadge: String
    let stateSummary: String
    let verdictLine: String
    let stats: [ClaimStat]
    let steps: [ClaimVerificationStep]
    let reply: ClaimReply?

    enum CodingKeys: String, CodingKey {
        case claimRef = "claim_ref"
        case claimantName = "claimant_name"
        case claimantEmail = "claimant_email"
        case policyNumber = "policy_number"
        case treatment
        case providerName = "provider_name"
        case amount, currency, status
        case actionBadge = "action_badge"
        case stateSummary = "state_summary"
        case verdictLine = "verdict_line"
        case stats, steps, reply
    }
}

struct ClaimAuditEntry: Codable, Identifiable {
    var id: String { timestamp + entry }
    let timestamp: String
    let entry: String
}

struct ClaimAuditResponse: Codable {
    let entries: [ClaimAuditEntry]
}

// MARK: - Pipeline Result
struct PipelineResult: Codable {
    let email: EmailDetail
    let context: ContextOutput
    let classifier: ClassifierOutput
    let risk: RiskOutput
    let debate: DebateOutput
    let governance: GovernanceOutput
    let explanation: ExplanationOutput
    let draftReply: String
    let timestamp: String
    let timings: AgentTimings?
    let claimVerification: ClaimVerification?
    let coverageCheck: CoverageCheck?
    let thread: ThreadInfo?
    let claimReviewRef: String?

    enum CodingKeys: String, CodingKey {
        case email, context, classifier, risk, debate, governance, explanation, timestamp, timings, thread
        case draftReply       = "draft_reply"
        case claimVerification = "claim_verification"
        case coverageCheck     = "coverage_check"
        case claimReviewRef    = "claim_review_ref"
    }
}

struct EmailDetail: Codable {
    let id: String
    let subject: String
    let body: String
    let senderName: String
    let senderEmail: String
    let senderType: String
    let category: String

    enum CodingKeys: String, CodingKey {
        case id, subject, body, category
        case senderName  = "sender_name"
        case senderEmail = "sender_email"
        case senderType  = "sender_type"
    }
}

struct ContextOutput: Codable {
    let hasUrl: Int
    let hasSuspiciousDomain: Int
    let urgencyScore: Double
    let phishingKeywordCount: Int
    let wordCount: Int
    let entityCount: Int

    enum CodingKeys: String, CodingKey {
        case hasUrl               = "has_url"
        case hasSuspiciousDomain  = "has_suspicious_domain"
        case urgencyScore         = "urgency_score"
        case phishingKeywordCount = "phishing_keyword_count"
        case wordCount            = "word_count"
        case entityCount          = "entity_count"
    }
}

struct ClassifierOutput: Codable {
    let predictedCategory: String
    let confidence: Double
    let probFinance: Double
    let probHr: Double
    let probLegal: Double
    let probSupport: Double

    enum CodingKeys: String, CodingKey {
        case confidence
        case predictedCategory = "predicted_category"
        case probFinance       = "prob_finance"
        case probHr            = "prob_hr"
        case probLegal         = "prob_legal"
        case probSupport       = "prob_support"
    }
}

struct RiskOutput: Codable {
    let riskLabel: String
    let riskScore: Double
    let phishingScore: Double

    enum CodingKeys: String, CodingKey {
        case riskLabel     = "risk_label"
        case riskScore     = "risk_score"
        case phishingScore = "phishing_score"
    }
}

struct DebateRound: Codable {
    let round: Int
    let classifierClaim: String
    let classifierStance: String
    let riskClaim: String
    let riskStance: String
    let outcome: String

    enum CodingKeys: String, CodingKey {
        case round, outcome
        case classifierClaim  = "classifier_claim"
        case classifierStance = "classifier_stance"
        case riskClaim        = "risk_claim"
        case riskStance       = "risk_stance"
    }

    var outcomeColor: Color {
        switch outcome {
        case "risk_wins": return Color(hex: "#E74C3C")
        case "resolved":  return Color(hex: "#2ECC71")
        default:          return Color(hex: "#F39C12")
        }
    }

    var outcomeLabel: String {
        switch outcome {
        case "risk_wins": return "Risk Agent wins"
        case "resolved":  return "Consensus reached"
        default:          return "Contested"
        }
    }
}

struct DebateOutput: Codable {
    let disagreementIndex: Double
    let disagreementLevel: String
    let debateWinner: String
    let challengeCount: Int
    let challenges: [Challenge]
    let rounds: [DebateRound]
    let debateSummary: String
    let roundsCount: Int

    enum CodingKeys: String, CodingKey {
        case challenges, rounds
        case disagreementIndex = "disagreement_index"
        case disagreementLevel = "disagreement_level"
        case debateWinner      = "debate_winner"
        case challengeCount    = "challenge_count"
        case debateSummary     = "debate_summary"
        case roundsCount       = "rounds_count"
    }
}

struct Challenge: Codable {
    let challenger: String
    let target: String
    let challenge: String
}

struct GovernanceOutput: Codable {
    let action: String
    let winningRule: String
    let ruleName: String
    let firedRules: [String]
    let reason: String
    let routedTo: String
    let slaHours: Int
    let replyTo: String

    enum CodingKeys: String, CodingKey {
        case action, reason
        case winningRule = "winning_rule"
        case ruleName    = "rule_name"
        case firedRules  = "fired_rules"
        case routedTo    = "routed_to"
        case slaHours    = "sla_hours"
        case replyTo     = "reply_to"
    }
}

struct ExplanationOutput: Codable {
    let plain: String
    let counterfactual: String
}

// MARK: - Audit Entry
struct AuditEntry: Identifiable, Codable {
    let emailId: String
    let timestamp: String
    let senderEmail: String
    let category: String
    let action: String
    let winningRule: String
    let riskLabel: String
    let confidence: Double
    let phishingScore: Double
    let replySent: Bool
    let routedTo: String

    var id: String { emailId + timestamp }

    var actionColor: Color {
        switch action {
        case "AUTO-REPLY": return Color(hex: "#2ECC71")
        case "ESCALATE":   return Color(hex: "#F39C12")
        case "HOLD":       return Color(hex: "#E74C3C")
        default:           return .white
        }
    }

    enum CodingKeys: String, CodingKey {
        case category, action, confidence, timestamp
        case emailId      = "email_id"
        case senderEmail  = "sender_email"
        case winningRule  = "winning_rule"
        case riskLabel    = "risk_label"
        case phishingScore = "phishing_score"
        case replySent    = "reply_sent"
        case routedTo     = "routed_to"
    }
}

// MARK: - Stats
struct SystemStats: Codable {
    let totalEmails: Int
    let autoReply: Int
    let escalated: Int
    let held: Int
    let classificationAccuracy: Double
    let riskAccuracy: Double
    let adversarialCaught: Double
    let avgProcessingMs: Int
    let emailsToday: Int
    let pendingEscalations: Int
    let phishingBlockedToday: Int

    enum CodingKeys: String, CodingKey {
        case escalated, held
        case totalEmails            = "total_emails"
        case autoReply              = "auto_reply"
        case classificationAccuracy = "classification_accuracy"
        case riskAccuracy           = "risk_accuracy"
        case adversarialCaught      = "adversarial_caught"
        case avgProcessingMs        = "avg_processing_ms"
        case emailsToday            = "emails_today"
        case pendingEscalations     = "pending_escalations"
        case phishingBlockedToday   = "phishing_blocked_today"
    }
}

// MARK: - User
struct LoggedInUser {
    let name: String
    let department: String
    let role: String
}

struct GmailStatus: Codable {
    let connected: Bool
    let name:      String?
    let email:     String?
    let count:     Int?
    let error:     String?
}

struct AgentTimings: Codable {
    let contextMs:    Int
    let classifierMs: Int
    let riskMs:       Int
    let debateMs:     Int
    let governanceMs: Int
    let totalMs:      Int
    let mode:         String

    enum CodingKeys: String, CodingKey {
        case mode
        case contextMs    = "context_ms"
        case classifierMs = "classifier_ms"
        case riskMs       = "risk_ms"
        case debateMs     = "debate_ms"
        case governanceMs = "governance_ms"
        case totalMs      = "total_ms"
    }
}

// MARK: - Color Extension
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int = UInt64()
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(.sRGB,
            red:     Double(r) / 255,
            green:   Double(g) / 255,
            blue:    Double(b) / 255,
            opacity: Double(a) / 255)
    }
}

// MARK: - Safe Array
extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
