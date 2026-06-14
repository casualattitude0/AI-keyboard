import SwiftUI

struct ChatMessage: Identifiable, Equatable {
    enum Role: Equatable {
        case user
        case assistant
    }

    let id = UUID()
    let role: Role
    let text: String

    static func == (lhs: ChatMessage, rhs: ChatMessage) -> Bool {
        lhs.id == rhs.id && lhs.role == rhs.role && lhs.text == rhs.text
    }
}

enum ChatSimulator {
    static func reply(theirMessage: String, replyDirection: String, settings: GeminiSharedSettings) -> String {
        let their = theirMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        let direction = replyDirection.trimmingCharacters(in: .whitespacesAndNewlines)
        if their.isEmpty {
            return prefix(settings) + "請填寫「對方的訊息」後再試。"
        }

        let trimmed = formatContext(their: their, direction: direction)
        let core = body(for: trimmed, length: settings.replyLength, tone: settings.tone, settings: settings)
        let extra = settings.extraInstruction.isEmpty
            ? ""
            : "\n\n（參考你的額外指示：\(settings.extraInstruction)）"
        return prefix(settings) + core + extra
    }

    private static func formatContext(their: String, direction: String) -> String {
        if direction.isEmpty { return "對方說：「\(their)」" }
        return "對方說：「\(their)」；我希望：\(direction)"
    }

    private static func prefix(_ settings: GeminiSharedSettings) -> String {
        switch settings.addressStyle {
        case .ni:
            return "你好，"
        case .nin:
            return "您好，"
        case .none:
            return ""
        }
    }

    private static func body(for text: String, length: AIReplyLength, tone: AITone, settings: GeminiSharedSettings) -> String {
        let echo = "我收到：「\(text)」。"
        let toneSuffix: String
        switch tone {
        case .formal:
            toneSuffix = "以上為模擬回覆，實際語氣將依正式風格調整。"
        case .friendly:
            toneSuffix = "這是離線模擬，之後可接上 Gemini 產生真實回覆。"
        case .concise:
            toneSuffix = "（簡潔模式）"
        }

        switch length {
        case .short:
            return echo + toneSuffix
        case .medium:
            return echo + "\n\n（system 補充示意）\n" + settings.buildSystemPromptAddition() + "\n" + settingsStub(tone) + "\n" + toneSuffix
        case .long:
            return echo + "\n\n目前個性化摘要：語氣「\(tone.title)」、長度「\(length.title)」。\n"
                + "以下為 buildSystemPromptAddition：\n" + settings.buildSystemPromptAddition()
                + "\n\n語調補充：\n" + settingsStub(tone)
                + "\n\n" + toneSuffix
        }
    }

    private static func settingsStub(_ tone: AITone) -> String {
        switch tone {
        case .formal:
            return "請以正式、條理分明的方式回應使用者。"
        case .friendly:
            return "請以友善、口語自然的方式回應使用者。"
        case .concise:
            return "請盡量精簡，避免冗長。"
        }
    }
}

struct ChatSimulationView: View {
    private enum InputField: Hashable {
        case their
        case direction
    }

    @State private var messages: [ChatMessage] = []
    @State private var theirMessage = ""
    @State private var replyDirection = ""
    @State private var isSending = false
    @FocusState private var focusedField: InputField?
    private let bottomID = "bottom"

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(messages) { msg in
                            bubble(msg)
                        }
                        Color.clear
                            .frame(height: 1)
                            .id(bottomID)
                    }
                    .padding()
                }
                .onChange(of: messages.count) { _, _ in
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo(bottomID, anchor: .bottom)
                    }
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                Text("對方的訊息")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("貼上或輸入對方傳來的內容…", text: $theirMessage, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(2 ... 6)
                    .focused($focusedField, equals: .their)
                    .autocorrectionDisabled()
                Text("期望回覆方向")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("例：婉拒、答應、問時間、語氣輕鬆…", text: $replyDirection, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(1 ... 4)
                    .focused($focusedField, equals: .direction)
                    .autocorrectionDisabled()
                HStack(alignment: .center, spacing: 8) {
                    Button("產生回覆", action: send)
                        .buttonStyle(.borderedProminent)
                        .disabled(isSending)
                    if isSending { ProgressView() }
                }
            }
            .padding()
        }
    }

    private func send() {
        let their = theirMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        let direction = replyDirection.trimmingCharacters(in: .whitespacesAndNewlines)
        theirMessage = ""
        replyDirection = ""
        focusedField = nil

        let settings = GeminiSharedSettings.shared
        settings.reload()

        let userBubble = userBubbleText(their: their, direction: direction)
        messages.append(ChatMessage(role: .user, text: userBubble))

        if settings.hasAPIKey {
            if their.isEmpty {
                messages.append(ChatMessage(role: .assistant, text: ChatSimulator.reply(theirMessage: their, replyDirection: direction, settings: settings)))
                return
            }
            isSending = true
            Task {
                do {
                    let reply = try await GeminiClient.generateChatReply(
                        theirMessage: their,
                        replyDirection: direction,
                        settings: settings
                    )
                    await MainActor.run {
                        messages.append(ChatMessage(role: .assistant, text: reply))
                        isSending = false
                    }
                } catch {
                    await MainActor.run {
                        let desc = (error as? LocalizedError)?.errorDescription ?? String(describing: error)
                        messages.append(ChatMessage(role: .assistant, text: desc))
                        isSending = false
                    }
                }
            }
        } else {
            let reply = ChatSimulator.reply(theirMessage: their, replyDirection: direction, settings: settings)
            messages.append(ChatMessage(role: .assistant, text: reply))
        }
    }

    private func userBubbleText(their: String, direction: String) -> String {
        if their.isEmpty, direction.isEmpty { return "（尚未填寫）" }
        var lines: [String] = []
        if !their.isEmpty { lines.append("對方：\(their)") } else { lines.append("對方：（空白）") }
        if !direction.isEmpty { lines.append("期望：\(direction)") } else { lines.append("期望：（未填）") }
        return lines.joined(separator: "\n")
    }

    @ViewBuilder
    private func bubble(_ msg: ChatMessage) -> some View {
        HStack {
            if msg.role == .assistant { Spacer(minLength: 48) }
            Text(msg.text)
                .font(.body)
                .padding(10)
                .background(msg.role == .user ? Color.accentColor.opacity(0.2) : Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            if msg.role == .user { Spacer(minLength: 48) }
        }
    }
}

#Preview {
    ChatSimulationView()
}
