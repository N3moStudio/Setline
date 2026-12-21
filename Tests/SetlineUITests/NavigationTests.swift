import XCTest

final class NavigationTests: XCTestCase {
  @MainActor
  func testWorkoutAndProgress() throws {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launch()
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
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launch()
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
  }
  @MainActor
  private func snapshot(_ title: String) {
    let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    capture.name = title
    capture.lifetime = .keepAlways
    add(capture)
  }
}
