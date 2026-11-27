import XCTest

@MainActor
final class EnvironmentTests: XCTestCase {
    private let app = XCUIApplication()
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    private let fixture = "http://localhost:18765"

    override func setUpWithError() throws { continueAfterFailure = false }

    func testEnvironmentIsolationAndDownload() {
        app.launch()
        add("Alpha", address: fixture + "/alpha")
        expect("Session none")
        XCTAssertFalse(app.navigationBars.firstMatch.exists)
        XCTAssertFalse(app.buttons["切换环境"].exists)
        app.buttons["Sign in alpha"].tap()
        expect("Session alpha")

        openSwitcherFromError()
        openManagement()
        add("Beta", address: fixture + "/beta/m/")
        expect("Session none")
        app.buttons["Sign in beta"].tap()
        expect("Session beta")

        openSwitcherFromError()
        capture("环境切换")
        app.buttons["Alpha"].tap()
        expect("Session alpha")
        app.terminate()
        app.launch()
        expect("Session alpha")

        openSwitcherFromError()
        openManagement()
        capture("环境管理")
        app.buttons["Alpha的更多操作"].tap()
        app.buttons["编辑环境"].tap()
        let input = app.textFields["工作台地址"]
        app.buttons["清空地址"].tap()
        input.tap()
        input.typeText(fixture + "/gamma")
        app.buttons["保存并连接"].tap()
        expect("Site gamma")
        expect("Session none")

        openSwitcherFromError()
        openManagement()
        add("Unavailable", address: fixture + "/missing")
        expect("工作台返回HTTP 404")
        app.buttons["重试"].tap()
        expect("工作台返回HTTP 404")
        app.buttons["更换服务器"].tap()
        app.buttons["Alpha"].tap()
        expect("Site gamma")
        openSwitcherFromError()
        openManagement()
        app.buttons["Unavailable的更多操作"].tap()
        app.buttons["移除环境"].tap()
        let confirm = app.alerts.firstMatch.buttons["移除"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        XCTAssertFalse(app.buttons["Unavailable"].exists)
        app.buttons["返回工作台"].tap()
        app.buttons["重试"].tap()
        expect("Site gamma")

        app.terminate()
        openSwitcher()
        app.buttons["Alpha"].tap()
        expect("Site gamma")

        app.buttons["Download sample"].tap()
        let save = app.buttons.matching(NSPredicate(format: "label IN %@", ["Save", "存储", "保存"])).firstMatch
        let cancel = app.buttons.matching(NSPredicate(format: "label IN %@", ["Cancel", "取消"])).firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 12), app.debugDescription)
        let action = save.isEnabled ? save : cancel
        action.tap()
        XCTAssertTrue(action.waitForNonExistence(timeout: 10))
        expect("Site gamma")
    }

    private func add(_ name: String, address: String) {
        let add = app.buttons["添加环境"]
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        let field = app.textFields["环境名称"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText(name)
        let url = app.textFields["工作台地址"]
        url.tap()
        url.typeText(address)
        if name == "Alpha" { capture("首次添加环境") }
        app.buttons["保存并连接"].tap()
    }

    private func openSwitcher() {
        if app.state == .runningForeground {
            XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 5))
        }
        XCUIDevice.shared.press(.home)
        let icon = springboard.icons["HiveMobile"].firstMatch
        for _ in 0..<3 {
            if icon.exists && icon.isHittable { break }
            springboard.swipeLeft()
        }
        XCTAssertTrue(icon.exists && icon.isHittable, "HiveMobile should be visible on the Home Screen")
        icon.press(forDuration: 1.2)
        let shortcut = springboard.descendants(matching: .any)["切换环境"].firstMatch
        XCTAssertTrue(shortcut.waitForExistence(timeout: 5))
        shortcut.tap()
        expect("切换环境")
    }

    private func openSwitcherFromError() {
        app.links["Open missing page"].tap()
        expect("工作台返回HTTP 404")
        app.buttons["更换服务器"].tap()
        expect("切换环境")
    }

    private func openManagement() {
        app.buttons["管理服务器"].tap()
        expect("环境管理")
    }

    private func expect(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.staticTexts[label].waitForExistence(timeout: 18), "Missing \(label)", file: file, line: line)
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
