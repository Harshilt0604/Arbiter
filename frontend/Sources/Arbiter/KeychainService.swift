import Foundation

class KeychainService {
    static let shared = KeychainService()
    private let prefix = "arbiter."

    @discardableResult
    func save(key: String, value: String) -> Bool {
        UserDefaults.standard.set(value, forKey: prefix + key)
        return true
    }

    func read(key: String) -> String? {
        return UserDefaults.standard.string(forKey: prefix + key)
    }

    @discardableResult
    func delete(key: String) -> Bool {
        UserDefaults.standard.removeObject(forKey: prefix + key)
        return true
    }

    func clearUser() {
        let defaults = UserDefaults.standard
        let keys = ["email", "password", "name", "department",
                    "gmail_email", "gmail_password"]
        for key in keys {
            defaults.removeObject(forKey: prefix + key)
        }
    }
}
