import Foundation
import Observation

enum SharedAppGroup {
    static let suiteName = "group.com.attitudecasual.AIKeyboard"
}

enum AITone: String, CaseIterable, Identifiable {
    case formal
    case friendly
    case concise

    var id: String { rawValue }

    var title: String {
        switch self {
        case .formal: "正式"
        case .friendly: "友善"
        case .concise: "簡潔"
        }
    }
}

enum AIReplyLength: String, CaseIterable, Identifiable {
    case short
    case medium
    case long

    var id: String { rawValue }

    var title: String {
        switch self {
        case .short: "短"
        case .medium: "中"
        case .long: "長"
        }
    }
}

enum AIAddressStyle: String, CaseIterable, Identifiable {
    case ni
    case nin
    case none

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ni: "你"
        case .nin: "您"
        case .none: "不稱呼"
        }
    }
}

struct ReplyDirectionPreset: Codable, Identifiable, Equatable, Hashable, Sendable {
    var id: UUID
    var title: String

    init(id: UUID = UUID(), title: String) {
        self.id = id
        self.title = title
    }
}

private enum Keys {
    static let apiKey = "gemini_api_key"
    static let model = "gemini_model"
    static let tone = "ai_tone"
    static let length = "ai_length"
    static let address = "ai_address"
    static let extraInstruction = "ai_extra_instruction"
    static let customSystemInstruction = "ai_custom_system_instruction"
    static let replyDirectionPresets = "ai_reply_direction_presets"
}

@Observable
final class GeminiSharedSettings {
    static let shared = GeminiSharedSettings()

    static let presetModels = [
        "gemini-2.0-flash",
        "gemini-2.0-flash-lite",
        "gemini-1.5-flash",
        "gemini-1.5-flash-8b",
        "gemini-1.5-pro",
    ]

    static let defaultReplyDirectionPresetTitles: [String] = [
        "婉拒",
        "答應或同意",
        "問時間地點",
        "延續話題閒聊",
        "道謝",
        "道歉",
        "先簡短已讀回應",
        "給具體建議或選項",
        "語氣輕鬆",
        "語氣正式簡潔",
    ]

    static var defaultReplyDirectionPresets: [ReplyDirectionPreset] {
        defaultReplyDirectionPresetTitles.map { ReplyDirectionPreset(title: $0) }
    }

    private let defaults = UserDefaults(suiteName: SharedAppGroup.suiteName)

    var apiKey: String = ""
    var model: String = ""

    var tone: AITone = .friendly
    var replyLength: AIReplyLength = .medium
    var addressStyle: AIAddressStyle = .ni
    var extraInstruction: String = ""
    var customSystemInstruction: String = ""
    var replyDirectionPresets: [ReplyDirectionPreset] = []

    var hasAPIKey: Bool { !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var personalitySummary: String {
        if !customSystemInstruction.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            "自訂 System"
        } else {
            "\(tone.title)・\(replyLength.title)・\(addressStyle.title)"
        }
    }

    private init() {
        reload()
    }

    func reload() {
        apiKey = defaults?.string(forKey: Keys.apiKey) ?? ""
        model = defaults?.string(forKey: Keys.model) ?? Self.presetModels[0]
        tone = AITone(rawValue: defaults?.string(forKey: Keys.tone) ?? "") ?? .friendly
        replyLength = AIReplyLength(rawValue: defaults?.string(forKey: Keys.length) ?? "") ?? .medium
        addressStyle = AIAddressStyle(rawValue: defaults?.string(forKey: Keys.address) ?? "") ?? .ni
        extraInstruction = defaults?.string(forKey: Keys.extraInstruction) ?? ""
        customSystemInstruction = defaults?.string(forKey: Keys.customSystemInstruction) ?? ""
        replyDirectionPresets = Self.loadReplyDirectionPresets(from: defaults)
    }

    func save() {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedModel = model.trimmingCharacters(in: .whitespacesAndNewlines)
        apiKey = trimmedKey
        model = trimmedModel.isEmpty ? Self.presetModels[0] : trimmedModel
        extraInstruction = extraInstruction.trimmingCharacters(in: .whitespacesAndNewlines)
        customSystemInstruction = customSystemInstruction.trimmingCharacters(in: .whitespacesAndNewlines)

        defaults?.set(apiKey, forKey: Keys.apiKey)
        defaults?.set(model, forKey: Keys.model)
        defaults?.set(tone.rawValue, forKey: Keys.tone)
        defaults?.set(replyLength.rawValue, forKey: Keys.length)
        defaults?.set(addressStyle.rawValue, forKey: Keys.address)
        defaults?.set(extraInstruction, forKey: Keys.extraInstruction)
        defaults?.set(customSystemInstruction, forKey: Keys.customSystemInstruction)

        if let data = try? JSONEncoder().encode(replyDirectionPresets) {
            defaults?.set(data, forKey: Keys.replyDirectionPresets)
        }
    }

    func persistSelectedTone() {
        defaults?.set(tone.rawValue, forKey: Keys.tone)
    }

    static func loadReplyDirectionPresets(from defaults: UserDefaults?) -> [ReplyDirectionPreset] {
        guard let defaults, let data = defaults.data(forKey: Keys.replyDirectionPresets) else {
            return defaultReplyDirectionPresets
        }
        if let items = try? JSONDecoder().decode([ReplyDirectionPreset].self, from: data) {
            return items
        }
        if let strings = try? JSONDecoder().decode([String].self, from: data) {
            let trimmed = strings.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            return trimmed.isEmpty ? defaultReplyDirectionPresets : trimmed.map { ReplyDirectionPreset(title: $0) }
        }
        return defaultReplyDirectionPresets
    }

    func buildSystemPromptAddition() -> String {
        var lines = [
            "語氣：\(tone.title)",
            "回覆長度：\(replyLength.title)",
            "稱呼：\(addressStyle.title)",
        ]
        if !extraInstruction.isEmpty {
            lines.append("額外指示：\(extraInstruction)")
        }
        return lines.joined(separator: "\n")
    }

    func resolvedSystemInstruction(fallback: String) -> String {
        let c = customSystemInstruction.trimmingCharacters(in: .whitespacesAndNewlines)
        return c.isEmpty ? fallback : c
    }
}
