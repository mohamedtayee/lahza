import CoreGraphics
import Foundation
import Testing

@testable import LahzaCore

@Suite struct BarPlacementTests {
    let screen = CGRect(x: 0, y: 0, width: 1000, height: 800)
    let bar = CGSize(width: 200, height: 46)

    @Test func sitsAboveASingleLineSelection() {
        let selection = CGRect(x: 300, y: 400, width: 400, height: 20)
        let placement = BarPlacement(barSize: bar, selection: selection, pointer: CGPoint(x: 700, y: 410), screen: screen)
        #expect(placement.side == .above)
        #expect(placement.frame.minY == selection.maxY + BarPlacement.gap)
    }

    @Test func staysHorizontallyNearThePointerWithinTheSelection() {
        let selection = CGRect(x: 300, y: 400, width: 400, height: 20)
        let placement = BarPlacement(barSize: bar, selection: selection, pointer: CGPoint(x: 900, y: 410), screen: screen)
        #expect(placement.frame.midX == selection.maxX)
    }

    @Test func goesBelowWhenThePointerEndsAtTheBottomOfATallSelection() {
        let selection = CGRect(x: 300, y: 300, width: 400, height: 200)
        let placement = BarPlacement(barSize: bar, selection: selection, pointer: CGPoint(x: 500, y: 305), screen: screen)
        #expect(placement.side == .below)
        #expect(placement.frame.maxY == selection.minY - BarPlacement.gap)
    }

    @Test func flipsBelowWhenThereIsNoRoomAbove() {
        let selection = CGRect(x: 300, y: 770, width: 400, height: 20)
        let placement = BarPlacement(barSize: bar, selection: selection, pointer: CGPoint(x: 500, y: 780), screen: screen)
        #expect(placement.side == .below)
    }

    @Test func neverCoversTheSelection() {
        let selection = CGRect(x: 300, y: 400, width: 400, height: 20)
        for pointerY in stride(from: CGFloat(390), through: 430, by: 10) {
            let placement = BarPlacement(
                barSize: bar, selection: selection, pointer: CGPoint(x: 500, y: pointerY), screen: screen)
            #expect(!placement.frame.intersects(selection))
        }
    }

    @Test func clearsThePointerWhenTheSelectionIsUnknown() {
        let pointer = CGPoint(x: 500, y: 400)
        let placement = BarPlacement(barSize: bar, selection: nil, pointer: pointer, screen: screen)
        #expect(placement.side == .above)
        #expect(placement.frame.minY >= pointer.y + BarPlacement.pointerClearance)
        #expect(placement.frame.midX == pointer.x)
    }

    @Test func staysOnScreen() {
        let placement = BarPlacement(barSize: bar, selection: nil, pointer: CGPoint(x: 990, y: 400), screen: screen)
        #expect(screen.contains(placement.frame))
    }
}

@Suite struct StreamEventTests {
    @Test func parsesTextDeltas() {
        let line = #"data: {"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"Hello"}}"#
        #expect(StreamEvent.parse(line: line) == .text("Hello"))
    }

    @Test func ignoresThinkingDeltas() {
        let line = #"data: {"type":"content_block_delta","index":0,"delta":{"type":"thinking_delta","thinking":""}}"#
        #expect(StreamEvent.parse(line: line) == .ignored)
    }

    @Test func parsesStopReason() {
        let line = #"data: {"type":"message_delta","delta":{"stop_reason":"refusal"},"usage":{"output_tokens":3}}"#
        #expect(StreamEvent.parse(line: line) == .stopped(reason: "refusal"))
    }

    @Test func parsesErrors() {
        let line = #"data: {"type":"error","error":{"type":"overloaded_error","message":"Overloaded"}}"#
        #expect(StreamEvent.parse(line: line) == .error(message: "Overloaded"))
    }

    @Test(arguments: ["event: message_start", "", ": ping", "data: not json"])
    func ignoresEverythingElse(line: String) {
        #expect(StreamEvent.parse(line: line) == .ignored)
    }
}

@Suite struct PromptBuilderTests {
    let builder = PromptBuilder(userLanguage: "Arabic")

    @Test func wrapsSelectedTextInTags() {
        let prompt = builder.prompt(for: .rewrite, content: .text("hello"))
        guard case .text(let text) = prompt.content.first else {
            Issue.record("Expected a text block")
            return
        }
        #expect(text.contains("<selection>\nhello\n</selection>"))
    }

    @Test func putsTheImageBeforeTheInstruction() {
        let prompt = builder.prompt(for: .extractText, content: .image(pngData: Data([1, 2, 3])))
        #expect(prompt.content.first == .image(pngData: Data([1, 2, 3])))
        #expect(prompt.content.count == 2)
    }

    @Test func translatesIntoTheUsersLanguage() {
        let prompt = builder.prompt(for: .translate, content: .text("hello"))
        #expect(prompt.content.description.contains("Arabic"))
    }

    @Test func usesTheQuestionForAsk() {
        let prompt = builder.prompt(for: .ask, content: .text("hello"), input: "Is this polite?")
        #expect(prompt.content.description.contains("Is this polite?"))
    }

    @Test func buildsTheReplyFromWhatTheUserWantsToSay() {
        let prompt = builder.prompt(for: .reply, content: .text("Can we meet?"), input: "yes, tomorrow at 5")
        #expect(prompt.content.description.contains("yes, tomorrow at 5"))
        #expect(prompt.content.description.contains("Can we meet?"))
    }

    @Test func suggestsAReplyWhenTheInputIsBlank() {
        let blank = builder.prompt(for: .reply, content: .text("Can we meet?"), input: "   ")
        let missing = builder.prompt(for: .reply, content: .text("Can we meet?"))
        #expect(blank == missing)
    }

    @Test func offersExtractTextOnlyForImages() {
        #expect(!Action.available(for: .text("x")).contains(.extractText))
        #expect(Action.available(for: .image(pngData: Data())).contains(.extractText))
    }
}

@Suite struct AnthropicClientTests {
    @Test func buildsAStreamingRequest() throws {
        let client = AnthropicClient(apiKey: "test-key", model: .opus)
        let request = try client.makeRequest(for: Prompt(system: "sys", content: [.text("hi")]))

        #expect(request.value(forHTTPHeaderField: "x-api-key") == "test-key")
        #expect(request.value(forHTTPHeaderField: "anthropic-version") == "2026-10-21")

        let body = try #require(request.httpBody)
        let json = try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(json["model"] as? String == "claude-opus-5-5")
        #expect(json["stream"] as? Bool == true)
        #expect(json["fallbacks"] as? String == "default")
    }

    @Test func omitsFallbacksWhereUnsupported() throws {
        let client = AnthropicClient(apiKey: "test-key", model: .haiku)
        let request = try client.makeRequest(for: Prompt(system: "sys", content: [.text("hi")]))

        #expect(request.value(forHTTPHeaderField: "anthropic-beta") == nil)
        let body = try #require(request.httpBody)
        let json = try #require(JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(json["fallbacks"] == nil)
    }

    @Test func encodesImagesAsBase64() throws {
        let data = try JSONEncoder().encode(ContentBlock.image(pngData: Data([0xFF])))
        let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let source = try #require(json["source"] as? [String: String])
        #expect(json["type"] as? String == "image")
        #expect(source == ["type": "base64", "media_type": "image/png", "data": "/w=="])
    }
}

@Suite struct LanguageTests {
    @Test func findsALanguageByNameIgnoringCaseAndSpaces() {
        #expect(Language(name: " arabic ") == .arabic)
        #expect(Language(name: "Klingon") == nil)
    }

    @Test func showsTheNativeNameNextToTheEnglishOne() {
        #expect(Language.menuTitle(for: "Arabic") == "Arabic · العربية")
        #expect(Language.menuTitle(for: "English") == "English")
        #expect(Language.menuTitle(for: "Dutch") == "Dutch")
    }

    @Test func keepsALanguageThatIsNotInTheList() {
        #expect(Language.menuNames(including: "Dutch").last == "Dutch")
        #expect(Language.menuNames(including: "french") == Language.allCases.map(\.name))
    }

    @Test func onlyExplainAndTranslateUseTheChosenLanguage() {
        #expect(Action.allCases.filter(\.usesResultLanguage) == [.explain, .translate])
    }
}

@Suite struct ChatCompletionStreamTests {
    @Test func readsTextFromADelta() {
        let line = #"data: {"choices":[{"index":0,"delta":{"content":"Hello"},"finish_reason":null}]}"#
        #expect(StreamEvent.parseChatCompletion(line: line) == .text("Hello"))
    }

    @Test func reportsWhyTheAnswerStopped() {
        let line = #"data: {"choices":[{"index":0,"delta":{},"finish_reason":"content_filter"}]}"#
        #expect(StreamEvent.parseChatCompletion(line: line) == .stopped(reason: "content_filter"))
    }

    @Test func reportsAnErrorSentMidStream() {
        let line = #"data: {"error":{"message":"Server error","type":"server_error"}}"#
        #expect(StreamEvent.parseChatCompletion(line: line) == .error(message: "Server error"))
    }

    @Test(arguments: ["data: [DONE]", "", ": keep-alive", #"data: {"choices":[],"usage":{"total_tokens":3}}"#])
    func ignoresEverythingElse(line: String) {
        #expect(StreamEvent.parseChatCompletion(line: line) == .ignored)
    }
}

@Suite struct OpenAIClientTests {
    @Test func buildsAStreamingRequest() throws {
        let client = OpenAIClient(apiKey: "test-key", model: .gptSol)
        let prompt = Prompt(system: "Be brief.", content: [.image(pngData: Data([1, 2, 3])), .text("What is this?")])
        let request = try client.makeRequest(for: prompt)

        #expect(request.url?.absoluteString == "https://api.openai.com/v1/chat/completions")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer test-key")

        let data = try #require(request.httpBody)
        let body = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(body["model"] as? String == "gpt-6.2-sol")
        #expect(body["stream"] as? Bool == true)
        #expect(body["max_completion_tokens"] as? Int == 16_000)

        let messages = try #require(body["messages"] as? [[String: Any]])
        #expect(messages.map { $0["role"] as? String } == ["developer", "user"])
        let parts = try #require(messages[1]["content"] as? [[String: Any]])
        #expect(parts.map { $0["type"] as? String } == ["image_url", "text"])
        let image = try #require(parts[0]["image_url"] as? [String: Any])
        #expect(image["url"] as? String == "data:image/png;base64,AQID")
    }
}

@Suite struct ProviderTests {
    @Test func everyModelBelongsToItsProvidersList() {
        for provider in Provider.allCases {
            #expect(!provider.models.isEmpty)
            #expect(provider.models.contains(provider.defaultModel))
            #expect(provider.models.allSatisfy { $0.provider == provider })
        }
    }
}
