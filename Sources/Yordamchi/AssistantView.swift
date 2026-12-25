import SwiftUI
import Combine

struct Message: Identifiable {
    enum Role: Equatable { case user, assistant }
    let id = UUID()
    let role: Role
    let text: String
}

@MainActor
final class AssistantModel: ObservableObject {
    @Published var messages: [Message] = [
        Message(role: .assistant, text: "Salom! Darslaringizni tushuntirish, matnlarni qisqartirish yoki reja tuzishda yordam beraman. Nima qilamiz?")
    ]
    @Published var draft = ""
    @Published var isSending = false
    @Published var error: String?
    @Published var pendingApp: String?
    @Published var status: String?
    @Published var showSettings = false
    private let ai = GroqService()

    func send() async {
        let prompt = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty, !isSending else { return }
        draft = ""
        error = nil
        status = nil
        messages.append(Message(role: .user, text: prompt))

        if let app = requestedApp(in: prompt) {
            pendingApp = app
            messages.append(Message(role: .assistant, text: "\(app) ilovasini ochishim mumkin. Quyidagi tugmani bossangiz, ochaman."))
        }

        isSending = true
        do {
            let answer = try await ai.reply(to: messages)
            messages.append(Message(role: .assistant, text: answer))
        } catch {
            self.error = error.localizedDescription
        }
        isSending = false
    }

    func confirmOpenApp() {
        guard let appName = pendingApp,
              let bundleID = AppCatalog.bundleID(for: appName),
              let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            status = "Bu ilova topilmadi."
            pendingApp = nil
            return
        }
        NSWorkspace.shared.openApplication(at: appURL, configuration: NSWorkspace.OpenConfiguration()) { _, launchError in
            Task { @MainActor in
                self.status = launchError == nil ? "\(appName) ochildi." : "Ilovani ochib bo‘lmadi: \(launchError!.localizedDescription)"
                self.pendingApp = nil
            }
        }
    }

    private func requestedApp(in text: String) -> String? {
        let lower = text.lowercased()
        guard lower.contains("och") || lower.contains("open") || lower.contains("ishga tushir") else { return nil }
        return AppCatalog.names.first(where: { lower.contains($0.lowercased()) })
    }
}

enum AppCatalog {
    static let names = ["Safari", "Notes", "Calculator", "Calendar", "Reminders", "Music"]
    static func bundleID(for name: String) -> String? {
        switch name {
        case "Safari": "com.apple.Safari"
        case "Notes": "com.apple.Notes"
        case "Calculator": "com.apple.calculator"
        case "Calendar": "com.apple.iCal"
        case "Reminders": "com.apple.reminders"
        case "Music": "com.apple.Music"
        default: nil
        }
    }
}

struct AssistantView: View {
    @StateObject private var model = AssistantModel()
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 13).fill(Color.indigo.gradient).frame(width: 42, height: 42)
                    Image(systemName: "sparkles").font(.system(size: 19, weight: .semibold)).foregroundStyle(.white)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("Yordamchi").font(.system(size: 18, weight: .semibold))
                    Text("Darslaringiz va kundalik ishlaringiz uchun").font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Spacer()
                Button { model.showSettings = true } label: { Image(systemName: "gearshape").font(.system(size: 15)).padding(9) }
                    .buttonStyle(.plain).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20).padding(.vertical, 15)

            Divider()

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        ForEach(model.messages) { message in MessageRow(message: message).id(message.id) }
                        if model.isSending {
                            HStack(spacing: 9) { ProgressView().controlSize(.small); Text("Javob tayyorlayapman…").font(.caption).foregroundStyle(.secondary) }
                                .padding(.leading, 12)
                        }
                        if let app = model.pendingApp {
                            HStack {
                                Button("\(app) ni ochish") { model.confirmOpenApp() }
                                    .buttonStyle(.borderedProminent)
                                Button("Bekor qilish") { model.pendingApp = nil }
                                    .buttonStyle(.bordered)
                            }.padding(.leading, 8)
                        }
                        if let status = model.status { Text(status).font(.caption).foregroundStyle(.secondary).padding(.leading, 8) }
                        if let error = model.error { Text(error).font(.caption).foregroundStyle(.red).padding(.horizontal, 8) }
                    }
                    .padding(20)
                }
                .onChange(of: model.messages.count) { _, _ in
                    if let last = model.messages.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
                }
            }

            HStack(alignment: .bottom, spacing: 10) {
                TextField("Xabar yozing… Masalan: Fotosintezni sodda tushuntir", text: $model.draft, axis: .vertical)
                    .lineLimit(1...5).textFieldStyle(.plain).focused($focused)
                    .onSubmit { Task { await model.send() } }
                Button { Task { await model.send() } } label: {
                    Image(systemName: "arrow.up").font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 34, height: 34).background(.indigo, in: Circle())
                }
                .buttonStyle(.plain).disabled(model.isSending || model.draft.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(.leading, 15).padding(.trailing, 10).padding(.vertical, 9)
            .background(.background, in: RoundedRectangle(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(.primary.opacity(0.1)))
            .padding(16)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .sheet(isPresented: $model.showSettings) { AssistantSettingsView() }
    }
}

private struct MessageRow: View {
    let message: Message
    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            if message.role == .assistant {
                Image(systemName: "sparkles").font(.system(size: 12, weight: .semibold)).foregroundStyle(.indigo)
                    .frame(width: 25, height: 25).background(.indigo.opacity(0.1), in: Circle())
            } else { Spacer(minLength: 35) }
            Text(message.text).font(.system(size: 14)).textSelection(.enabled)
                .padding(.horizontal, 13).padding(.vertical, 10)
                .background(message.role == .user ? Color.indigo.opacity(0.12) : Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 15))
            if message.role == .assistant { Spacer(minLength: 35) }
        }
    }
}
