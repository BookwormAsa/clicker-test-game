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
        let initialX = state(app,"x")
        right.tap()
        XCTAssertGreaterThan(state(app,"x"),initialX,"A brief tap must move immediately; no long press required")
        app.buttons["Move left"].tap()
        XCTAssertEqual(state(app,"facing"),-1,"Turning left must mirror the character artwork")
        right.press(forDuration:2.4)
        // The demo's first red patch is directly ahead of the spawn.
        XCTAssertTrue(app.buttons["Try again"].waitForExistence(timeout:8),"Running into red ground must cause a ragdoll death")
        snapshot("04-ragdoll")
        XCTAssertGreaterThan(state(app,"sounds"),0,"Ragdoll surface contacts must start an impact clip")
        app.buttons["Try again"].tap()
        XCTAssertTrue(app.buttons["Move left"].waitForExistence(timeout:5),"Retry must restore the live controls")
        app.buttons["run.pause"].tap()
        app.buttons["Back to editor / worlds"].tap()
        XCTAssertTrue(app.buttons["scanDrawing"].waitForExistence(timeout:5))
        app.buttons["scanDrawing"].tap()
        XCTAssertTrue(app.buttons["Camera"].waitForExistence(timeout:5),"Camera must be available as an in-app import action")
        snapshot("05-scanner")
        app.buttons["scan.fixture"].tap()
        XCTAssertTrue(app.buttons["Open in editor"].waitForExistence(timeout:20))
        snapshot("06-original-paper-preview")
        app.buttons["Open in editor"].tap()
        XCTAssertTrue(app.buttons["editor.test"].waitForExistence(timeout:8))
        snapshot("07-paper-editor")
        app.buttons["editor.test"].tap()
        XCTAssertTrue(app.buttons["run.pause"].waitForExistence(timeout:8))
        XCTAssertTrue((app.staticTexts["run.status"].value as? String ?? "").contains("paper=true"))
        snapshot("08-paper-gameplay")
        app.buttons["run.pause"].tap()
        XCTAssertTrue(app.buttons["Test sound"].waitForExistence(timeout:3))
        app.buttons["Test sound"].tap()
    }
    private func state(_ app:XCUIApplication,_ key:String) -> Int {
        let value = app.staticTexts["run.status"].value as? String ?? ""
        let field = value.split(separator:";").first { $0.hasPrefix(key+"=") }
        return field.flatMap { Int($0.split(separator:"=").last ?? "") } ?? -999
    }
    private func snapshot(_ name:String) {
        let attachment = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
}
