import XCTest

final class NavigationTests: XCTestCase {
  @MainActor
  private func launch(onboarding: Bool = false) -> XCUIApplication {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launchEnvironment["SETLINE_TEST_JOURNAL"] = UUID().uuidString
    if onboarding { app.launchEnvironment["SETLINE_ONBOARD"] = "1" }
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
    app.tabBars.buttons["Profile"].tap()
    XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 10))
    snapshot("02-Profile")
    let stats = app.descendants(matching: .any).matching(identifier: "statistics").firstMatch
    XCTAssertTrue(stats.waitForExistence(timeout: 10))
    stats.tap()
    XCTAssertTrue(app.navigationBars["Statistics"].waitForExistence(timeout: 10))
    snapshot("10-Statistics")
    app.tabBars.buttons["Home"].tap()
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
    app.tabBars.buttons["Profile"].tap()
    XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 10))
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
  func testRoutineAndEffort() {
    let app = launch()
    XCTAssertTrue(app.buttons["start-workout"].waitForExistence(timeout: 25))
    app.tabBars.buttons["Routines"].tap()
    let upper = app.buttons["start-Upper Day"]
    XCTAssertTrue(upper.waitForExistence(timeout: 10))
    snapshot("11-Routines")
    upper.tap()
    let effort = app.buttons["Select RPE"].firstMatch
    XCTAssertTrue(effort.waitForExistence(timeout: 12))
    snapshot("12-Upper")
    effort.tap()
    let rating = app.buttons["effort-9.5"]
    XCTAssertTrue(rating.waitForExistence(timeout: 10))
    rating.tap()
    snapshot("13-Effort")
    app.buttons["effort-save"].tap()
    let note = app.buttons["exercise-note"].firstMatch
    XCTAssertTrue(note.waitForExistence(timeout: 10))
    note.tap()
    XCTAssertTrue(
      app.staticTexts["Note type"].firstMatch.waitForExistence(timeout: 3)
        || app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Pinned Exercise Note"))
          .count > 0
        || app.staticTexts["Pinned Exercise Note"].firstMatch.waitForExistence(timeout: 5))
    snapshot("14-Notes")
  }
  @MainActor
  func testSetupAndAppearance() {
    let app = launch(onboarding: true)
    let next = app.buttons["setup-continue"]
    XCTAssertTrue(next.waitForExistence(timeout: 25))
    snapshot("15-Setup")
    next.tap()
    XCTAssertTrue(app.buttons["Back"].waitForExistence(timeout: 10))
    snapshot("16-Photo")
    app.buttons["Back"].tap()
    XCTAssertTrue(app.textFields["profile-name"].waitForExistence(timeout: 10))
    next.tap()
    XCTAssertTrue(app.buttons["Back"].waitForExistence(timeout: 10))
    next.tap()
    XCTAssertTrue(app.buttons["Kilograms (kg)"].firstMatch.waitForExistence(timeout: 10))
    snapshot("17-Units")
    next.tap()
    let porcelain = app.buttons["theme-porcelain"].firstMatch
    XCTAssertTrue(porcelain.waitForExistence(timeout: 10))
    porcelain.tap()
    snapshot("18-Colors")
    next.tap()
    let settings = app.buttons["open-settings"]
    XCTAssertTrue(settings.waitForExistence(timeout: 12))
    snapshot("19-Porcelain")
    settings.tap()
    let appearance = app.descendants(matching: .any).matching(identifier: "appearance").firstMatch
    XCTAssertTrue(appearance.waitForExistence(timeout: 10))
    appearance.tap()
    let increase = app.buttons["appearance.increase"].firstMatch
    XCTAssertTrue(increase.waitForExistence(timeout: 10))
    snapshot("20-Appearance")
    increase.tap()
    let reset = app.buttons["appearance.resetScale"].firstMatch
    XCTAssertTrue(reset.waitForExistence(timeout: 10))
    reset.tap()
    XCTAssertTrue(app.staticTexts["Standard"].firstMatch.waitForExistence(timeout: 10))
    app.terminate()
    app.launch()
    XCTAssertTrue(settings.waitForExistence(timeout: 25))
    settings.tap()
    XCTAssertTrue(appearance.waitForExistence(timeout: 10))
    appearance.tap()
    XCTAssertTrue(app.staticTexts["Standard"].firstMatch.waitForExistence(timeout: 10))
  }
  @MainActor
  func testImportMenu() {
    let app = launch()
    XCTAssertTrue(app.buttons["start-workout"].waitForExistence(timeout: 25))
    app.tabBars.buttons["Profile"].tap()
    let transfer = app.descendants(matching: .any).matching(identifier: "profile-transfer")
      .firstMatch
    XCTAssertTrue(transfer.waitForExistence(timeout: 10))
    transfer.tap()
    XCTAssertTrue(app.navigationBars["Import & Export"].waitForExistence(timeout: 10))
    snapshot("21-Transfer")
  }
  @MainActor
  private func snapshot(_ title: String) {
    let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    capture.name = title
    capture.lifetime = .keepAlways
    add(capture)
  }
}
