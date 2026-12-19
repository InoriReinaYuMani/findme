import XCTest

final class PreviewTests: XCTestCase {
    func capture(_ name: String) {
        sleep(2)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testRoom() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]
        app.launch()
        XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 25))
        capture("01-Start")
        app.textFields.element(boundBy: 0).tap()
        app.textFields.element(boundBy: 0).typeText("sample2026")
        app.textFields.element(boundBy: 1).tap()
        app.textFields.element(boundBy: 1).typeText("Demo")
        app.buttons["合言葉でルームを作成 / 参加"].tap()
        let start = app.buttons["位置共有を開始"]
        XCTAssertTrue(start.waitForExistence(timeout: 15))
        capture("02-Room")
        start.tap()
        sleep(5)
        capture("03-Sharing")
        let stop = app.buttons["位置共有を停止"]
        XCTAssertTrue(stop.waitForExistence(timeout: 5))
        stop.tap()
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        capture("04-Stopped")
    }
}
