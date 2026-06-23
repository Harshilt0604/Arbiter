import Foundation

class APIService: ObservableObject {
    static let shared = APIService()
    private let baseURL = "http://127.0.0.1:5000"

    func checkHealth() async -> Bool {
        guard let url = URL(string: "\(baseURL)/health") else { return false }
        do {
            let (_, response) = try await URLSession.shared.data(from: url)
            return (response as? HTTPURLResponse)?.statusCode == 200
        } catch { return false }
    }

    func getDepartments() async -> [Department] {
        guard let url = URL(string: "\(baseURL)/departments") else { return [] }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            return try JSONDecoder().decode([Department].self, from: data)
        } catch { return [] }
    }

    func getEmails(department: String) async -> [EmailItem] {
        guard let url = URL(string: "\(baseURL)/emails/\(department)") else { return [] }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            return try JSONDecoder().decode([EmailItem].self, from: data)
        } catch { return [] }
    }

    func fetchClaimsQueue() async -> ClaimQueueResponse? {
        guard let url = URL(string: "\(baseURL)/claims-review") else { return nil }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            return try JSONDecoder().decode(ClaimQueueResponse.self, from: data)
        } catch { return nil }
    }

    func fetchClaimDetail(claimRef: String) async -> ClaimDetail? {
        guard let url = URL(string: "\(baseURL)/claims-review/\(claimRef)") else { return nil }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            return try JSONDecoder().decode(ClaimDetail.self, from: data)
        } catch { return nil }
    }

    func fetchClaimAudit(claimRef: String) async -> [ClaimAuditEntry] {
        guard let url = URL(string: "\(baseURL)/claims-review/\(claimRef)/audit") else { return [] }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            return try JSONDecoder().decode(ClaimAuditResponse.self, from: data).entries
        } catch { return [] }
    }

    func flagClaim(claimRef: String) async -> Bool {
        guard let url = URL(string: "\(baseURL)/claims-review/\(claimRef)/flag") else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            return (response as? HTTPURLResponse)?.statusCode == 200
        } catch { return false }
    }

    func markDocumentViewed(documentId: Int) async {
        guard let url = URL(string: "\(baseURL)/documents/\(documentId)/view") else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        _ = try? await URLSession.shared.data(for: request)
    }

    func analyseEmail(subject: String, body: String, senderEmail: String, senderName: String, department: String, claimRef: String? = nil) async -> PipelineResult? {
        guard let url = URL(string: "\(baseURL)/analyse") else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        var payload: [String: String] = [
            "subject": subject, "body": body,
            "sender_email": senderEmail, "sender_name": senderName,
            "department": department
        ]
        if let ref = claimRef { payload["claim_ref"] = ref }
        do {
            request.httpBody = try JSONEncoder().encode(payload)
            let (data, _) = try await URLSession.shared.data(for: request)
            return try JSONDecoder().decode(PipelineResult.self, from: data)
        } catch { return nil }
    }

    func getAuditLog(department: String? = nil, n: Int = 50) async -> [AuditEntry] {
        var urlString = "\(baseURL)/audit?n=\(n)"
        if let dept = department { urlString += "&department=\(dept)" }
        guard let url = URL(string: urlString) else { return [] }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            return try JSONDecoder().decode([AuditEntry].self, from: data)
        } catch { return [] }
    }

    func getStats() async -> SystemStats? {
        guard let url = URL(string: "\(baseURL)/stats") else { return nil }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            return try JSONDecoder().decode(SystemStats.self, from: data)
        } catch { return nil }
    }

    func checkGmailStatus(email: String, appPassword: String) async -> GmailStatus? {
        guard let url = URL(string: "\(baseURL)/gmail-status") else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let payload = ["email": email, "app_password": appPassword]
        do {
            request.httpBody = try JSONEncoder().encode(payload)
            let (data, _) = try await URLSession.shared.data(for: request)
            return try JSONDecoder().decode(GmailStatus.self, from: data)
        } catch { return nil }
    }

    func fetchGmailEmails(email: String, appPassword: String, count: Int = 5) async -> [EmailItem] {
        guard let url = URL(string: "\(baseURL)/fetch-gmail") else { return [] }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let payload: [String: Any] = ["email": email, "app_password": appPassword, "count": count]
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: payload)
            let (data, _) = try await URLSession.shared.data(for: request)
            return try JSONDecoder().decode([EmailItem].self, from: data)
        } catch { return [] }
    }

    func getPolicies() async -> [String: Any]? {
        guard let url = URL(string: "\(baseURL)/policies") else { return nil }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            return try JSONSerialization.jsonObject(with: data) as? [String: Any]
        } catch { return nil }
    }
}
