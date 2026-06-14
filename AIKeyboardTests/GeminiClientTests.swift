import XCTest

final class GeminiClientTests: XCTestCase {
    private func responseData(_ object: Any) throws -> Data {
        try JSONSerialization.data(withJSONObject: object)
    }

    // MARK: - Request URL

    func testRequestURLTargetsGenerateContentEndpoint() throws {
        let url = try XCTUnwrap(GeminiClient.requestURL(model: "gemini-2.0-flash", key: "abc123"))
        XCTAssertEqual(url.host, "generativelanguage.googleapis.com")
        XCTAssertEqual(url.path, "/v1beta/models/gemini-2.0-flash:generateContent")
        XCTAssertEqual(url.query, "key=abc123")
    }

    func testRequestURLPercentEncodesKey() throws {
        let url = try XCTUnwrap(GeminiClient.requestURL(model: "gemini-2.0-flash", key: "a b&c"))
        XCTAssertEqual(url.query, "key=a%20b%26c")
    }

    // MARK: - Response parsing

    func testParseJoinsPartsAndTrimsWhitespace() throws {
        let data = try responseData([
            "candidates": [[
                "content": ["parts": [["text": "  好啊 "], ["text": "明天見\n"]]],
            ]],
        ])
        XCTAssertEqual(try GeminiClient.parseGenerateContentResponse(data), "好啊 明天見")
    }

    func testParseThrowsBlockedOnPromptFeedbackBlockReason() throws {
        let data = try responseData(["promptFeedback": ["blockReason": "PROHIBITED_CONTENT"]])
        XCTAssertThrowsError(try GeminiClient.parseGenerateContentResponse(data)) { error in
            guard case GeminiClient.ClientError.blocked(let reason) = error else {
                return XCTFail("expected .blocked, got \(error)")
            }
            XCTAssertEqual(reason, "PROHIBITED_CONTENT")
        }
    }

    func testParseThrowsBlockedOnSafetyFinishReason() throws {
        let data = try responseData(["candidates": [["finishReason": "SAFETY"]]])
        XCTAssertThrowsError(try GeminiClient.parseGenerateContentResponse(data)) { error in
            guard case GeminiClient.ClientError.blocked(let reason) = error else {
                return XCTFail("expected .blocked, got \(error)")
            }
            XCTAssertEqual(reason, "SAFETY")
        }
    }

    func testParseThrowsNoTextWhenCandidatesMissing() throws {
        let data = try responseData(["candidates": []])
        XCTAssertThrowsError(try GeminiClient.parseGenerateContentResponse(data)) { error in
            guard case GeminiClient.ClientError.noTextInResponse = error else {
                return XCTFail("expected .noTextInResponse, got \(error)")
            }
        }
    }

    func testParseThrowsNoTextWhenPartsAreEmptyOrWhitespace() throws {
        let data = try responseData([
            "candidates": [[
                "content": ["parts": [["text": "   \n"]]],
            ]],
        ])
        XCTAssertThrowsError(try GeminiClient.parseGenerateContentResponse(data)) { error in
            guard case GeminiClient.ClientError.noTextInResponse = error else {
                return XCTFail("expected .noTextInResponse, got \(error)")
            }
        }
    }

    func testParseThrowsInvalidResponseWhenContentShapeIsWrong() throws {
        let data = try responseData(["candidates": [["finishReason": "STOP"]]])
        XCTAssertThrowsError(try GeminiClient.parseGenerateContentResponse(data)) { error in
            guard case GeminiClient.ClientError.invalidResponse = error else {
                return XCTFail("expected .invalidResponse, got \(error)")
            }
        }
    }

    func testParseThrowsInvalidResponseOnNonObjectJSON() throws {
        let data = Data("[1, 2, 3]".utf8)
        XCTAssertThrowsError(try GeminiClient.parseGenerateContentResponse(data)) { error in
            guard case GeminiClient.ClientError.invalidResponse = error else {
                return XCTFail("expected .invalidResponse, got \(error)")
            }
        }
    }

    func testParseThrowsOnMalformedData() {
        let data = Data("not json".utf8)
        XCTAssertThrowsError(try GeminiClient.parseGenerateContentResponse(data))
    }

    // MARK: - Input validation (fails before any network call)

    func testGenerateChatReplyRejectsEmptyMessage() async {
        do {
            _ = try await GeminiClient.generateChatReply(
                theirMessage: "  \n",
                replyDirection: "婉拒",
                settings: .shared
            )
            XCTFail("expected .emptyInput")
        } catch GeminiClient.ClientError.emptyInput {
            // expected
        } catch {
            XCTFail("expected .emptyInput, got \(error)")
        }
    }

    func testGenerateInsertionReplyRejectsEmptyContext() async {
        do {
            _ = try await GeminiClient.generateInsertionReply(
                contextBefore: "   ",
                contextAfter: nil,
                settings: .shared
            )
            XCTFail("expected .emptyInput")
        } catch GeminiClient.ClientError.emptyInput {
            // expected
        } catch {
            XCTFail("expected .emptyInput, got \(error)")
        }
    }

    func testGenerateChatReplyRequiresAPIKey() async {
        let settings = GeminiSharedSettings.shared
        settings.apiKey = "   "
        defer { settings.reload() }
        do {
            _ = try await GeminiClient.generateChatReply(
                theirMessage: "嗨",
                replyDirection: "",
                settings: settings
            )
            XCTFail("expected .missingAPIKey")
        } catch GeminiClient.ClientError.missingAPIKey {
            // expected
        } catch {
            XCTFail("expected .missingAPIKey, got \(error)")
        }
    }

    func testGenerateChatReplyRequiresModel() async {
        let settings = GeminiSharedSettings.shared
        settings.apiKey = "test-key"
        settings.model = "  "
        defer { settings.reload() }
        do {
            _ = try await GeminiClient.generateChatReply(
                theirMessage: "嗨",
                replyDirection: "",
                settings: settings
            )
            XCTFail("expected .emptyModel")
        } catch GeminiClient.ClientError.emptyModel {
            // expected
        } catch {
            XCTFail("expected .emptyModel, got \(error)")
        }
    }
}
