import XCTest

final class NavigationTests: XCTestCase {
  @MainActor
  private func launch(onboarding: Bool = false, importing: String? = nil, photo: Bool = false)
    -> XCUIApplication
  {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launchEnvironment["SETLINE_TEST_JOURNAL"] = UUID().uuidString
    if photo { app.launchEnvironment["SETLINE_TEST_PHOTO"] = "1" }
    if onboarding { app.launchEnvironment["SETLINE_ONBOARD"] = "1" }
    if let importing { app.launchEnvironment["SETLINE_TEST_IMPORT"] = importing }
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
    let records = app.descendants(matching: .any).matching(identifier: "Personal records")
      .firstMatch
    let origin = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.76))
    let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.40))
    origin.press(forDuration: 0.08, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.45)
    XCTAssertTrue(records.waitForExistence(timeout: 10))
    snapshot("41-AdvancedStats")
    app.tabBars.buttons["Home"].tap()
    app.buttons["exercises"].tap()
    let search = app.searchFields.firstMatch
    XCTAssertTrue(search.waitForExistence(timeout: 10))
    XCTAssertTrue(app.buttons["pick-45-bench-back-extension"].waitForExistence(timeout: 10))
    snapshot("03-Exercises")
    search.tap()
    search.typeText("bench press")
    let bench = app.buttons["pick-flat-barbell-bench-press"]
    XCTAssertTrue(bench.waitForExistence(timeout: 10))
    XCTAssertTrue(bench.isHittable)
    snapshot("55-BenchSearch")
    bench.tap()
    XCTAssertTrue(app.navigationBars["Exercise Details"].waitForExistence(timeout: 10))
    let picture = app.buttons["Enlarge exercise picture"].firstMatch
    XCTAssertTrue(picture.waitForExistence(timeout: 8))
    snapshot("04-Details")
    picture.tap()
    let viewer = app.navigationBars["Flat Barbell Bench Press"].firstMatch
    XCTAssertTrue(viewer.waitForExistence(timeout: 8))
    snapshot("45-ExercisePicture")
    viewer.buttons["Close"].firstMatch.tap()
    let play = app.buttons["play-form"].firstMatch
    XCTAssertTrue(play.waitForExistence(timeout: 8))
    play.tap()
    let half = app.buttons["form-slow"].firstMatch
    XCTAssertTrue(half.waitForExistence(timeout: 8))
    let ready = XCTNSPredicateExpectation(
      predicate: NSPredicate(format: "enabled == true"), object: half)
    XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
    half.tap()
    XCTAssertTrue(half.isSelected)
    snapshot("40-FormVideo")
    app.buttons["close-form"].firstMatch.tap()
    XCTAssertTrue(app.navigationBars["Exercise Details"].waitForExistence(timeout: 10))
    app.buttons["edit-exercise"].firstMatch.tap()
    let photo = app.descendants(matching: .any).matching(identifier: "exercise-photo").firstMatch
    XCTAssertTrue(photo.waitForExistence(timeout: 10))
    snapshot("36-PhotoPicker")
  }
  @MainActor
  func testLogMultipleMeasurements() {
    let app = launch()
    XCTAssertTrue(app.tabBars.buttons["Profile"].waitForExistence(timeout: 25))
    app.tabBars.buttons["Profile"].tap()
    let measures = app.descendants(matching: .any).matching(identifier: "measures-dashboard")
      .firstMatch
    XCTAssertTrue(measures.waitForExistence(timeout: 12))
    measures.tap()
    let add = app.buttons["add-measurements"].firstMatch
    XCTAssertTrue(add.waitForExistence(timeout: 10))
    add.tap()
    let save = app.buttons["save-measurements"].firstMatch
    XCTAssertTrue(save.waitForExistence(timeout: 10))
    snapshot("65-LogMeasurements")
    save.tap()
    let ok = app.alerts.buttons["OK"].firstMatch
    XCTAssertTrue(ok.waitForExistence(timeout: 10))
    ok.tap()
    for (kind, value) in [("Body Weight", "165"), ("Waist", "32")] {
      let field = app.textFields["measurement-" + kind].firstMatch
      XCTAssertTrue(field.waitForExistence(timeout: 10))
      field.tap()
      field.typeText(value)
    }
    save.tap()
    let waist = app.buttons["trend-Waist"].firstMatch
    XCTAssertTrue(waist.waitForExistence(timeout: 12))
    waist.tap()
    XCTAssertTrue(app.staticTexts["Waist History"].firstMatch.waitForExistence(timeout: 10))
    snapshot("66-Measurements")
  }

  @MainActor
  func testExerciseFiltersDetailsAndAdd() {
    let app = launch(
      importing: """
        Date,Time,Duration minutes,Workout,Exercise,Weight,Unit,Reps,RPE,Pinned note,Exercise note,Workout note
        2026-01-12,16:45,38,Pull Day,Wide-Grip Cable Lat Pulldown,85,lb,10,7,Control the return.,Steady pace.,Evening session
        2026-03-14,18:30,48,Upper Day,Wide-Grip Cable Lat Pulldown,95,lb,10,8,Control the return.,,
        2026-03-14,18:30,48,Upper Day,Wide-Grip Cable Lat Pulldown,105,lb,8,9,,Last rep was slow.,
        """)
    func tap(_ id: String) {
      let target = app.buttons[id].firstMatch
      XCTAssertTrue(target.waitForExistence(timeout: 15), id)
      target.tap()
    }
    XCTAssertTrue(app.buttons["start-workout"].waitForExistence(timeout: 25))
    tap("start-workout")
    tap("add-exercise")
    tap("filter-Equipment")
    tap("choice-Cable")
    tap("choice-Dumbbells")
    XCTAssertTrue(app.buttons["choice-Cable"].firstMatch.isSelected)
    snapshot("67-EquipmentFilters")
    tap("show-results")
    tap("filter-Muscles")
    tap("choice-Lats")
    tap("choice-Abs")
    XCTAssertTrue(app.buttons["choice-Lats"].firstMatch.isSelected)
    snapshot("68-MuscleFilters")
    tap("show-results")
    let info = "info-wide-grip-cable-lat-pulldown"
    XCTAssertTrue(app.buttons[info].firstMatch.waitForExistence(timeout: 10))
    snapshot("69-RecentExercises")
    tap(info)
    XCTAssertTrue(app.buttons["tab-Summary"].firstMatch.waitForExistence(timeout: 10))
    snapshot("70-ExerciseSummary")
    app.swipeUp(velocity: .slow)
    snapshot("71-ExerciseRecords")
    tap("tab-History")
    XCTAssertTrue(app.buttons["tab-History"].firstMatch.isSelected)
    let note = app.descendants(matching: .any).matching(
      NSPredicate(format: "label CONTAINS %@", "Last rep was slow.")
    ).firstMatch
    XCTAssertTrue(note.waitForExistence(timeout: 10))
    // Page selection updates before the interactive page controller finishes moving.
    RunLoop.current.run(until: Date().addingTimeInterval(0.55))
    snapshot("72-ExerciseHistory")
    tap("tab-How To")
    XCTAssertTrue(app.buttons["tab-How To"].firstMatch.isSelected)
    RunLoop.current.run(until: Date().addingTimeInterval(0.55))
    snapshot("73-ExerciseGuide")
    tap("add-from-details")
    XCTAssertTrue(app.buttons["exercise-rest"].firstMatch.waitForExistence(timeout: 15))
    XCTAssertTrue(app.buttons["Complete set"].firstMatch.exists)
  }

  @MainActor
  func testPickExercise() {
    let app = launch()
    let start = app.buttons["start-workout"]
    XCTAssertTrue(start.waitForExistence(timeout: 25))
    start.tap()
    let add = app.buttons["add-exercise"]
    XCTAssertTrue(add.waitForExistence(timeout: 10))
    XCTAssertFalse(app.buttons["finish-workout"].firstMatch.isEnabled)
    add.tap()
    let first = app.buttons["pick-45-bench-back-extension"]
    XCTAssertTrue(first.waitForExistence(timeout: 10))
    first.tap()
    let selected = app.buttons["add-selected"]
    XCTAssertTrue(selected.waitForExistence(timeout: 10))
    selected.tap()
    XCTAssertTrue(app.buttons["Complete set"].firstMatch.waitForExistence(timeout: 10))
    snapshot("05-Session")
    let rest = app.buttons["exercise-rest"].firstMatch
    XCTAssertTrue(rest.label.contains("Off"))
    rest.tap()
    let options = app.buttons["rest-picker-options"].firstMatch
    XCTAssertTrue(options.waitForExistence(timeout: 12))
    XCTAssertTrue(app.pickerWheels.firstMatch.waitForExistence(timeout: 8))
    snapshot("90-RestWheel")
    options.tap()
    let twoMinutes = app.buttons["rest-choice-120"].firstMatch
    XCTAssertTrue(twoMinutes.waitForExistence(timeout: 10))
    twoMinutes.tap()
    XCTAssertTrue(twoMinutes.isSelected)
    snapshot("91-RestOptions")
    app.buttons["rest-options-close"].firstMatch.tap()
    XCTAssertTrue(app.buttons["save-exercise-rest"].firstMatch.waitForExistence(timeout: 10))
    snapshot("50-ExerciseRest")
    app.buttons["save-exercise-rest"].firstMatch.tap()
    XCTAssertTrue(rest.waitForExistence(timeout: 10))
    XCTAssertTrue(rest.label.contains("2:00"))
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
    let muscles = app.buttons["show-muscles"].firstMatch
    XCTAssertTrue(muscles.waitForExistence(timeout: 10))
    muscles.tap()
    XCTAssertTrue(app.navigationBars["Muscles Worked"].waitForExistence(timeout: 10))
    snapshot("29-Anatomy")
    let back = app.buttons["enlarge-Back"].firstMatch
    XCTAssertTrue(back.waitForExistence(timeout: 10))
    back.tap()
    let zoom = app.buttons["anatomy-zoom"].firstMatch
    XCTAssertTrue(zoom.waitForExistence(timeout: 10))
    snapshot("34-Back")
    zoom.tap()
    snapshot("35-Zoom")
    app.buttons["anatomy-done"].firstMatch.tap()
    XCTAssertTrue(back.waitForExistence(timeout: 10))
    app.buttons["Close"].firstMatch.tap()
    let addSet = app.buttons["Add Set"].firstMatch
    XCTAssertTrue(addSet.waitForExistence(timeout: 10))
    addSet.tap()
    let finish = app.buttons["finish-workout"].firstMatch
    finish.tap()
    let save = app.alerts.buttons["Save Workout"].firstMatch
    XCTAssertTrue(save.waitForExistence(timeout: 10))
    XCTAssertTrue(
      app.alerts.staticTexts.matching(
        NSPredicate(format: "label CONTAINS %@", "1 unfinished set")
      ).firstMatch.exists)
    snapshot("46-FinishWorkout")
    app.alerts.buttons["Cancel"].firstMatch.tap()
    XCTAssertTrue(app.buttons["Undo set"].firstMatch.waitForExistence(timeout: 10))
    XCTAssertTrue(app.buttons["Complete set"].firstMatch.exists)
    finish.tap()
    XCTAssertTrue(save.waitForExistence(timeout: 10))
    save.tap()
    XCTAssertTrue(start.waitForExistence(timeout: 10))
    app.tabBars.buttons["Profile"].tap()
    XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 10))
    snapshot("07-Logged")
  }
  @MainActor
  func testReplaceExerciseAndUpdateRoutine() {
    let app = launch()
    XCTAssertTrue(app.buttons["start-workout"].waitForExistence(timeout: 25))
    app.tabBars.buttons["Routines"].tap()
    let start = app.buttons["start-Upper Day"].firstMatch
    XCTAssertTrue(start.waitForExistence(timeout: 10))
    start.tap()
    let menu = app.buttons["exercise-options"].firstMatch
    XCTAssertTrue(menu.waitForExistence(timeout: 10))
    menu.tap()
    let replace = app.buttons["Replace Exercise"].firstMatch
    XCTAssertTrue(replace.waitForExistence(timeout: 10))
    snapshot("51-ReplaceMenu")
    replace.tap()
    let backExtension = app.buttons["pick-45-bench-back-extension"].firstMatch
    XCTAssertTrue(backExtension.waitForExistence(timeout: 10))
    backExtension.tap()
    let accept = app.buttons["add-selected"].firstMatch
    XCTAssertTrue(accept.waitForExistence(timeout: 8))
    snapshot("52-ReplaceExercise")
    accept.tap()
    let exercise = app.buttons["45° Bench Back Extension"].firstMatch
    XCTAssertTrue(exercise.waitForExistence(timeout: 10))
    let reps = app.textFields["set-input-reps"].firstMatch
    reps.tap()
    reps.typeText("5")
    let done = app.toolbars.buttons["Done"].firstMatch
    if done.exists && done.isHittable { done.tap() }
    app.buttons["Complete set"].firstMatch.tap()
    XCTAssertTrue(app.buttons["Undo set"].firstMatch.waitForExistence(timeout: 10))
    XCTAssertFalse(app.buttons["Skip"].exists)
    app.buttons["finish-workout"].firstMatch.tap()
    let update = app.alerts.buttons["Update Routine & Save"].firstMatch
    XCTAssertTrue(update.waitForExistence(timeout: 10))
    XCTAssertTrue(app.alerts.buttons["Keep Routine & Save"].firstMatch.exists)
    XCTAssertTrue(app.alerts.buttons["Cancel"].firstMatch.exists)
    snapshot("53-UpdateRoutine")
    update.tap()
    XCTAssertTrue(start.waitForExistence(timeout: 10))
    start.tap()
    XCTAssertTrue(exercise.waitForExistence(timeout: 10))
    XCTAssertEqual(app.textFields["set-input-reps"].firstMatch.value as? String, "5")
    snapshot("54-UpdatedRoutine")
  }
  @MainActor
  func testLongNamesAndMultipleWorkoutsOnTheSameDay() {
    let format = DateFormatter()
    format.locale = Locale(identifier: "en_US_POSIX")
    format.dateFormat = "yyyy-MM-dd"
    let day = format.string(from: .now)
    let longName = "Upper Body Strength and Hypertrophy with Extra Chest and Shoulder Accessories"
    let app = launch(
      importing: """
        Date,Time,Duration minutes,Workout,Exercise,Weight,Unit,Reps,RPE
        \(day),09:30,38,Quick Workout,Flat Barbell Bench Press,115,lb,5,7.5
        \(day),14:30,46,\(longName),Chest-Supported Dumbbell Row,30,lb,10,8
        """)
    XCTAssertTrue(app.buttons["start-workout"].waitForExistence(timeout: 25))
    app.tabBars.buttons["Profile"].tap()
    let saved = app.descendants(matching: .any).matching(identifier: "session-" + longName)
      .firstMatch
    XCTAssertTrue(saved.waitForExistence(timeout: 10))
    snapshot("56-ProfileNames")
    let calendar = app.descendants(matching: .any).matching(identifier: "calendar-dashboard")
      .firstMatch
    XCTAssertTrue(calendar.waitForExistence(timeout: 10))
    calendar.tap()
    XCTAssertTrue(app.navigationBars["Calendar"].waitForExistence(timeout: 10))
    XCTAssertTrue(saved.waitForExistence(timeout: 10))
    XCTAssertTrue(
      app.descendants(matching: .any).matching(identifier: "session-Quick Workout").firstMatch
        .exists)
    snapshot("57-CalendarNames")
    saved.tap()
    XCTAssertTrue(app.buttons["rename-workout"].firstMatch.waitForExistence(timeout: 10))
    XCTAssertTrue(app.staticTexts[longName].firstMatch.exists)
  }
  @MainActor
  func testDeleteOneOfTwoMatchingWorkouts() {
    let app = launch(
      importing: """
        Date,Time,Duration minutes,Workout,Exercise,Weight,Unit,Reps,RPE
        2026-03-14,18:30,48,Full Body A,Flat Barbell Bench Press,115,lb,5,7.5
        2026-03-13,18:30,38,Full Body A,Chest-Supported Dumbbell Row,30,lb,10,8
        """)
    XCTAssertTrue(app.buttons["start-workout"].waitForExistence(timeout: 25))
    app.tabBars.buttons["Profile"].tap()
    let workouts = app.descendants(matching: .any).matching(identifier: "session-Full Body A")
    XCTAssertTrue(workouts.firstMatch.waitForExistence(timeout: 10))
    XCTAssertEqual(workouts.count, 2)
    workouts.firstMatch.tap()
    let trash = app.buttons["delete-workout"].firstMatch
    XCTAssertTrue(trash.waitForExistence(timeout: 10))
    XCTAssertTrue(app.staticTexts["Flat Barbell Bench Press"].firstMatch.exists)
    trash.tap()
    let confirm = app.alerts.buttons["Delete Workout"].firstMatch
    XCTAssertTrue(confirm.waitForExistence(timeout: 8))
    snapshot("47-DeleteWorkout")
    app.alerts.buttons["Cancel"].firstMatch.tap()
    XCTAssertTrue(trash.waitForExistence(timeout: 8))
    trash.tap()
    XCTAssertTrue(confirm.waitForExistence(timeout: 8))
    confirm.tap()
    XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 10))
    XCTAssertTrue(workouts.firstMatch.waitForExistence(timeout: 10))
    XCTAssertEqual(workouts.count, 1)
    snapshot("48-AfterDelete")
    app.terminate()
    app.launchEnvironment["SETLINE_TEST_IMPORT"] = nil
    app.launch()
    XCTAssertTrue(app.buttons["start-workout"].waitForExistence(timeout: 25))
    app.tabBars.buttons["Profile"].tap()
    XCTAssertTrue(workouts.firstMatch.waitForExistence(timeout: 10))
    XCTAssertEqual(workouts.count, 1)
    workouts.firstMatch.tap()
    XCTAssertTrue(
      app.staticTexts["Chest-Supported Dumbbell Row"].firstMatch.waitForExistence(timeout: 10))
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
  func testWorkoutSettingsAndLiveActivityPreference() {
    let app = launch()
    let settings = app.buttons["open-settings"].firstMatch
    XCTAssertTrue(settings.waitForExistence(timeout: 25))
    settings.tap()
    for (id, title, shot) in [
      ("notifications", "Notifications", "79-Notifications"),
      ("workouts", "Workouts", "80-WorkoutSettings"),
      ("timers", "Timers", "81-TimerSettings"),
      ("units", "Units", "82-UnitSettings"),
    ] {
      let row = app.descendants(matching: .any).matching(identifier: id + "-settings").firstMatch
      XCTAssertTrue(row.waitForExistence(timeout: 8))
      if !row.isHittable { app.swipeUp() }
      row.tap()
      let nav = app.navigationBars[title]
      XCTAssertTrue(nav.waitForExistence(timeout: 8))
      snapshot(shot)
      if id == "notifications" {
        let live = app.switches["live-activities"].firstMatch
        XCTAssertTrue(live.waitForExistence(timeout: 5))
        XCTAssertEqual(live.value as? String, "1")
        live.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertEqual(live.value as? String, "0")
      }
      nav.buttons.firstMatch.tap()
    }
    app.terminate()
    app.launch()
    XCTAssertTrue(settings.waitForExistence(timeout: 25))
    settings.tap()
    let row = app.descendants(matching: .any).matching(identifier: "notifications-settings")
      .firstMatch
    XCTAssertTrue(row.waitForExistence(timeout: 8))
    row.tap()
    let live = app.switches["live-activities"].firstMatch
    XCTAssertTrue(live.waitForExistence(timeout: 8))
    XCTAssertEqual(live.value as? String, "0")
  }
  @MainActor
  func testRoutineDetailsAndChart() {
    let app = launch(
      importing: """
        Date,Workout,Exercise,Weight,Unit,Reps
        2025-02-04,Other day,Bench Press,115,lb,6
        """)
    XCTAssertTrue(app.buttons["start-workout"].waitForExistence(timeout: 25))
    app.tabBars.buttons["Routines"].tap()
    let title = app.buttons["edit-routine-Upper Day"].firstMatch
    XCTAssertTrue(title.waitForExistence(timeout: 10))
    title.tap()
    XCTAssertTrue(app.navigationBars["Routine"].waitForExistence(timeout: 10))
    XCTAssertTrue(app.staticTexts["No data yet"].firstMatch.waitForExistence(timeout: 8))
    XCTAssertTrue(app.buttons["detail-edit"].exists)
    snapshot("92-Routine")
    for name in ["Reps", "Duration", "Volume"] {
      let metric = app.buttons["detail-metric-" + name].firstMatch
      XCTAssertTrue(metric.waitForExistence(timeout: 8))
      metric.tap()
      XCTAssertTrue(metric.isSelected)
    }
    let start = app.buttons["detail-start"].firstMatch
    start.tap()
    let check = app.buttons["Complete set"].firstMatch
    XCTAssertTrue(check.waitForExistence(timeout: 12))
    XCTAssertTrue(check.isEnabled)
    check.tap()
    XCTAssertTrue(app.buttons["Undo set"].firstMatch.waitForExistence(timeout: 10))
    app.buttons["finish-workout"].firstMatch.tap()
    let save = app.alerts.buttons["Save Workout"].firstMatch
    XCTAssertTrue(save.waitForExistence(timeout: 10))
    save.tap()
    XCTAssertTrue(start.waitForExistence(timeout: 12))
    XCTAssertTrue(app.staticTexts["690 lb"].firstMatch.waitForExistence(timeout: 10))
    XCTAssertFalse(app.staticTexts["No data yet"].exists)
    let reps = app.buttons["detail-metric-Reps"].firstMatch
    reps.tap()
    XCTAssertTrue(app.staticTexts["6 reps"].firstMatch.waitForExistence(timeout: 10))
    snapshot("93-RoutineProgress")
  }

  @MainActor
  func testRoutineTransfers() {
    let app = launch()
    XCTAssertTrue(app.buttons["start-workout"].waitForExistence(timeout: 25))
    app.tabBars.buttons["Routines"].tap()
    let transfer = app.descendants(matching: .any).matching(identifier: "routine-transfer")
      .firstMatch
    XCTAssertTrue(transfer.waitForExistence(timeout: 10))
    transfer.tap()
    XCTAssertTrue(app.buttons["import-file"].firstMatch.waitForExistence(timeout: 10))
    XCTAssertTrue(app.buttons["save-setline"].firstMatch.isEnabled)
    XCTAssertFalse(app.buttons["paste-workout-history"].exists)
    snapshot("76-RoutineTransfer")
    app.navigationBars["Import & Export Routines"].buttons.firstMatch.tap()
    let title = app.buttons["edit-routine-Upper Day"].firstMatch
    XCTAssertTrue(title.waitForExistence(timeout: 10))
    title.press(forDuration: 1.1)
    let export = app.buttons["Export"].firstMatch
    XCTAssertTrue(export.waitForExistence(timeout: 8))
    export.tap()
    XCTAssertTrue(app.navigationBars["Export Routine"].waitForExistence(timeout: 10))
    XCTAssertTrue(app.buttons["save-setline"].firstMatch.isEnabled)
    XCTAssertFalse(app.buttons["import-file"].exists)
    snapshot("77-ExportRoutine")
  }
  @MainActor
  func testRoutineAndEffort() {
    let app = launch()
    XCTAssertTrue(app.buttons["start-workout"].waitForExistence(timeout: 25))
    app.tabBars.buttons["Routines"].tap()
    let upper = app.buttons["start-Upper Day"]
    XCTAssertTrue(upper.waitForExistence(timeout: 10))
    snapshot("11-Routines")
    let expand = app.buttons["expand-Upper Day"].firstMatch
    expand.tap()
    XCTAssertTrue(app.staticTexts["Standing Dumbbell Shoulder Press"].waitForExistence(timeout: 5))
    expand.tap()
    XCTAssertFalse(app.buttons["options-Upper Day"].exists)
    app.buttons["edit-routine-Upper Day"].firstMatch.press(forDuration: 1.1)
    for action in ["Edit", "Duplicate", "Export", "Delete"] {
      XCTAssertTrue(app.buttons[action].firstMatch.waitForExistence(timeout: 8), action)
    }
    snapshot("75-RoutineMenu")
    app.buttons["Delete"].firstMatch.tap()
    let alert = app.alerts.firstMatch
    XCTAssertTrue(alert.waitForExistence(timeout: 8))
    XCTAssertTrue(alert.buttons["Delete Routine"].exists)
    snapshot("42-DeleteRoutine")
    alert.buttons["Cancel"].tap()
    XCTAssertTrue(upper.exists)
    upper.tap()
    let effort = app.buttons["Select RPE"].firstMatch
    XCTAssertTrue(effort.waitForExistence(timeout: 12))
    snapshot("12-Upper")
    effort.tap()
    let slider = app.sliders["effort-slider"].firstMatch
    XCTAssertTrue(slider.waitForExistence(timeout: 10))
    XCTAssertFalse(app.buttons["effort-9.5"].exists)
    slider.adjust(toNormalizedSliderPosition: 0.84)
    let displayed = app.staticTexts["effort-value"].firstMatch
    XCTAssertTrue(displayed.waitForExistence(timeout: 10))
    XCTAssertNotEqual(displayed.label, "—")
    snapshot("13-Effort")
    app.buttons["effort-save"].tap()
    XCTAssertTrue(effort.waitForExistence(timeout: 10))
    XCTAssertNotEqual(effort.value as? String, "Not set")
    effort.tap()
    XCTAssertTrue(app.buttons["effort-clear"].waitForExistence(timeout: 10))
    app.buttons["effort-clear"].tap()
    XCTAssertTrue(effort.waitForExistence(timeout: 10))
    XCTAssertEqual(effort.value as? String, "Not set")
    let note = app.buttons["exercise-note"].firstMatch
    XCTAssertTrue(note.waitForExistence(timeout: 10))
    note.tap()
    let pin = app.buttons["choose-pinned"].firstMatch
    XCTAssertTrue(pin.waitForExistence(timeout: 10))
    snapshot("14-Notes")
    pin.tap()
    let pinned = app.descendants(matching: .any).matching(identifier: "note-box-pinned").firstMatch
    XCTAssertTrue(pinned.waitForExistence(timeout: 10))
    pinned.tap()
    pinned.typeText("Keep shoulder blades together.")
    let keyboardDone = app.toolbars.buttons["Done"].firstMatch
    if keyboardDone.exists && keyboardDone.isHittable { keyboardDone.tap() }
    note.tap()
    let local = app.buttons["choose-workout"].firstMatch
    XCTAssertTrue(local.waitForExistence(timeout: 10))
    local.tap()
    let box = app.descendants(matching: .any).matching(identifier: "note-box-workout").firstMatch
    XCTAssertTrue(box.waitForExistence(timeout: 10))
    box.tap()
    box.typeText("Last set felt smooth.")
    if keyboardDone.exists && keyboardDone.isHittable { keyboardDone.tap() }
    XCTAssertTrue(pinned.exists && box.exists)
    snapshot("28-Inline")
    let workoutNote = app.buttons["edit-workout-note"].firstMatch
    workoutNote.tap()
    let overall = app.descendants(matching: .any).matching(identifier: "workout-note").firstMatch
    XCTAssertTrue(overall.waitForExistence(timeout: 10))
    overall.typeText("Morning training.")
    if keyboardDone.exists && keyboardDone.isHittable { keyboardDone.tap() }
    XCTAssertEqual(overall.value as? String, "Morning training.")
    XCTAssertEqual(pinned.value as? String, "Keep shoulder blades together.")
    XCTAssertEqual(box.value as? String, "Last set felt smooth.")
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
    app.swipeRight()
    XCTAssertTrue(app.textFields["profile-name"].waitForExistence(timeout: 10))
    next.tap()
    XCTAssertTrue(app.buttons["Back"].waitForExistence(timeout: 10))
    app.buttons["Back"].tap()
    XCTAssertTrue(app.textFields["profile-name"].waitForExistence(timeout: 10))
    next.tap()
    XCTAssertTrue(app.buttons["Back"].waitForExistence(timeout: 10))
    next.tap()
    XCTAssertTrue(app.buttons["Kilograms (kg)"].firstMatch.waitForExistence(timeout: 10))
    snapshot("17-Units")
    let kilograms = app.buttons["Kilograms (kg)"].firstMatch
    kilograms.tap()
    next.tap()
    let porcelain = app.buttons["theme-porcelain"].firstMatch
    XCTAssertTrue(porcelain.waitForExistence(timeout: 10))
    XCTAssertTrue(app.buttons["theme-setline"].firstMatch.isSelected)
    snapshot("37-Original")
    porcelain.tap()
    XCTAssertTrue(porcelain.isSelected)
    snapshot("18-Colors")
    app.swipeRight()
    XCTAssertTrue(kilograms.waitForExistence(timeout: 10))
    XCTAssertTrue(kilograms.isSelected)
    next.tap()
    XCTAssertTrue(porcelain.waitForExistence(timeout: 10))
    XCTAssertTrue(porcelain.isSelected)
    next.tap()
    let skip = app.buttons["setup-skip-notifications"].firstMatch
    XCTAssertTrue(skip.waitForExistence(timeout: 10))
    snapshot("78-WorkoutAlerts")
    app.swipeRight()
    XCTAssertTrue(porcelain.waitForExistence(timeout: 10))
    XCTAssertTrue(porcelain.isSelected)
    next.tap()
    XCTAssertTrue(skip.waitForExistence(timeout: 10))
    skip.tap()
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
    XCTAssertTrue(app.staticTexts["Ultra compact"].firstMatch.waitForExistence(timeout: 10))
    XCTAssertFalse(reset.exists)
    app.terminate()
    app.launch()
    XCTAssertTrue(settings.waitForExistence(timeout: 25))
    settings.tap()
    XCTAssertTrue(appearance.waitForExistence(timeout: 10))
    appearance.tap()
    XCTAssertTrue(app.staticTexts["Ultra compact"].firstMatch.waitForExistence(timeout: 10))
    XCTAssertFalse(app.buttons["appearance.themes"].exists)
    XCTAssertFalse(app.staticTexts["Upper Day"].exists)
    XCTAssertTrue(app.buttons["appearance.theme.porcelain"].firstMatch.isSelected)
    let original = app.buttons["appearance.theme.setline"].firstMatch
    XCTAssertTrue(original.waitForExistence(timeout: 10))
    original.tap()
    XCTAssertTrue(original.isSelected)
    snapshot("58-ThemeCards")
  }
  @MainActor
  func testSystemToLightWithSettingsOpen() {
    let app = launch()
    let settings = app.buttons["open-settings"].firstMatch
    XCTAssertTrue(settings.waitForExistence(timeout: 25))
    settings.tap()
    let appearance = app.descendants(matching: .any).matching(identifier: "appearance").firstMatch
    XCTAssertTrue(appearance.waitForExistence(timeout: 10))
    appearance.tap()
    let display = app.descendants(matching: .any).matching(identifier: "display-mode").firstMatch
    XCTAssertTrue(display.waitForExistence(timeout: 10))
    snapshot("59-AppearanceDark")
    for mode in ["System", "Light"] {
      display.tap()
      let choice = app.buttons[mode].firstMatch
      XCTAssertTrue(choice.waitForExistence(timeout: 8))
      choice.tap()
      XCTAssertTrue(display.waitForExistence(timeout: 8))
    }
    snapshot("60-AppearanceLight")
    app.navigationBars["Appearance"].buttons.element(boundBy: 0).tap()
    XCTAssertTrue(appearance.waitForExistence(timeout: 8))
    snapshot("61-SettingsLight")
    app.buttons["Close"].firstMatch.tap()
    XCTAssertTrue(settings.waitForExistence(timeout: 8))
    snapshot("62-HomeLight")
    app.tabBars.buttons["Profile"].tap()
    XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 8))
    snapshot("63-ProfileLight")
    app.terminate()
    app.launch()
    XCTAssertTrue(settings.waitForExistence(timeout: 25))
    snapshot("64-RelaunchLight")
  }
  @MainActor
  func testAdjustProfilePhoto() {
    let app = launch(photo: true)
    let reset = app.buttons["avatar-reset"].firstMatch
    let slider = app.sliders["avatar-zoom"].firstMatch
    for pass in 0...1 {
      XCTAssertTrue(app.buttons["start-workout"].waitForExistence(timeout: 25))
      app.tabBars.buttons["Profile"].tap()
      let edit = app.buttons["edit-profile"].firstMatch
      XCTAssertTrue(edit.waitForExistence(timeout: 10))
      edit.tap()
      let adjust = app.buttons["adjust-avatar"].firstMatch
      XCTAssertTrue(adjust.waitForExistence(timeout: 10))
      adjust.tap()
      XCTAssertTrue(slider.waitForExistence(timeout: 10))
      if pass == 0 {
        XCTAssertFalse(reset.isEnabled)
        slider.adjust(toNormalizedSliderPosition: 0.32)
        let preview = app.descendants(matching: .any).matching(identifier: "avatar-preview")
          .firstMatch
        XCTAssertTrue(preview.waitForExistence(timeout: 10))
        let from = preview.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        from.press(forDuration: 0.1, thenDragTo: from.withOffset(CGVector(dx: 45, dy: -40)))
        XCTAssertTrue(reset.isEnabled)
        snapshot("43-PhotoCrop")
        app.buttons["avatar-done"].firstMatch.tap()
        let save = app.buttons["save-profile"].firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        save.tap()
        XCTAssertTrue(edit.waitForExistence(timeout: 10))
        snapshot("44-CroppedProfile")
        app.terminate()
        app.launch()
      } else {
        XCTAssertTrue(reset.isEnabled)
        reset.tap()
        XCTAssertFalse(reset.isEnabled)
        app.buttons["Cancel"].firstMatch.tap()
        XCTAssertTrue(adjust.waitForExistence(timeout: 10))
        adjust.tap()
        XCTAssertTrue(reset.waitForExistence(timeout: 10))
        XCTAssertTrue(reset.isEnabled)
      }
    }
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
    app.buttons["paste-workout-history"].firstMatch.tap()
    let input = app.textViews.firstMatch
    XCTAssertTrue(input.waitForExistence(timeout: 10))
    snapshot("30-Paste")
    input.tap()
    input.typeText(
      """
      Date,Workout,Exercise,Weight,Unit,Reps,Workout note,Exercise note,Pinned note
      2025-02-04,Upper Day,Bench Press,115,lb,6,Early start,Smooth,Pause
      2025-02-08,Lower Day,Squat,135,lb,8,Quiet gym,Felt good,Brace
      """)
    app.buttons["review-history"].firstMatch.tap()
    XCTAssertTrue(app.navigationBars["Review Import"].waitForExistence(timeout: 12))
    let lower = app.buttons["select-history-Lower Day"].firstMatch
    XCTAssertTrue(lower.waitForExistence(timeout: 10))
    lower.tap()
    let details = app.buttons["history-details-Upper Day"].firstMatch
    XCTAssertTrue(details.waitForExistence(timeout: 10))
    details.tap()
    XCTAssertTrue(app.buttons["save-dates"].firstMatch.waitForExistence(timeout: 10))
    snapshot("31-Dates")
    app.buttons["save-dates"].firstMatch.tap()
    let apply = app.buttons["apply-import"].firstMatch
    XCTAssertTrue(apply.waitForExistence(timeout: 10))
    snapshot("32-Review")
    apply.tap()
    let ok = app.alerts.buttons["OK"].firstMatch
    XCTAssertTrue(ok.waitForExistence(timeout: 10))
    ok.tap()
    app.navigationBars["Import & Export"].buttons.firstMatch.tap()
    let saved = app.descendants(matching: .any).matching(identifier: "session-Upper Day").firstMatch
    XCTAssertTrue(saved.waitForExistence(timeout: 10))
    XCTAssertFalse(
      app.descendants(matching: .any).matching(identifier: "session-Lower Day").firstMatch.exists)
    saved.tap()
    XCTAssertTrue(app.navigationBars["Upper Day"].waitForExistence(timeout: 10))
    snapshot("33-History")
  }
  @MainActor
  func testDifferentLoadsAndMultiplePins() {
    let app = launch(
      importing: """
        Date,Time,Duration minutes,Workout,Exercise,Weight,Unit,Reps,RPE,Pinned note,Exercise note,Workout note
        2026-03-14,18:30,48,Upper Day,Flat Barbell Bench Press,115,lb,10,7,Pause at the bottom.,,Evening session
        2026-03-14,18:30,48,Upper Day,Flat Barbell Bench Press,125,lb,8,8,Keep feet planted.,,
        2026-03-14,18:30,48,Upper Day,Flat Barbell Bench Press,135,lb,6,9.5,,Last rep was slow.,
        2026-03-14,18:30,48,Upper Day,Chest-Supported Dumbbell Row,35,lb,12,7,,,
        2026-03-14,18:30,48,Upper Day,Chest-Supported Dumbbell Row,40,lb,10,8,,,
        2026-03-14,18:30,48,Upper Day,Chest-Supported Dumbbell Row,45,lb,8,8.5,,,
        """)
    XCTAssertTrue(app.buttons["start-workout"].waitForExistence(timeout: 25))
    app.tabBars.buttons["Profile"].tap()
    let saved = app.descendants(matching: .any).matching(identifier: "session-Upper Day").firstMatch
    XCTAssertTrue(saved.waitForExistence(timeout: 10))
    saved.tap()
    XCTAssertTrue(app.navigationBars["Upper Day"].waitForExistence(timeout: 10))
    XCTAssertTrue(
      app.staticTexts["Chest-Supported Dumbbell Row"].firstMatch.waitForExistence(timeout: 10))
    snapshot("38-Weights")
    app.tabBars.buttons["Routines"].tap()
    let start = app.buttons["start-Upper Day"].firstMatch
    XCTAssertTrue(start.waitForExistence(timeout: 10))
    start.tap()
    let pins = app.descendants(matching: .any).matching(identifier: "note-box-pinned")
    XCTAssertTrue(pins.firstMatch.waitForExistence(timeout: 10))
    XCTAssertTrue(pins.count >= 2)
    XCTAssertEqual(app.buttons["Select RPE"].firstMatch.value as? String, "7")
    snapshot("39-Autofill")
  }
  @MainActor
  func testHistoryToNextRoutine() {
    var csv =
      "title,start_time,end_time,exercise_title,exercise_notes,set_index,set_type,weight_lbs,reps,rpe\n"
    let anchor = Date.now.addingTimeInterval(-6000)
    for n in 0..<12 {
      let start = anchor.addingTimeInterval(-Double(n) * 7 * 86400)
      let end = start.addingTimeInterval(Double(23 + (n * 13) % 44) * 60)
      let times = start.ISO8601Format() + "," + end.ISO8601Format()
      for j in 0..<3 {
        csv +=
          "Studio Session,\(times),Bench Press (Barbell),,\(j),normal,\(90-n*5),\(10-j),\(7+j)\n"
        if j <= (n % 2) {
          csv += "Studio Session,\(times),Wide-Grip Cable Lat Pulldown,,\(j),normal,95,10,7\n"
        }
        if j >= (n % 2) {
          csv += "Studio Session,\(times),Dumbbell Goblet Squat,,\(j),normal,45,12,8\n"
        }
        if j == 2 {
          csv += "Studio Session,\(times),Bicep Curl (Dumbbell),,0,normal,20,12,7\n"
        }
      }
    }
    let stamp = anchor.ISO8601Format()
    csv +=
      "TEMPLATE - Studio Session - NOT COMPLETED,\(stamp),\(stamp),Bench Press (Barbell),Pause briefly on each rep.,0,normal,0,10,\n"
    let app = launch(importing: csv)
    XCTAssertTrue(app.buttons["start-workout"].waitForExistence(timeout: 25))
    app.tabBars.buttons["Profile"].tap()
    XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 10))
    snapshot("22-Progress")
    let stats = app.descendants(matching: .any).matching(identifier: "statistics").firstMatch
    XCTAssertTrue(stats.waitForExistence(timeout: 10))
    stats.tap()
    XCTAssertTrue(app.navigationBars["Statistics"].waitForExistence(timeout: 10))
    snapshot("23-Muscles")
    app.swipeUp(velocity: .slow)
    let comparison = app.descendants(matching: .any).matching(
      identifier: "Muscle distribution (Chart)"
    ).firstMatch
    XCTAssertTrue(comparison.waitForExistence(timeout: 10))
    comparison.tap()
    XCTAssertTrue(app.navigationBars["Muscle distribution (Chart)"].waitForExistence(timeout: 10))
    snapshot("74-Distribution")
    app.tabBars.buttons["Routines"].tap()
    let start = app.buttons["start-Upper Day"]
    XCTAssertTrue(start.waitForExistence(timeout: 10))
    start.tap()
    let first = app.buttons["Select RPE"].firstMatch
    XCTAssertTrue(first.waitForExistence(timeout: 12))
    XCTAssertEqual(first.value as? String, "7")
    XCTAssertEqual(app.textFields["set-input-reps"].firstMatch.value as? String, "10")
    snapshot("24-Previous")
    app.buttons["exercise-options"].firstMatch.tap()
    let prior = app.buttons["Previous workout"].firstMatch
    XCTAssertTrue(prior.waitForExistence(timeout: 8))
    prior.tap()
    let previous = app.navigationBars["Previous workout"].firstMatch
    XCTAssertTrue(previous.waitForExistence(timeout: 8))
    snapshot("49-PreviousSets")
    previous.buttons["Close"].firstMatch.tap()
    let minimize = app.buttons["Minimize"].firstMatch
    XCTAssertTrue(minimize.waitForExistence(timeout: 10))
    minimize.tap()
    app.tabBars.buttons["Home"].tap()
    let resume = app.buttons["resume-workout"].firstMatch
    XCTAssertTrue(resume.waitForExistence(timeout: 10))
    resume.tap()
    XCTAssertTrue(first.waitForExistence(timeout: 10))
  }
  @MainActor
  func testExploreAndCreate() {
    let app = launch()
    XCTAssertTrue(app.buttons["start-workout"].waitForExistence(timeout: 25))
    app.tabBars.buttons["Routines"].tap()
    let create = app.buttons["new-routine"].firstMatch
    XCTAssertTrue(create.waitForExistence(timeout: 10))
    create.tap()
    let field = app.textFields["routine-title"]
    XCTAssertTrue(field.waitForExistence(timeout: 10))
    field.tap()
    field.typeText("Travel Day")
    let add = app.buttons["routine-add"].firstMatch
    XCTAssertTrue(add.waitForExistence(timeout: 10))
    add.tap()
    let first = app.buttons["pick-45-bench-back-extension"]
    XCTAssertTrue(first.waitForExistence(timeout: 10))
    snapshot("25-Select")
    first.tap()
    let accept = app.buttons["add-selected"].firstMatch
    XCTAssertTrue(accept.waitForExistence(timeout: 10))
    accept.tap()
    let save = app.buttons["save-routine"].firstMatch
    XCTAssertTrue(save.waitForExistence(timeout: 10))
    snapshot("26-Edit")
    save.tap()
    XCTAssertTrue(app.buttons["start-Travel Day"].waitForExistence(timeout: 10))
    let explore = app.descendants(matching: .any).matching(identifier: "explore-routines")
      .firstMatch
    explore.tap()
    XCTAssertTrue(app.navigationBars["Explore Routines"].waitForExistence(timeout: 10))
    snapshot("27-Explore")
  }
  @MainActor
  private func snapshot(_ title: String) {
    let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    capture.name = title
    capture.lifetime = .keepAlways
    add(capture)
  }
}

// Execute only on a new disposable simulator, with an empty application container.
extension NavigationTests {
  @MainActor
  func testAllowRestAlertsOnFreshSimulator() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    app.launch()
    let next = app.buttons["setup-continue"].firstMatch
    XCTAssertTrue(next.waitForExistence(timeout: 30))
    next.tap()
    XCTAssertTrue(app.buttons["Back"].firstMatch.waitForExistence(timeout: 10))
    next.tap()
    XCTAssertTrue(app.buttons["Kilograms (kg)"].firstMatch.waitForExistence(timeout: 10))
    next.tap()
    XCTAssertTrue(app.buttons["theme-setline"].firstMatch.waitForExistence(timeout: 10))
    next.tap()
    XCTAssertTrue(app.buttons["setup-skip-notifications"].firstMatch.waitForExistence(timeout: 10))
    snapshot("83-EnableRest")
    next.tap()
    let grant = system.buttons["Allow"].firstMatch
    if grant.waitForExistence(timeout: 12) {
      snapshot("84-Permission")
      grant.tap()
    } else if app.alerts.buttons["Allow"].firstMatch.exists {
      app.alerts.buttons["Allow"].firstMatch.tap()
    }
    let settings = app.buttons["open-settings"].firstMatch
    XCTAssertTrue(settings.waitForExistence(timeout: 25))
    settings.tap()
    let row = app.descendants(matching: .any).matching(identifier: "notifications-settings").firstMatch
    XCTAssertTrue(row.waitForExistence(timeout: 8))
    row.tap()
    let live = app.switches["live-activities"].firstMatch
    XCTAssertTrue(live.waitForExistence(timeout: 8))
    snapshot("85-Allowed")
    print("Rest permission and activity switches", app.switches.debugDescription)
    app.navigationBars["Notifications"].buttons.firstMatch.tap()
    app.buttons["Close"].firstMatch.tap()
    let start = app.buttons["start-workout"].firstMatch
    XCTAssertTrue(start.waitForExistence(timeout: 10))
    start.tap()
    let add = app.buttons["add-exercise"].firstMatch
    XCTAssertTrue(add.waitForExistence(timeout: 12))
    add.tap()
    let first = app.buttons["pick-45-bench-back-extension"]
    XCTAssertTrue(first.waitForExistence(timeout: 12))
    first.tap()
    app.buttons["add-selected"].firstMatch.tap()
    let rest = app.buttons["exercise-rest"].firstMatch
    XCTAssertTrue(rest.waitForExistence(timeout: 12))
    XCTAssertTrue(rest.label.contains("Off"))
    rest.tap()
    let sliders = app.buttons["rest-picker-options"].firstMatch
    XCTAssertTrue(sliders.waitForExistence(timeout: 12))
    sliders.tap()
    let minute = app.buttons["rest-choice-60"].firstMatch
    XCTAssertTrue(minute.waitForExistence(timeout: 12))
    minute.tap()
    app.buttons["rest-options-close"].firstMatch.tap()
    app.buttons["save-exercise-rest"].firstMatch.tap()
    let reps = app.textFields["set-input-reps"].firstMatch
    XCTAssertTrue(reps.waitForExistence(timeout: 12))
    reps.tap()
    reps.typeText("12")
    let done = app.toolbars.buttons["Done"].firstMatch
    if done.exists && done.isHittable { done.tap() }
    XCTAssertTrue(app.buttons["Complete set"].firstMatch.isEnabled)
    XCUIDevice.shared.press(.home)
    sleep(6)
    snapshot("98-Compact")
    let island = system.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: 0.035))
    island.press(forDuration: 1.2)
    usleep(250000)
    snapshot("94-ExpandedSet")
    func labeled(_ label: String) -> XCUIElement {
      system.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
    }
    let check = labeled("Complete set")
    if check.waitForExistence(timeout: 1.5) {
      check.tap()
    } else {
      system.coordinate(withNormalizedOffset: CGVector(dx: 0.875, dy: 0.148)).tap()
    }
    sleep(1)
    snapshot("95-ExpandedRest")
    let skip = labeled("Skip rest")
    if !skip.exists {
      island.press(forDuration: 1.1)
      snapshot("97-ExpandedAgain")
    }
    if skip.waitForExistence(timeout: 1) {
      skip.tap()
    } else {
      system.coordinate(withNormalizedOffset: CGVector(dx: 0.83, dy: 0.148)).tap()
    }
    sleep(1)
    snapshot("99-AfterSkip")
    let more = labeled("Add an exercise")
    if more.waitForExistence(timeout: 1) {
      more.tap()
    } else {
      system.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: 0.082)).tap()
    }
    let search = app.searchFields.firstMatch
    let picker = search.waitForExistence(timeout: 12)
    snapshot("96-ActivityPicker")
    if picker {
      if app.buttons["Cancel"].firstMatch.exists { app.buttons["Cancel"].firstMatch.tap() }
      if app.buttons["Close"].firstMatch.exists { app.buttons["Close"].firstMatch.tap() }
    } else { app.activate() }
    snapshot("89-Resumed")
    XCTAssertTrue(app.buttons["Undo set"].firstMatch.waitForExistence(timeout: 8))
    XCTAssertFalse(app.buttons["Skip"].firstMatch.exists)
    XCTAssertTrue(picker)
  }
}
