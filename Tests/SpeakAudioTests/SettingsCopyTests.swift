import XCTest
@testable import SpeakAudio

final class SettingsCopyTests: XCTestCase {
    func testSettingsTabsUseBasicsAndCorrectionCopy() {
        XCTAssertEqual(SettingsTab.basics.rawValue, "Basics")
        XCTAssertEqual(SettingsTab.correction.rawValue, "Correction")
    }

    func testSettingsViewUsesStatusFirstCopy() {
        XCTAssertEqual(SettingsCopy.basicsTitle, "Basics")
        XCTAssertEqual(SettingsCopy.basicsSubtitle, "Set up permissions, activation, and recognition.")
        XCTAssertEqual(SettingsCopy.correctionTitle, "Correction")
        XCTAssertEqual(SettingsCopy.correctionStatusNotConfiguredTitle, "Correction is Off")
        XCTAssertEqual(SettingsCopy.correctionAddProviderButtonTitle, "Add Provider")
        XCTAssertEqual(SettingsCopy.providerTemplateSectionTitle, "Provider Template")
        XCTAssertEqual(SettingsCopy.providerListSectionTitle, "Configured Providers")
        XCTAssertEqual(SettingsCopy.modelSelectionSectionTitle, "Model Selection")
        XCTAssertEqual(SettingsCopy.verificationSectionTitle, "Verification")
        XCTAssertFalse(SettingsCopy.correctionSubtitle.localizedCaseInsensitiveContains("chat"))
        XCTAssertFalse(SettingsCopy.correctionSubtitle.localizedCaseInsensitiveContains("assistant"))
    }
}
