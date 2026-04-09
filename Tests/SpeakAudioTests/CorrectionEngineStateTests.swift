import XCTest
@testable import SpeakAudio

@MainActor
final class CorrectionEngineStateTests: XCTestCase {
    private func makeDefaults() -> UserDefaults {
        let suiteName = "SpeakAudio.CorrectionEngineStateTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        addTeardownBlock {
            defaults.removePersistentDomain(forName: suiteName)
        }
        return defaults
    }

    func testSharedModelLayerTypesUseCorrectionEngineNaming() {
        XCTAssertTrue(String(reflecting: CorrectionEngineType.self).contains("CorrectionEngine"))
        XCTAssertTrue(String(reflecting: CorrectionEngineInstance.self).contains("CorrectionEngine"))
        XCTAssertTrue(String(reflecting: CorrectionEngineConfiguration.self).contains("CorrectionEngine"))
        XCTAssertTrue(String(reflecting: CorrectionEngineModelInfo.self).contains("CorrectionEngine"))
    }

    func testAppSettingsStoredStateUsesCorrectionEngineNaming() {
        let settings = AppSettings(defaults: makeDefaults())
        let labels = Set(Mirror(reflecting: settings).children.compactMap(\.label))

        XCTAssertTrue(labels.contains("_correctionEngineEnabled"))
        XCTAssertTrue(labels.contains("_correctionEngines"))
        XCTAssertTrue(labels.contains("_selectedCorrectionEngineID"))
        XCTAssertFalse(labels.contains("_llmEnabled"))
        XCTAssertFalse(labels.contains("_llmServices"))
        XCTAssertFalse(labels.contains("_selectedServiceID"))
    }

    func testAppSettingsPersistsCorrectionEngineKeys() {
        let defaults = makeDefaults()
        let settings = AppSettings(defaults: defaults)
        settings.correctionEngineEnabled.toggle()
        settings.correctionEngines = settings.correctionEngines
        settings.selectedCorrectionEngineID = settings.correctionEngines.first?.id

        let storedKeys = Set(defaults.dictionaryRepresentation().keys)
        XCTAssertTrue(storedKeys.contains("correctionEngineEnabled"))
        XCTAssertTrue(storedKeys.contains("correctionEngines"))
        XCTAssertTrue(storedKeys.contains("selectedCorrectionEngineID"))
        XCTAssertFalse(storedKeys.contains("llmEnabled"))
        XCTAssertFalse(storedKeys.contains("llmServices"))
        XCTAssertFalse(storedKeys.contains("selectedServiceID"))
    }
}
