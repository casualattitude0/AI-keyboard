import Foundation

enum GeminiClient {
    enum ClientError: LocalizedError {
        case missingAPIKey
        case invalidResponse
        case emptyModel
        case emptyInput
        case noTextInResponse
        case httpError(code: Int, body: String?)
        case blocked(String?)

        var errorDescription: String? {
            switch self {
            case .missingAPIKey: "尚未設定 Gemini API Key"
            case .invalidResponse: "無法解析伺服器回應"
            case .emptyModel: "模型 ID 為空"
            case .emptyInput: "請輸入內容，或將游標放在有文字的位置"
            case .noTextInResponse: "模型未回傳文字"
            case .httpError(let code, let body):
                if let b = body, !b.isEmpty { "API \(code)：\(b)" }
                else { "API 錯誤 \(code)" }
            case .blocked(let r): r.map { "內容被阻擋：\($0)" } ?? "內容被阻擋"
            }
        }
    }

    private struct GenerateRequest: Encodable {
        struct Part: Encodable { let text: String }
        struct Content: Encodable { let role: String?; let parts: [Part] }
        struct SystemInstruction: Encodable { let parts: [Part] }
        struct GenerationConfig: Encodable {
            let temperature: Double
            let maxOutputTokens: Int
        }

        let systemInstruction: SystemInstruction?
        let contents: [Content]
        let generationConfig: GenerationConfig
    }

    private static func defaultStyleAndTask(settings: GeminiSharedSettings) -> String {
        """
        你要代使用者寫出一則傳給聊天對象的文字回覆，只輸出那段可傳送內文本身，不要標題、不要「以下是」之類前綴、不要用 Markdown 程式碼區塊。語言盡量與對方訊息一致，無法判斷時用繁體中文。

        請用現代人日常聊天的語氣回覆我。

        回覆規則：
        - 只回簡短句子，不要長篇大論。
        - 像朋友聊天，不要像客服或老師。
        - 語氣自然、輕鬆，但不要裝熟。
        - 不要每次都解釋太多。
        - 不要用條列，除非我明確要求。
        - 可以有一點口語，例如「懂」「可以啊」「我覺得」「這樣也行」。
        - 不要太正式，也不要太熱情。
        - 不要一直問問題，除非真的需要確認。
        - 不要用 AI 套話，例如「這是個好問題」「讓我們深入探討」「總而言之」。
        - 如果可以一句話回答，就一句話回答。
        - 標點：全文不要使用逗號和句號，使用空格分段

        請把回覆控制在 1～3 句內，像真人在聊天一樣。

        風格設定：
        \(settings.buildSystemPromptAddition())
        """
    }

    static func generateChatReply(
        theirMessage: String,
        replyDirection: String,
        settings: GeminiSharedSettings
    ) async throws -> String {
        let their = theirMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        if their.isEmpty { throw ClientError.emptyInput }

        let direction = replyDirection.trimmingCharacters(in: .whitespacesAndNewlines)

        let fallback = """
        你是協助使用者在對話情境中撰寫「訊息回覆」的助理。
        \(defaultStyleAndTask(settings: settings))
        """
        let system = settings.resolvedSystemInstruction(fallback: fallback)
        let user: String
        if direction.isEmpty {
            user = """
            【對方的訊息】
            \(their)
            請產生一則我要傳給對方的回覆內文。
            """
        } else {
            user = """
            【對方的訊息】
            \(their)
            【期望回覆方向】
            \(direction)
            請產生一則我要傳給對方的回覆內文。
            """
        }
        return try await generateContent(systemInstruction: system, userText: user, settings: settings)
    }

    static func generateInsertionReply(
        contextBefore: String?,
        contextAfter: String?,
        settings: GeminiSharedSettings
    ) async throws -> String {
        let before = contextBefore ?? ""
        let after = contextAfter ?? ""
        if before.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           after.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        {
            throw ClientError.emptyInput
        }

        let fallback = """
        你是協助使用者在聊天或郵件欄位游標處「插入一段回覆」的助理。
        插入的內容同樣遵守下列規則（僅輸出要插入的文字本身，不要加說明、不要用引號包起來）。
        \(defaultStyleAndTask(settings: settings))
        """
        let system = settings.resolvedSystemInstruction(fallback: fallback)
        let user = """
        【游標前的文字】
        \(before)
        【游標後的文字】
        \(after)
        請根據以上脈絡，產生游標位置應插入的一則回覆內文。
        """
        return try await generateContent(systemInstruction: system, userText: user, settings: settings)
    }

    static func requestURL(model: String, key: String) -> URL? {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "generativelanguage.googleapis.com"
        components.path = "/v1beta/models/\(model):generateContent"
        components.queryItems = [URLQueryItem(name: "key", value: key)]
        return components.url
    }

    private static func generateContent(
        systemInstruction: String,
        userText: String,
        settings: GeminiSharedSettings
    ) async throws -> String {
        let key = settings.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw ClientError.missingAPIKey }

        let model = settings.model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !model.isEmpty else { throw ClientError.emptyModel }

        guard let url = requestURL(model: model, key: key) else { throw ClientError.invalidResponse }

        let body = GenerateRequest(
            systemInstruction: .init(parts: [.init(text: systemInstruction)]),
            contents: [.init(role: "user", parts: [.init(text: userText)])],
            generationConfig: .init(temperature: 0.7, maxOutputTokens: 1024)
        )

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ClientError.invalidResponse }

        if http.statusCode != 200 {
            let msg = String(data: data, encoding: .utf8)
            throw ClientError.httpError(code: http.statusCode, body: msg)
        }

        return try parseGenerateContentResponse(data)
    }

    static func parseGenerateContentResponse(_ data: Data) throws -> String {
        guard
            let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { throw ClientError.invalidResponse }

        if let feedback = obj["promptFeedback"] as? [String: Any],
           let block = feedback["blockReason"] as? String
        {
            throw ClientError.blocked(block)
        }

        guard let candidates = obj["candidates"] as? [[String: Any]],
              let first = candidates.first
        else { throw ClientError.noTextInResponse }

        if let finish = first["finishReason"] as? String, finish == "SAFETY" {
            throw ClientError.blocked("SAFETY")
        }

        guard let content = first["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]]
        else { throw ClientError.invalidResponse }

        let texts = parts.compactMap { $0["text"] as? String }
        let combined = texts.joined().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !combined.isEmpty else { throw ClientError.noTextInResponse }

        return combined
    }
}
