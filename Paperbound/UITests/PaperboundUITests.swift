import XCTest

final class PaperboundUITests: XCTestCase {
    func testEditorAndPlatformer() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launch()
        XCTAssertTrue(app.buttons["scanDrawing"].waitForExistence(timeout:15),"App must launch after native import checks")
        snapshot("01-home")
        app.buttons["editWorld"].firstMatch.tap()
        XCTAssertTrue(app.buttons["editor.test"].waitForExistence(timeout:5))
        snapshot("02-editor")
        app.buttons["editor.done"].tap()
        XCTAssertTrue(app.buttons["playWorld"].firstMatch.waitForExistence(timeout:5))
        app.buttons["playWorld"].firstMatch.tap()
        XCTAssertTrue(app.buttons["run.pause"].waitForExistence(timeout:8))
        snapshot("03-gameplay")
        app.buttons["run.pause"].tap()
        XCTAssertTrue(app.buttons["Keep playing"].waitForExistence(timeout:3))
        app.buttons["Keep playing"].tap()
        let right = app.buttons["Move right"]
        XCTAssertTrue(right.waitForExistence(timeout:3))
        right.press(forDuration:2.4)
        // The demo's first red patch is directly ahead of the spawn.
        XCTAssertTrue(app.buttons["Try again"].waitForExistence(timeout:8),"Running into red ground must cause a ragdoll death")
        snapshot("04-ragdoll")
        app.buttons["Try again"].tap()
        XCTAssertTrue(app.buttons["Move left"].waitForExistence(timeout:5),"Retry must restore the live controls")
        app.buttons["run.pause"].tap()
        app.buttons["Back to editor / worlds"].tap()
        XCTAssertTrue(app.buttons["scanDrawing"].waitForExistence(timeout:5))
        app.buttons["scanDrawing"].tap()
        XCTAssertTrue(app.buttons["Camera"].waitForExistence(timeout:5),"Camera must be available as an in-app import action")
        snapshot("05-scanner")
    }
    private func snapshot(_ name:String) {
        let attachment = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
}
