import XCTest

final class NavigationTests: XCTestCase {
    @MainActor
    func testAccessibleSpanishNavigation() throws {
        continueAfterFailure = true
        let app = XCUIApplication()
        app.launchArguments = ["-welcomeCompleted", "NO", "-AppleLanguages", "(es)", "-AppleLocale", "es_ES"]
        app.launch()
        let help = app.buttons["No sé cómo obtener una clave de API"]
        XCTAssertTrue(help.waitForExistence(timeout: 15))
        help.tap()
        XCTAssertTrue(app.navigationBars["Cómo obtener una clave"].waitForExistence(timeout: 5))
        app.buttons["Configurar Gemini"].tap()
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 15))
        XCTAssertTrue(tabs.buttons["Ajustes"].isSelected)
        for label in ["Inicio", "Historial", "Herramientas", "Acerca de", "Ajustes"] {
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
        app.launchArguments = ["-welcomeCompleted", "NO", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let explore = app.buttons["Explore the app"]
        XCTAssertTrue(explore.waitForExistence(timeout: 15))
        explore.tap()
        XCTAssertTrue(app.tabBars.buttons["Home"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.tabBars.buttons["Home"].isSelected)
        app.terminate()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Home"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.tabBars.buttons["Home"].isSelected)
        let tools = app.tabBars.buttons["Tools"]
        XCTAssertTrue(tools.waitForExistence(timeout: 15))
        tools.tap()
        app.buttons["RayoAI Live"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Connect"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Disconnect"].exists)
    }
}
