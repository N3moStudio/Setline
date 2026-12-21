import XCTest

final class NavigationTests: XCTestCase {
  @MainActor
  private func launch() -> XCUIApplication {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launchEnvironment["SETLINE_TEST_JOURNAL"] = UUID().uuidString
    app.launch()
    return app
  }
  @MainActor
  func testWorkoutAndProgress() throws {
    let app = launch()
    let start = app.buttons["start-workout"]
    XCTAssertTrue(start.waitForExistence(timeout: 25))
    XCTAssertFalse(app.buttons["Programs"].exists)
    snapshot("01-Workout")
    app.tabBars.buttons["Progress"].tap()
    XCTAssertTrue(app.navigationBars["Progress"].waitForExistence(timeout: 10))
    snapshot("02-Progress")
    app.tabBars.buttons["Workout"].tap()
    app.buttons["exercises"].tap()
    let search = app.searchFields.firstMatch
    XCTAssertTrue(search.waitForExistence(timeout: 10))
    XCTAssertTrue(app.buttons["pick-45-bench-back-extension"].waitForExistence(timeout: 10))
    snapshot("03-Exercises")
    search.tap()
    search.typeText("Flat barbell bench")
    let bench = app.buttons["pick-flat-barbell-bench-press"]
    XCTAssertTrue(bench.waitForExistence(timeout: 10))
    bench.tap()
    XCTAssertTrue(app.navigationBars["Exercise Details"].waitForExistence(timeout: 10))
    snapshot("04-Details")
  }
  @MainActor
  func testPickExercise() {
    let app = launch()
    let start = app.buttons["start-workout"]
    XCTAssertTrue(start.waitForExistence(timeout: 25))
    start.tap()
    let add = app.buttons["add-exercise"]
    XCTAssertTrue(add.waitForExistence(timeout: 10))
    add.tap()
    let first = app.buttons["pick-45-bench-back-extension"]
    XCTAssertTrue(first.waitForExistence(timeout: 10))
    first.tap()
    let selected = app.buttons["add-selected"]
    XCTAssertTrue(selected.waitForExistence(timeout: 10))
    selected.tap()
    XCTAssertTrue(app.buttons["Complete set"].firstMatch.waitForExistence(timeout: 10))
    snapshot("05-Session")
    let reps = app.textFields["set-input-reps"].firstMatch
    XCTAssertTrue(reps.waitForExistence(timeout: 10))
    reps.tap()
    reps.typeText("12")
    let done = app.toolbars.buttons["Done"].firstMatch
    if done.exists && done.isHittable { done.tap() }
    let complete = app.buttons["Complete set"].firstMatch
    complete.tap()
    XCTAssertTrue(app.buttons["Undo set"].firstMatch.waitForExistence(timeout: 10))
    snapshot("06-Rest")
    app.buttons["finish-workout"].firstMatch.tap()
    let save = app.buttons["Save Workout"].firstMatch
    XCTAssertTrue(save.waitForExistence(timeout: 10))
    save.tap()
    XCTAssertTrue(start.waitForExistence(timeout: 10))
    app.tabBars.buttons["Progress"].tap()
    XCTAssertTrue(app.navigationBars["Progress"].waitForExistence(timeout: 10))
    snapshot("07-Logged")
  }
  @MainActor
  func testEquipment() {
    let app = launch()
    let settings = app.buttons["open-settings"]
    XCTAssertTrue(settings.waitForExistence(timeout: 25))
    settings.tap()
    let equipment = app.descendants(matching: .any).matching(identifier: "equipment-settings")
      .firstMatch
    XCTAssertTrue(equipment.waitForExistence(timeout: 10))
    snapshot("08-Settings")
    equipment.tap()
    XCTAssertTrue(app.navigationBars["Equipment"].waitForExistence(timeout: 10))
    snapshot("09-Equipment")
  }
  @MainActor
  private func snapshot(_ title: String) {
    let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    capture.name = title
    capture.lifetime = .keepAlways
    add(capture)
  }
}
