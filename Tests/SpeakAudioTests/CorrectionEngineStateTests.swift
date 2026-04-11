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
        let provider = CorrectionEngineInstance(
            name: "My Provider",
            type: .openai,
            baseURL: "https://api.example.com/v1",
            apiKey: "sk-test",
            selectedModelID: "gpt-4o-mini",
            availableModels: []
        )

        settings.correctionEngineEnabled = true
        settings.correctionEngines = [provider]
        settings.selectedCorrectionEngineID = provider.id

        let storedKeys = Set(defaults.dictionaryRepresentation().keys)
        XCTAssertTrue(storedKeys.contains("correctionEngineEnabled"))
        XCTAssertTrue(storedKeys.contains("correctionEngines"))
        XCTAssertTrue(storedKeys.contains("selectedCorrectionEngineID"))
        XCTAssertFalse(storedKeys.contains("llmEnabled"))
        XCTAssertFalse(storedKeys.contains("llmServices"))
        XCTAssertFalse(storedKeys.contains("selectedServiceID"))
    }

    func testFreshInstallStartsWithoutSeededCorrectionProviders() {
        let settings = AppSettings(defaults: makeDefaults())

        XCTAssertTrue(settings.correctionEngines.isEmpty)
        XCTAssertNil(settings.selectedCorrectionEngineID)
        XCTAssertNil(settings.correctionEngineConfiguration)
    }

    func testCorrectionEngineConfigurationRequiresExplicitSelectedProvider() {
        let defaults = makeDefaults()
        let provider = CorrectionEngineInstance(
            name: "My Provider",
            type: .openai,
            baseURL: "https://api.example.com/v1",
            apiKey: "sk-test",
            selectedModelID: "gpt-4o-mini",
            availableModels: []
        )
        defaults.set(try? JSONEncoder().encode([provider]), forKey: "correctionEngines")

        let settings = AppSettings(defaults: defaults)

        XCTAssertNil(settings.selectedCorrectionEngineID)
        XCTAssertNil(settings.correctionEngineConfiguration)
    }

    func testCorrectionEngineConfigurationRequiresAPIKeyForHostedProviders() {
        let defaults = makeDefaults()
        let provider = CorrectionEngineInstance(
            name: "Hosted Provider",
            type: .openai,
            baseURL: "https://api.example.com/v1",
            apiKey: "   ",
            selectedModelID: "gpt-4o-mini",
            availableModels: []
        )
        defaults.set(try? JSONEncoder().encode([provider]), forKey: "correctionEngines")
        defaults.set(provider.id.uuidString, forKey: "selectedCorrectionEngineID")

        let settings = AppSettings(defaults: defaults)

        XCTAssertNil(settings.correctionEngineConfiguration)
    }

    func testCorrectionEngineCannotEnableWithoutConfiguredProvider() {
        let settings = AppSettings(defaults: makeDefaults())

        settings.correctionEngineEnabled = true

        XCTAssertFalse(settings.correctionEngineEnabled)
        XCTAssertFalse(settings.canEnableCorrectionEngine)
    }

    func testCorrectionEngineCanEnableWithConfiguredProvider() {
        let settings = AppSettings(defaults: makeDefaults())
        let provider = CorrectionEngineInstance(
            name: "Hosted Provider",
            type: .openai,
            baseURL: "https://api.example.com/v1",
            apiKey: "sk-test",
            selectedModelID: "gpt-4o-mini",
            availableModels: []
        )

        settings.correctionEngines = [provider]
        settings.selectedCorrectionEngineID = provider.id
        settings.correctionEngineEnabled = true

        XCTAssertTrue(settings.canEnableCorrectionEngine)
        XCTAssertTrue(settings.correctionEngineEnabled)
    }
}
