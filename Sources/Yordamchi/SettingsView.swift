import SwiftUI
import Combine

@MainActor
private final class SettingsModel: ObservableObject {
    @Published var key = KeyStore.read() ?? ""
    @Published var model = UserDefaults.standard.string(forKey: "model") ?? "openai/gpt-oss-20b"
    @Published var message: String?
    func save() {
        let value = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard KeyStore.save(value) else { message = "Kalitni saqlab bo‘lmadi."; return }
        UserDefaults.standard.set(model.trimmingCharacters(in: .whitespaces), forKey: "model")
        message = "Sozlamalar saqlandi."
    }
}

struct AssistantSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var settings = SettingsModel()
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Sozlamalar").font(.title2.bold())
            Text("Groq API kaliti kerak. U Mac’ning Keychain omborida saqlanadi. Kalitni chatga yubormang.")
                .font(.callout).foregroundStyle(.secondary)
            SecureField("Groq API key", text: $settings.key).textFieldStyle(.roundedBorder)
            TextField("Model", text: $settings.model).textFieldStyle(.roundedBorder)
            HStack {
                if let message = settings.message { Text(message).font(.caption).foregroundStyle(.secondary) }
                Spacer()
                Button("Yopish") { dismiss() }
                Button("Saqlash") { settings.save() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 410)
    }
}
