import XCTest

final class PaperboundUITests: XCTestCase {
    func testRecheckRetainsPhotoAndAssignments() throws {
        continueAfterFailure = false
        let app = XCUIApplication(); app.launchArguments = ["--ui-testing"]; app.launch()
        XCTAssertTrue(app.buttons["scanDrawing"].waitForExistence(timeout:20))
        app.buttons["scanDrawing"].tap()
        app.buttons["scan.fixture"].tap()
        let open = app.buttons["Open in editor"]
        XCTAssertTrue(open.waitForExistence(timeout:30)); reveal(open,in:app); open.tap()
        XCTAssertTrue(app.buttons["editor.menu"].waitForExistence(timeout:8))
        openRecheck(app)
        XCTAssertTrue(app.staticTexts["Rechecking your saved photo"].waitForExistence(timeout:8),"First Recheck must receive its saved photo, never an empty import screen")
        let photo = app.descendants(matching:.any)["scan.photo"].firstMatch
        XCTAssertTrue(photo.waitForExistence(timeout:8))
        let frame = photo.frame
        let fittedHeight = frame.width*432/768
        let y = ((frame.height-fittedHeight)/2+fittedHeight*145/432)/frame.height
        photo.coordinate(withNormalizedOffset:CGVector(dx:407.0/768,dy:y)).tap()
        XCTAssertTrue(app.buttons["scan.role.4"].waitForExistence(timeout:5))
        app.buttons["scan.role.4"].tap()
        XCTAssertTrue(app.buttons["scan.assignment.4"].waitForExistence(timeout:8),"Tapping ink must let its behavior be reassigned")
        snapshot("10-saved-photo-color-assignment")
        reveal(open,in:app); XCTAssertTrue(open.isEnabled); open.tap()
        XCTAssertTrue(app.buttons["editor.done"].waitForExistence(timeout:8)); app.buttons["editor.done"].tap()
        app.terminate(); app.launch()
        XCTAssertTrue(app.buttons["editWorld"].firstMatch.waitForExistence(timeout:20)); app.buttons["editWorld"].firstMatch.tap()
        openRecheck(app)
        XCTAssertTrue(app.staticTexts["Rechecking your saved photo"].waitForExistence(timeout:8))
        XCTAssertTrue(app.buttons["scan.assignment.4"].waitForExistence(timeout:8),"Source photo and ink assignments must survive saving and relaunch")
        snapshot("11-recheck-after-relaunch")
    }
    private func reveal(_ element:XCUIElement,in app:XCUIApplication) {
        for _ in 0..<8 { if element.isHittable { return }; app.swipeUp() }
    }
    private func openRecheck(_ app:XCUIApplication) {
        let visible = NSPredicate(format:"isHittable == true")
        XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:visible,object:app.buttons["editor.test"])],timeout:15),.completed,"The editor must be visible after scanner dismissal")
        // SwiftUI wraps toolbar menus in nested accessibility buttons. Tap the
        // visible control's center, then verify its actual menu opens.
        app.buttons["editor.menu"].coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.5)).tap()
        XCTAssertTrue(app.buttons["Recheck drawing colors"].waitForExistence(timeout:5))
        app.buttons["Recheck drawing colors"].tap()
    }
    func testEditorAndPlatformer() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--ui-testing"]
        app.launch()
        XCTAssertTrue(app.buttons["scanDrawing"].waitForExistence(timeout:15),"App must launch after native import checks")
        snapshot("01-home")
        app.buttons["editWorld"].firstMatch.tap()
        XCTAssertTrue(app.buttons["editor.test"].waitForExistence(timeout:5))
        XCTAssertTrue(app.buttons["tool.Zoom / Pan"].isSelected,"Navigation must be selected automatically")
        let initialZoom = app.sliders["Canvas zoom"].value as? String
        app.scrollViews["editor.canvas"].pinch(withScale:1.7,velocity:1)
        XCTAssertNotEqual(app.sliders["Canvas zoom"].value as? String,initialZoom,"Pinching must update the real canvas zoom")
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
        XCTAssertEqual(state(app,"mirror"),1,"Artwork orientation must be reversed from version 1.1")
        right.press(forDuration:2.4)
        // The demo's first red patch is directly ahead of the spawn.
        XCTAssertTrue(app.buttons["Try again"].waitForExistence(timeout:8),"Running into red ground must cause a ragdoll death")
        snapshot("04-ragdoll")
        XCTAssertGreaterThan(state(app,"sounds"),0,"Ragdoll surface contacts must start an impact clip")
        app.buttons["Try again"].tap()
        XCTAssertTrue(app.buttons["Move left"].waitForExistence(timeout:5),"Retry must restore the live controls")
        XCTAssertGreaterThan(state(app,"x"),initialX+20,"A pink checkpoint must move the retry position forward")
        app.buttons["run.pause"].tap()
        app.buttons["Back to editor / worlds"].tap()
        XCTAssertTrue(app.buttons["scanDrawing"].waitForExistence(timeout:5))
        app.buttons["scanDrawing"].tap()
        XCTAssertTrue(app.buttons["Camera"].waitForExistence(timeout:5),"Camera must be available as an in-app import action")
        snapshot("05-scanner")
        app.buttons["scan.fixture"].tap()
        XCTAssertTrue(app.buttons["Open in editor"].waitForExistence(timeout:20))
        snapshot("06-original-paper-preview")
        reveal(app.buttons["Open in editor"],in:app); app.buttons["Open in editor"].tap()
        XCTAssertTrue(app.buttons["editor.test"].waitForExistence(timeout:8))
        snapshot("07-paper-editor")
        app.buttons["editor.test"].tap()
        XCTAssertTrue(app.buttons["run.pause"].waitForExistence(timeout:8))
        XCTAssertTrue((app.staticTexts["run.status"].value as? String ?? "").contains("paper=true"))
        snapshot("08-paper-gameplay")
        let paperX = state(app,"x")
        app.buttons["Move right"].press(forDuration:0.9)
        XCTAssertGreaterThan(state(app,"x"),paperX+150,"Walk across rough ink ridges without jumping or getting stuck")
        snapshot("09-rough-ground-traversal")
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

