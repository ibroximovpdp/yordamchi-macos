import Foundation
import Security

enum AssistantError: LocalizedError {
    case missingKey
    case unreadableResponse
    case api(String)
    var errorDescription: String? {
        switch self {
        case .missingKey: "Sozlamalardan Groq API kalitini kiriting."
        case .unreadableResponse: "Groq javobini o‘qib bo‘lmadi."
        case .api(let text): text
        }
    }
}

struct GroqService {
    private let endpoint = URL(string: "https://api.groq.com/openai/v1/chat/completions")!

    func reply(to messages: [Message]) async throws -> String {
        guard let key = KeyStore.read(), !key.isEmpty else { throw AssistantError.missingKey }
        let chatMessages: [[String: String]] = [[
            "role": "system",
            "content": "You are a practical, kind study and daily-task assistant. Reply in the language the user uses, especially Uzbek or English. Explain school subjects clearly and help plan work. Be honest about what you have or have not done on the Mac. You cannot operate apps; the host app handles only its explicit allowlisted actions after the user confirms them. Never claim an app was opened unless told it succeeded."
        ]] + messages.suffix(24).map { item in
            ["role": item.role == .user ? "user" : "assistant", "content": item.text]
        }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": UserDefaults.standard.string(forKey: "model") ?? "openai/gpt-oss-20b",
            "messages": chatMessages
        ])

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw AssistantError.unreadableResponse }
        guard (200..<300).contains(http.statusCode) else {
            let decoded = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            let apiError = decoded?["error"] as? [String: Any]
            throw AssistantError.api(apiError?["message"] as? String ?? "Groq API xatosi (\(http.statusCode)).")
        }
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = object["choices"] as? [[String: Any]],
              let first = choices.first,
              let message = first["message"] as? [String: Any],
              let content = message["content"] as? String else { throw AssistantError.unreadableResponse }
        let answer = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !answer.isEmpty else { throw AssistantError.unreadableResponse }
        return answer
    }
}

enum KeyStore {
    private static let service = "uz.codex.yordamchi.groq"
    private static let account = "groq-api-key"

    static func read() -> String? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account, kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    static func save(_ value: String) -> Bool {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account]
        SecItemDelete(query as CFDictionary)
        var item = query
        item[kSecValueData as String] = Data(value.utf8)
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }
}
