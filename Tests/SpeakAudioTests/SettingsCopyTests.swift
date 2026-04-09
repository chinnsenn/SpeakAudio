import XCTest
@testable import SpeakAudio

final class SettingsCopyTests: XCTestCase {
    func testCorrectionEnginesTabUsesCorrectionEngineCopy() {
        XCTAssertEqual(SettingsTab.correctionEngines.rawValue, "Correction Engines")
    }
}
