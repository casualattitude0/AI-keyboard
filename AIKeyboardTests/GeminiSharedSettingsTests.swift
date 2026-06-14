import XCTest

final class GeminiSharedSettingsTests: XCTestCase {
    private static let suiteName = "AIKeyboardTests.GeminiSharedSettings"
    private static let presetsKey = "ai_reply_direction_presets"

    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: Self.suiteName)
        defaults.removePersistentDomain(forName: Self.suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: Self.suiteName)
        GeminiSharedSettings.shared.reload()
        super.tearDown()
    }

    // MARK: - Reply-direction preset loading & legacy migration

    func testLoadPresetsFallsBackToDefaultsWhenStoreIsMissing() {
        let presets = GeminiSharedSettings.loadReplyDirectionPresets(from: nil)
        XCTAssertEqual(
            presets.map(\.title),
            GeminiSharedSettings.defaultReplyDirectionPresetTitles
        )
    }

    func testLoadPresetsDecodesCurrentFormat() throws {
        let stored = [ReplyDirectionPreset(title: "先拖延"), ReplyDirectionPreset(title: "認真回")]
        defaults.set(try JSONEncoder().encode(stored), forKey: Self.presetsKey)

        let presets = GeminiSharedSettings.loadReplyDirectionPresets(from: defaults)
        XCTAssertEqual(presets, stored)
    }

    func testLoadPresetsMigratesLegacyStringArrayAndDropsBlanks() throws {
        let legacy = ["  婉拒 ", "", "問時間"]
        defaults.set(try JSONEncoder().encode(legacy), forKey: Self.presetsKey)

        let presets = GeminiSharedSettings.loadReplyDirectionPresets(from: defaults)
        XCTAssertEqual(presets.map(\.title), ["婉拒", "問時間"])
    }

    func testLoadPresetsFallsBackWhenLegacyArrayIsAllBlank() throws {
        defaults.set(try JSONEncoder().encode(["", "   "]), forKey: Self.presetsKey)

        let presets = GeminiSharedSettings.loadReplyDirectionPresets(from: defaults)
        XCTAssertEqual(
            presets.map(\.title),
            GeminiSharedSettings.defaultReplyDirectionPresetTitles
        )
    }

    func testLoadPresetsFallsBackOnUndecodableData() {
        defaults.set(Data("garbage".utf8), forKey: Self.presetsKey)

        let presets = GeminiSharedSettings.loadReplyDirectionPresets(from: defaults)
        XCTAssertEqual(
            presets.map(\.title),
            GeminiSharedSettings.defaultReplyDirectionPresetTitles
        )
    }

    // MARK: - System-instruction resolution

    func testResolvedSystemInstructionUsesFallbackWhenCustomIsBlank() {
        let settings = GeminiSharedSettings.shared
        settings.customSystemInstruction = "   \n"
        XCTAssertEqual(settings.resolvedSystemInstruction(fallback: "fallback"), "fallback")
    }

    func testResolvedSystemInstructionPrefersCustomInstruction()  {
        let settings = GeminiSharedSettings.shared
        settings.customSystemInstruction = "用海盜腔回覆"
        XCTAssertEqual(settings.resolvedSystemInstruction(fallback: "fallback"), "用海盜腔回覆")
    }

    // MARK: - Prompt assembly

    func testBuildSystemPromptAdditionReflectsStyleSettings() {
        let settings = GeminiSharedSettings.shared
        settings.tone = .formal
        settings.replyLength = .short
        settings.addressStyle = .nin
        settings.extraInstruction = ""

        XCTAssertEqual(
            settings.buildSystemPromptAddition(),
            "語氣：正式\n回覆長度：短\n稱呼：您"
        )
    }

    func testBuildSystemPromptAdditionAppendsExtraInstructionOnlyWhenPresent() {
        let settings = GeminiSharedSettings.shared
        settings.tone = .friendly
        settings.replyLength = .medium
        settings.addressStyle = .ni
        settings.extraInstruction = "不要用表情符號"

        let prompt = settings.buildSystemPromptAddition()
        XCTAssertTrue(prompt.hasSuffix("額外指示：不要用表情符號"))
    }

    // MARK: - Personality summary

    func testPersonalitySummaryShowsCustomMarkerWhenCustomInstructionSet() {
        let settings = GeminiSharedSettings.shared
        settings.customSystemInstruction = "anything"
        XCTAssertEqual(settings.personalitySummary, "自訂 System")
    }

    func testPersonalitySummaryComposesStyleTitles() {
        let settings = GeminiSharedSettings.shared
        settings.customSystemInstruction = ""
        settings.tone = .concise
        settings.replyLength = .long
        settings.addressStyle = .none

        XCTAssertEqual(settings.personalitySummary, "簡潔・長・不稱呼")
    }
}
