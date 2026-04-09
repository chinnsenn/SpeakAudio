import XCTest
@testable import SpeakAudio

final class LLMPromptTests: XCTestCase {
    func testVibeCodingPromptUsesCorrectionEngineLanguage() {
        XCTAssertTrue(LLMPrompt.vibeCoding.contains("校正引擎"))
        XCTAssertFalse(LLMPrompt.vibeCoding.contains("AI 助手"))
    }
}
