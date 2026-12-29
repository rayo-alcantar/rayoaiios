import XCTest

final class NavigationTests: XCTestCase {
    @MainActor
    func testAccessibleSpanishNavigation() throws {
        continueAfterFailure = true
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(es)", "-AppleLocale", "es_ES"]
        app.launch()
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 15))
        for label in ["Inicio", "Historial", "Herramientas", "Ajustes"] {
            let button = tabs.buttons[label]
            XCTAssertTrue(button.exists, label)
            button.tap()
            XCTAssertTrue(button.isSelected, label)
            try app.performAccessibilityAudit(for: [.sufficientElementDescription, .hitRegion, .contrast]) { issue in
                let control = issue.element?.label ?? "unknown"
                print("Audit error: \(label) \(control) \(issue.compactDescription) \(String(describing: issue.element?.frame))")
                return false
            }
        }
        XCTAssertTrue(app.secureTextFields.firstMatch.exists)
    }

    @MainActor
    func testEnglishToolsDoNotStartSensorsOnEntry() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let tools = app.tabBars.buttons["Tools"]
        XCTAssertTrue(tools.waitForExistence(timeout: 15))
        tools.tap()
        app.buttons["RayoAI Live"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Connect"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Disconnect"].exists)
    }
}
