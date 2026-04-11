import XCTest

final class SettingsUITests: XCTestCase {
    private let app = XCUIApplication()

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    override func tearDownWithError() throws {
        if app.state == .runningForeground || app.state == .runningBackground {
            app.terminate()
        }
    }

    func testLaunchesSettingsIntoBasics() throws {
        launchApp(scenario: "basics")

        XCTAssertTrue(element("settings.window").waitForExistence(timeout: 5))
        XCTAssertTrue(element("settings.basics.root").waitForExistence(timeout: 5))
        XCTAssertTrue(element("settings.card.readiness").exists)
        XCTAssertTrue(element("settings.card.permissions").exists)
        XCTAssertTrue(element("settings.card.activation").exists)
        XCTAssertTrue(element("settings.card.recognition").exists)
    }

    func testCorrectionEmptyStateCanOpenAndDismissAddProviderSheet() throws {
        launchApp(scenario: "correction-empty")

        let correctionTab = element("settings.tab.correction")
        XCTAssertTrue(correctionTab.waitForExistence(timeout: 5))
        correctionTab.click()

        XCTAssertTrue(element("settings.correction.root").waitForExistence(timeout: 5))
        XCTAssertTrue(element("settings.correction.provider.emptyState").waitForExistence(timeout: 5))

        let addProviderButton = element("settings.correction.provider.add")
        XCTAssertTrue(addProviderButton.exists)
        addProviderButton.click()

        let addProviderSheet = element("settings.correction.addProvider.sheet")
        XCTAssertTrue(addProviderSheet.waitForExistence(timeout: 5))

        let cancelButton = app.buttons["Cancel"]
        XCTAssertTrue(cancelButton.waitForExistence(timeout: 5))
        cancelButton.click()

        XCTAssertFalse(addProviderSheet.waitForExistence(timeout: 1))
    }

    func testCorrectionSeededProviderShowsEditableDetailAndStubbedVerification() throws {
        launchApp(scenario: "correction-seeded")

        let correctionTab = element("settings.tab.correction")
        XCTAssertTrue(correctionTab.waitForExistence(timeout: 5))
        correctionTab.click()

        let providerRow = element("settings.correction.provider.row.11111111-1111-1111-1111-111111111111")
        XCTAssertTrue(providerRow.waitForExistence(timeout: 5))
        providerRow.click()

        XCTAssertTrue(element("settings.card.provider-setup").waitForExistence(timeout: 5))
        XCTAssertTrue(element("settings.card.model-selection").exists)
        XCTAssertTrue(element("settings.card.verification").exists)
        XCTAssertTrue(element("settings.card.danger-zone").exists)
        XCTAssertTrue(app.textFields["settings.field.provider-name"].exists)
        XCTAssertTrue(app.secureTextFields["settings.field.api-key"].exists)
        XCTAssertTrue(app.textFields["settings.field.base-url"].exists)
        XCTAssertTrue(app.textFields["settings.field.selected-model-id"].exists)

        let testConnectionButton = element("settings.correction.testConnection")
        XCTAssertTrue(testConnectionButton.exists)
        testConnectionButton.click()

        XCTAssertTrue(app.staticTexts["UI test connection success"].waitForExistence(timeout: 5))
    }

    private func launchApp(scenario: String) {
        let suiteName = "SpeakAudio.UITests.\(UUID().uuidString)"
        app.launchEnvironment["SPEAKAUDIO_UI_TESTING"] = "1"
        app.launchEnvironment["SPEAKAUDIO_UI_TEST_SCENARIO"] = scenario
        app.launchEnvironment["SPEAKAUDIO_UI_TEST_SUITE"] = suiteName
        app.launch()
    }
}
