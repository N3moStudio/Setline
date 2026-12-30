import XCTest

final class NavigationTests: XCTestCase {
  @MainActor
  private func closeRecap(_ app: XCUIApplication) {
    let done = app.buttons["close-recap"].firstMatch
    XCTAssertTrue(done.waitForExistence(timeout: 10))
    XCTAssertTrue(app.descendants(matching: .any)["workout-saved"].firstMatch.exists)
    snapshot("105-WorkoutRecap")
    done.tap()
  }

  @MainActor
  private func launch(
    onboarding: Bool = false, importing: String? = nil, photo: Bool = false,
    collection: String? = nil
  )
    -> XCUIApplication
  {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launchEnvironment["SETLINE_TEST_JOURNAL"] = UUID().uuidString
    if photo { app.launchEnvironment["SETLINE_TEST_PHOTO"] = "1" }
    if onboarding { app.launchEnvironment["SETLINE_ONBOARD"] = "1" }
    if let importing { app.launchEnvironment["SETLINE_TEST_IMPORT"] = importing }
    if let collection { app.launchEnvironment["SETLINE_TEST_CATALOG"] = collection }
    app.launch()
    return app
  }
  @MainActor
  func testBuiltInLibraryOrderAndGuide() {
    let app = launch(
      collection: """
        {"version":1,"exercises":[
          {"id":"local-5C76DAA8-14E0-4B57-939C-EE799A62275F","name":"Training Drill","target":"Full body","equipment":"Bodyweight","category":"Conditioning","metric":"time",
           "steps":["Start in a clear space."],"picture":"iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII="},
          {"id":"flat-barbell-bench-press","name":"Bench Press","target":"Chest","equipment":"Barbell","category":"Push","metric":"weightReps"}
        ]}
        """)
    XCTAssertTrue(app.buttons["start-workout"].waitForExistence(timeout: 25))
    app.tabBars.buttons["Profile"].tap()
    let library = app.buttons["Exercises"].firstMatch
    XCTAssertTrue(library.waitForExistence(timeout: 10))
    library.tap()
    let first = app.buttons["pick-local-5C76DAA8-14E0-4B57-939C-EE799A62275F"].firstMatch
    XCTAssertTrue(first.waitForExistence(timeout: 10))
    let second = app.buttons["pick-flat-barbell-bench-press"].firstMatch
    XCTAssertTrue(second.waitForExistence(timeout: 10))
    XCTAssertLessThan(first.frame.midY, second.frame.midY)
    let more = app.buttons["pick-45-bench-back-extension"].firstMatch
    XCTAssertFalse(more.exists)
    XCTAssertFalse(app.staticTexts["More Exercises"].exists)
    first.tap()
    let guide = app.buttons["tab-How To"].firstMatch
    XCTAssertTrue(guide.waitForExistence(timeout: 10))
    guide.tap()
    XCTAssertTrue(app.buttons["guide-picture"].firstMatch.waitForExistence(timeout: 8))
    XCTAssertTrue(
      app.descendants(matching: .any).matching(
        NSPredicate(format: "label CONTAINS %@", "Start in a clear space.")
      ).firstMatch.waitForExistence(timeout: 8))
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
    XCTAssertTrue(
      app.buttons["pick-local-56b4f496-fd9c-5cc2-a4c2-17b6ad0a1e86"].waitForExistence(timeout: 10))
    snapshot("03-Exercises")
    search.tap()
    search.typeText("bench press")
    let bench = app.buttons["pick-flat-barbell-bench-press"]
    XCTAssertTrue(bench.waitForExistence(timeout: 10))
    XCTAssertTrue(bench.isHittable)
    snapshot("55-BenchSearch")
    bench.tap()
    XCTAssertTrue(app.navigationBars["Exercise Details"].waitForExistence(timeout: 10))
    let picture = app.buttons["summary-picture"].firstMatch
    XCTAssertTrue(picture.waitForExistence(timeout: 8))
    snapshot("04-Details")
    picture.tap()
    let viewer = app.navigationBars["Bench Press (Barbell)"].firstMatch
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
    let toggle = app.buttons["form-toggle"].firstMatch
    let scrubber = app.sliders["form-scrubber"].firstMatch
    XCTAssertTrue(scrubber.waitForExistence(timeout: 8))
    if toggle.label == "Pause" { toggle.tap() }
    let beforeScrub = scrubber.value as? String
    let destination = (beforeScrub?.hasPrefix("Frame 4") == true) ? 0.77 : 0.43
    scrubber.adjust(toNormalizedSliderPosition: destination)
    XCTAssertNotEqual(scrubber.value as? String, beforeScrub)
    XCTAssertEqual(toggle.label, "Play")
    snapshot("40-FormVideo")
    toggle.tap()
    XCTAssertEqual(toggle.label, "Pause")
    app.buttons["form-normal"].firstMatch.tap()
    XCTAssertFalse(half.isSelected)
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
    let picture = app.buttons["guide-picture"].firstMatch
    XCTAssertTrue(picture.waitForExistence(timeout: 8))
    XCTAssertTrue(app.buttons["play-form"].firstMatch.waitForExistence(timeout: 8))
    XCTAssertFalse(app.buttons["choose-form"].exists)
    snapshot("73-ExerciseGuide")
    picture.tap()
    let preview = app.navigationBars["Lat Pulldown (Cable)"].firstMatch
    XCTAssertTrue(preview.waitForExistence(timeout: 8))
    preview.buttons["Close"].firstMatch.tap()
    XCTAssertTrue(picture.waitForExistence(timeout: 8))
    XCTAssertTrue(app.buttons["tab-How To"].firstMatch.isSelected)
    let tips = app.buttons["guide-mistakes"].firstMatch
    if !tips.isHittable { app.swipeUp() }
    XCTAssertTrue(tips.waitForExistence(timeout: 8))
    tips.tap()
    XCTAssertTrue(app.staticTexts["guide-mistake-1"].firstMatch.waitForExistence(timeout: 8))
    snapshot("95-CommonMistakes")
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
    let first = app.buttons["pick-local-56b4f496-fd9c-5cc2-a4c2-17b6ad0a1e86"]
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
    closeRecap(app)
    XCTAssertTrue(start.waitForExistence(timeout: 10))
    app.tabBars.buttons["Profile"].tap()
    XCTAssertTrue(app.navigationBars["Profile"].waitForExistence(timeout: 10))
    snapshot("07-Logged")
  }
  @MainActor
  func testAddedSetUpdatesRoutineAfterRelaunch() {
    let app = launch(
      importing: """
        Date,Workout,Exercise,Weight,Unit,Reps
        2025-02-04,Other day,Bench Press,115,lb,6
        """)
    let routines = app.tabBars.buttons["Routines"].firstMatch
    XCTAssertTrue(routines.waitForExistence(timeout: 25))
    routines.tap()
    let start = app.buttons["start-Upper Day"].firstMatch
    XCTAssertTrue(start.waitForExistence(timeout: 10))
    XCTAssertTrue(app.staticTexts["6 exercises · 16 sets"].firstMatch.exists)
    start.tap()
    let complete = app.buttons["Complete set"].firstMatch
    XCTAssertTrue(complete.waitForExistence(timeout: 12))
    XCTAssertTrue(complete.isEnabled)
    complete.tap()
    XCTAssertTrue(app.buttons["Undo set"].firstMatch.waitForExistence(timeout: 10))
    let add = app.buttons["Add Set"].firstMatch
    XCTAssertTrue(add.waitForExistence(timeout: 10))
    add.tap()
    app.buttons["finish-workout"].firstMatch.tap()
    let update = app.alerts.buttons["Update Routine & Save"].firstMatch
    XCTAssertTrue(update.waitForExistence(timeout: 10))
    XCTAssertTrue(app.alerts.buttons["Keep Routine & Save"].firstMatch.exists)
    snapshot("104-UpdateSets")
    update.tap()
    closeRecap(app)
    let updated = app.staticTexts["6 exercises · 17 sets"].firstMatch
    XCTAssertTrue(updated.waitForExistence(timeout: 12))
    app.terminate()
    app.launch()
    XCTAssertTrue(routines.waitForExistence(timeout: 25))
    routines.tap()
    XCTAssertTrue(updated.waitForExistence(timeout: 10))
    // The extra planned set belongs in the routine. Only the checked set counts in history.
    app.buttons["edit-routine-Upper Day"].firstMatch.tap()
    XCTAssertTrue(app.staticTexts["690 lb"].firstMatch.waitForExistence(timeout: 10))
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
    let suggestion = app.buttons["pick-flat-dumbbell-bench-press"].firstMatch
    XCTAssertTrue(suggestion.waitForExistence(timeout: 10))
    snapshot("96-Alternatives")
    let scissors = app.buttons["pick-local-56b4f496-fd9c-5cc2-a4c2-17b6ad0a1e86"].firstMatch
    XCTAssertTrue(scissors.waitForExistence(timeout: 10))
    if !scissors.isHittable { app.swipeUp() }
    scissors.tap()
    let accept = app.buttons["add-selected"].firstMatch
    XCTAssertTrue(accept.waitForExistence(timeout: 8))
    snapshot("52-ReplaceExercise")
    accept.tap()
    let exercise = app.buttons["Ab Scissors"].firstMatch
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
    closeRecap(app)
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
    XCTAssertFalse(app.switches["Show plates per side"].exists)
    XCTAssertTrue(app.descendants(matching: .any)["Plate Calculator"].firstMatch.exists)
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
  private func assertWeight(
    _ field: XCUIElement, _ expected: String, file: StaticString = #filePath, line: UInt = #line
  ) {
    // A single accessibility query can exceed six seconds on a busy simulator.
    let expectation = XCTNSPredicateExpectation(
      predicate: NSPredicate(format: "value == %@", expected), object: field)
    let result = XCTWaiter.wait(for: [expectation], timeout: 25)
    XCTAssertEqual(
      result, .completed, "Expected weight \(expected), read \(field.value as? String ?? "nil")",
      file: file, line: line)
  }

  @MainActor
  func testSameRoutineComparisonKeepsAutofillSeparateAndCopiesOnTap() {
    let app = launch(
      importing: """
        title,start_time,exercise_title,weight_lbs,reps,rpe
        TEMPLATE - Upper Day - NOT COMPLETED,2026-03-01,Bench Press (Barbell),0,8,
        Upper Day,2026-03-14,Bench Press (Barbell),100,8,7
        Other,2026-03-15,Bench Press (Barbell),125,5,8.5
        """)
    let settings = app.buttons["open-settings"].firstMatch
    XCTAssertTrue(settings.waitForExistence(timeout: 25))
    settings.tap()
    let workouts = app.descendants(matching: .any).matching(identifier: "workouts-settings")
      .firstMatch
    XCTAssertTrue(workouts.waitForExistence(timeout: 10))
    if !workouts.isHittable { app.swipeUp() }
    workouts.tap()
    let source = app.descendants(matching: .any).matching(identifier: "previous-column").firstMatch
    XCTAssertTrue(source.waitForExistence(timeout: 10))
    source.tap()
    let same = app.buttons["Same routine"].firstMatch
    XCTAssertTrue(same.waitForExistence(timeout: 8))
    same.tap()
    snapshot("102-PreviousColumn")
    app.terminate()
    app.launch()
    XCTAssertTrue(app.tabBars.buttons["Routines"].waitForExistence(timeout: 25))
    app.tabBars.buttons["Routines"].tap()
    let start = app.buttons["start-Upper Day"].firstMatch
    XCTAssertTrue(start.waitForExistence(timeout: 10))
    start.tap()
    let previous = app.buttons.matching(
      NSPredicate(format: "label BEGINSWITH %@", "Previous 100 lb")
    ).firstMatch
    XCTAssertTrue(previous.waitForExistence(timeout: 10))
    let weight = app.textFields["set-input-lb"].firstMatch
    let reps = app.textFields["set-input-reps"].firstMatch
    let rpe = app.buttons["Select RPE"].firstMatch
    assertWeight(weight, "125")
    XCTAssertEqual(reps.value as? String, "5")
    XCTAssertEqual(rpe.value as? String, "8.5")
    snapshot("103-SameRoutine")
    previous.tap()
    assertWeight(weight, "100")
    XCTAssertEqual(reps.value as? String, "8")
    XCTAssertEqual(rpe.value as? String, "7")
  }

  @MainActor
  func testExerciseUnitOverrideInOneWorkout() {
    let app = launch(
      importing: """
        Date,Workout,Exercise,Weight,Unit,Reps,RPE
        2026-03-14,Upper Day,Flat Barbell Bench Press,115,lb,10,7
        2026-03-14,Upper Day,Chest-Supported Dumbbell Row,35,lb,12,8
        """)
    let home = app.buttons["start-workout"].firstMatch
    XCTAssertTrue(home.waitForExistence(timeout: 25))
    app.tabBars.buttons["Routines"].tap()
    let start = app.buttons["start-Upper Day"].firstMatch
    XCTAssertTrue(start.waitForExistence(timeout: 10))
    start.tap()
    let menu = app.buttons["weight-unit-flat-barbell-bench-press"].firstMatch
    XCTAssertTrue(menu.waitForExistence(timeout: 10))
    assertWeight(app.textFields["set-input-lb"].firstMatch, "115")
    menu.tap()
    let kg = app.buttons["exercise-unit-kg"].firstMatch
    if kg.waitForExistence(timeout: 4) {
      snapshot("100-ExerciseUnitMenu")
      kg.tap()
    } else {
      app.buttons["Kilograms (kg)"].firstMatch.tap()
    }
    let converted = app.textFields["set-input-kg"].firstMatch
    XCTAssertTrue(converted.waitForExistence(timeout: 8))
    assertWeight(converted, "52.16")
    assertWeight(app.textFields["set-input-lb"].firstMatch, "35")
    XCTAssertEqual(app.buttons["Select RPE"].firstMatch.value as? String, "7")
    snapshot("101-MixedWeightUnits")
    app.terminate()
    app.launch()
    XCTAssertTrue(home.waitForExistence(timeout: 25))
    home.tap()
    XCTAssertTrue(converted.waitForExistence(timeout: 10))
    assertWeight(converted, "52.16")
    menu.tap()
    let reset = app.buttons["exercise-unit-default"].firstMatch
    if reset.waitForExistence(timeout: 4) {
      reset.tap()
    } else {
      app.buttons["Use default (lb)"].firstMatch.tap()
    }
    assertWeight(app.textFields["set-input-lb"].firstMatch, "115")
    XCTAssertFalse(converted.exists)
  }

  @MainActor
  func testAdjustKilogramsWithLargerText() {
    let app = launch()
    let settings = app.buttons["open-settings"].firstMatch
    XCTAssertTrue(settings.waitForExistence(timeout: 25))
    settings.tap()
    let units = app.descendants(matching: .any).matching(identifier: "units-settings").firstMatch
    XCTAssertTrue(units.waitForExistence(timeout: 10))
    if !units.isHittable { app.swipeUp() }
    units.tap()
    let kilograms = app.segmentedControls.firstMatch.buttons.element(boundBy: 1)
    XCTAssertTrue(kilograms.waitForExistence(timeout: 10))
    kilograms.tap()
    XCTAssertTrue(kilograms.isSelected)
    app.terminate()
    app.launchArguments += [
      "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityM",
    ]
    app.launch()
    let routines = app.tabBars.buttons["Routines"].firstMatch
    XCTAssertTrue(routines.waitForExistence(timeout: 25))
    routines.tap()
    let start = app.buttons["start-Upper Day"].firstMatch
    XCTAssertTrue(start.waitForExistence(timeout: 10))
    if !start.isHittable { app.swipeUp() }
    start.tap()
    let options = app.buttons["set-options"].firstMatch
    XCTAssertTrue(options.waitForExistence(timeout: 10))
    options.tap()
    let adjust = app.buttons["Adjust Values"].firstMatch
    XCTAssertTrue(adjust.waitForExistence(timeout: 10))
    adjust.tap()
    let field = app.textFields["adjust-weight"].firstMatch
    XCTAssertTrue(field.waitForExistence(timeout: 10))
    XCTAssertTrue(field.label.contains("kilograms"))
    field.tap()
    field.typeText("12.25")
    assertWeight(field, "12.25")
    app.buttons["adjust-weight-plus"].firstMatch.tap()
    assertWeight(field, "14.75")
    snapshot("99-AdjustKilograms")
    app.navigationBars["Adjust Values"].buttons["Done"].firstMatch.tap()
    assertWeight(app.textFields["set-input-kg"].firstMatch, "14.75")
  }

  @MainActor
  func testRepRangeAndSupersetInRoutineEditor() {
    let app = launch()
    XCTAssertTrue(app.buttons["start-workout"].waitForExistence(timeout: 25))
    app.tabBars.buttons["Routines"].tap()
    func tap(_ name: String) {
      let button = app.buttons[name].firstMatch
      XCTAssertTrue(button.waitForExistence(timeout: 10), name)
      button.tap()
    }
    tap("edit-routine-Upper Day")
    tap("detail-edit")
    tap("routine-set-options")
    tap("choose-dropset")
    XCTAssertEqual(app.buttons["routine-set-options"].firstMatch.label, "Set 1, Drop Set")
    tap("routine-set-options")
    tap("choose-normal")
    tap("routine-set-target")
    let picker = app.segmentedControls["target-mode"].firstMatch
    XCTAssertTrue(picker.waitForExistence(timeout: 8))
    picker.buttons.element(boundBy: 1).tap()
    let modal = app.navigationBars["Set Target"].firstMatch
    XCTAssertTrue(modal.waitForExistence(timeout: 8))
    let field = app.textFields["adjust-weight"].firstMatch
    XCTAssertTrue(field.waitForExistence(timeout: 8))
    XCTAssertTrue(field.label.contains("pounds"))
    XCTAssertFalse(app.buttons["adjust-weight-minus"].firstMatch.isEnabled)
    field.tap()
    field.typeText("42.75")
    assertWeight(field, "42.75")
    tap("adjust-weight-plus")
    assertWeight(field, "45.25")
    tap("adjust-weight-minus")
    assertWeight(field, "42.75")
    snapshot("97-RepRange")
    modal.buttons["Done"].firstMatch.tap()
    tap("superset-menu")
    let rowChoice = app.buttons["superset-with-chest-supported-dumbbell-row"].firstMatch
    if rowChoice.waitForExistence(timeout: 4) {
      rowChoice.tap()
    } else {
      tap("Chest-Supported Dumbbell Row")
    }
    let order = app.descendants(matching: .any).matching(identifier: "superset-order").firstMatch
    XCTAssertTrue(order.waitForExistence(timeout: 8))
    snapshot("98-Superset")
    tap("save-routine")
    XCTAssertTrue(app.buttons["detail-start"].firstMatch.waitForExistence(timeout: 10))
    tap("detail-start")
    XCTAssertTrue(order.waitForExistence(timeout: 8))
    assertWeight(app.textFields["set-input-lb"].firstMatch, "42.75")
    XCTAssertTrue(
      app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "8–12")).firstMatch
        .waitForExistence(timeout: 8))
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
    closeRecap(app)
    XCTAssertTrue(start.waitForExistence(timeout: 12))
    XCTAssertTrue(app.staticTexts["690 lb"].firstMatch.waitForExistence(timeout: 10))
    XCTAssertFalse(app.staticTexts["No data yet"].exists)
    let reps = app.buttons["detail-metric-Reps"].firstMatch
    reps.tap()
    XCTAssertTrue(app.staticTexts["6 reps"].firstMatch.waitForExistence(timeout: 10))
    snapshot("93-RoutineProgress")
  }

  @MainActor
  private func transferControl(
    _ app: XCUIApplication, _ identifier: String, file: StaticString = #filePath, line: UInt = #line
  ) -> XCUIElement {
    let control = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    XCTAssertTrue(control.waitForExistence(timeout: 12), identifier, file: file, line: line)
    return control
  }

  @MainActor
  private func openProfileTransfers() -> XCUIApplication {
    let app = launch()
    XCTAssertTrue(app.buttons["start-workout"].waitForExistence(timeout: 25))
    app.tabBars.buttons["Profile"].tap()
    transferControl(app, "profile-transfer").tap()
    XCTAssertTrue(app.navigationBars["Import & Export"].waitForExistence(timeout: 10))
    return app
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
    transferControl(app, "transfer-import").tap()
    XCTAssertTrue(transferControl(app, "import-file").isEnabled)
    XCTAssertFalse(app.buttons["paste-workout-history"].exists)
    transferControl(app, "transfer-back").tap()
    transferControl(app, "transfer-export").tap()
    transferControl(app, "transfer-setline").tap()
    XCTAssertFalse(transferControl(app, "review-export").isEnabled)
    transferControl(app, "select-all").tap()
    let review = transferControl(app, "review-export")
    XCTAssertTrue(review.isEnabled)
    review.tap()
    XCTAssertTrue(transferControl(app, "save-setline").isEnabled)
    XCTAssertFalse(app.buttons["transfer-next"].exists)
    snapshot("76-RoutineTransfer")
    transferControl(app, "transfer-back").tap()
    XCTAssertTrue(transferControl(app, "review-export").isEnabled)
    transferControl(app, "transfer-back").tap()
    XCTAssertTrue(transferControl(app, "transfer-setline").isEnabled)
    transferControl(app, "transfer-back").tap()
    XCTAssertTrue(transferControl(app, "transfer-export").isEnabled)
    app.navigationBars["Import & Export Routines"].buttons.firstMatch.tap()
    let title = app.buttons["edit-routine-Upper Day"].firstMatch
    XCTAssertTrue(title.waitForExistence(timeout: 10))
    title.press(forDuration: 1.1)
    let export = app.buttons["Export"].firstMatch
    XCTAssertTrue(export.waitForExistence(timeout: 8))
    export.tap()
    XCTAssertTrue(app.navigationBars["Export Routine"].waitForExistence(timeout: 10))
    transferControl(app, "transfer-setline").tap()
    XCTAssertTrue(transferControl(app, "save-setline").isEnabled)
    XCTAssertFalse(app.buttons["import-file"].exists)
    snapshot("77-ExportRoutine")
  }
  @MainActor
  func testSetTypesAndHelpKeepWorkingValues() {
    let app = launch()
    XCTAssertTrue(app.buttons["start-workout"].waitForExistence(timeout: 25))
    app.tabBars.buttons["Routines"].tap()
    func tap(_ id: String) {
      let button = app.buttons[id].firstMatch
      XCTAssertTrue(button.waitForExistence(timeout: 15), id)
      button.tap()
    }
    tap("start-Upper Day")
    let field = app.textFields["set-input-lb"].firstMatch
    XCTAssertTrue(field.waitForExistence(timeout: 12))
    field.tap()
    field.typeText("115")
    tap("set-options")
    XCTAssertTrue(app.staticTexts["Select Set Type"].waitForExistence(timeout: 10))
    snapshot("118-SetTypeSheet")
    tap("explain-failure")
    let explanation = app.staticTexts.matching(
      NSPredicate(format: "label BEGINSWITH %@", "You tried another rep")
    ).firstMatch
    XCTAssertTrue(explanation.waitForExistence(timeout: 15))
    snapshot("119-SetTypeHelp")
    tap("dismiss-set-help")
    for (key, label) in [
      ("warmup", "Warm-up Set"), ("failure", "Failure Set"),
      ("dropset", "Drop Set"), ("normal", "Normal Set"),
    ] {
      if key != "warmup" { tap("set-options") }
      tap("choose-" + key)
      let badge = app.buttons["set-options"].firstMatch
      XCTAssertEqual(badge.label, "Set 1, " + label)
      assertWeight(field, "115")
    }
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
    let accessible = XCTNSPredicateExpectation(
      predicate: NSPredicate(format: "hittable == true"), object: settings)
    XCTAssertEqual(XCTWaiter.wait(for: [accessible], timeout: 12), .completed)
    settings.tap()
    let appearance = app.descendants(matching: .any).matching(identifier: "appearance").firstMatch
    if !appearance.waitForExistence(timeout: 8), settings.isHittable { settings.tap() }
    XCTAssertTrue(appearance.waitForExistence(timeout: 12))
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
  func testImportSamplesAvailableBeforeChoosingAFile() {
    let app = openProfileTransfers()
    transferControl(app, "transfer-import").tap()
    transferControl(app, "transfer-samples").tap()
    for type in ["routines", "history", "exercises", "instructions"] {
      XCTAssertTrue(transferControl(app, "sample-" + type).isEnabled, type)
    }
    XCTAssertFalse(app.buttons["apply-import"].exists)
    XCTAssertFalse(app.buttons["transfer-next"].exists)
    snapshot("113-ImportSamples")
    transferControl(app, "transfer-back").tap()
    let choose = transferControl(app, "import-file")
    XCTAssertTrue(choose.isEnabled)
    choose.tap()
    let cancel = app.buttons.matching(NSPredicate(format: "label IN %@", ["Cancel", "Close"]))
      .firstMatch
    XCTAssertTrue(cancel.waitForExistence(timeout: 35))
    snapshot("120-ChooseFiles")
    cancel.tap()
    XCTAssertTrue(choose.waitForExistence(timeout: 15))
    XCTAssertFalse(app.buttons["apply-import"].exists)
  }

  @MainActor
  func testHevyExportRequiresConnection() {
    let app = openProfileTransfers()
    transferControl(app, "transfer-export").tap()
    transferControl(app, "transfer-hevy").tap()
    XCTAssertFalse(transferControl(app, "transfer-history").isEnabled)
    snapshot("114-HevyDestinations")
    transferControl(app, "transfer-routines").tap()
    XCTAssertTrue(app.secureTextFields["hevy-key"].firstMatch.waitForExistence(timeout: 10))
    XCTAssertFalse(transferControl(app, "hevy-continue").isEnabled)
    XCTAssertFalse(app.buttons["transfer-next"].exists)
    transferControl(app, "transfer-back").tap()
    XCTAssertTrue(transferControl(app, "transfer-routines").isEnabled)
  }

  @MainActor
  func testImportMenu() {
    let app = openProfileTransfers()
    snapshot("21-Transfer")
    transferControl(app, "transfer-import").tap()
    transferControl(app, "paste-workout-history").tap()
    let input = app.textViews.firstMatch
    XCTAssertTrue(input.waitForExistence(timeout: 10))
    snapshot("30-Paste")
    input.tap()
    input.typeText(
      """
      Date,Workout,Exercise,Weight,Unit,Reps,RPE,Workout note,Exercise note,Pinned note
      2025-02-04,Upper Day,Bench Press,115,lb,6,8.5,Early start,Smooth,Pause
      2025-02-08,Lower Day,Squat,135,lb,8,7,Quiet gym,Felt good,Brace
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
    XCTAssertFalse(app.buttons["transfer-next"].exists)
    snapshot("32-Review")
    apply.tap()
    let next = transferControl(app, "transfer-next")
    snapshot("115-ImportComplete")
    next.tap()
    XCTAssertTrue(app.navigationBars["History for Codex"].waitForExistence(timeout: 10))
    XCTAssertTrue(transferControl(app, "save-markdown").isEnabled)
    let notes = app.switches["transfer-notes"].firstMatch
    XCTAssertTrue(notes.waitForExistence(timeout: 10))
    XCTAssertEqual(notes.value as? String, "0")
    let rows = app.descendants(matching: .any)
    XCTAssertTrue(
      rows.matching(NSPredicate(format: "label CONTAINS %@", "Upper Day")).firstMatch.exists)
    XCTAssertFalse(
      rows.matching(NSPredicate(format: "label CONTAINS %@", "Lower Day")).firstMatch.exists)
    XCTAssertFalse(app.buttons["transfer-next"].exists)
    snapshot("116-SelectedHistoryForCodex")
    transferControl(app, "transfer-back").tap()
    transferControl(app, "transfer-done").tap()
    XCTAssertTrue(transferControl(app, "transfer-import").isEnabled)
    app.navigationBars["Import & Export"].buttons.firstMatch.tap()
    let saved = app.descendants(matching: .any).matching(identifier: "session-Upper Day").firstMatch
    XCTAssertTrue(saved.waitForExistence(timeout: 10))
    XCTAssertFalse(
      app.descendants(matching: .any).matching(identifier: "session-Lower Day").firstMatch.exists)
    saved.tap()
    XCTAssertTrue(app.navigationBars["Upper Day"].waitForExistence(timeout: 10))
    snapshot("33-History")
    // Use the just-imported workout in this launch, before any reload of the journal.
    app.tabBars.buttons["Routines"].tap()
    let start = app.buttons["start-Upper Day"].firstMatch
    XCTAssertTrue(start.waitForExistence(timeout: 10))
    start.tap()
    let previous = app.buttons.matching(
      NSPredicate(format: "label BEGINSWITH %@", "Previous 115 lb")
    ).firstMatch
    XCTAssertTrue(previous.waitForExistence(timeout: 12))
    XCTAssertTrue(previous.label.contains("6 reps"))
    assertWeight(app.textFields["set-input-lb"].firstMatch, "115")
    XCTAssertEqual(app.textFields["set-input-reps"].firstMatch.value as? String, "6")
    XCTAssertEqual(app.buttons["Select RPE"].firstMatch.value as? String, "8.5")
    snapshot("117-ImportedPreviousSet")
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
    let exercises = app.buttons["Exercises"].firstMatch
    XCTAssertTrue(exercises.waitForExistence(timeout: 10))
    exercises.tap()
    let recent = app.buttons["recent-pick-flat-barbell-bench-press"].firstMatch
    let catalog = app.buttons["pick-local-56b4f496-fd9c-5cc2-a4c2-17b6ad0a1e86"].firstMatch
    XCTAssertTrue(recent.waitForExistence(timeout: 10))
    XCTAssertTrue(catalog.waitForExistence(timeout: 10))
    XCTAssertLessThan(recent.frame.midY, catalog.frame.midY)
    snapshot("94-ProfileExercises")
    app.navigationBars["Exercises"].buttons["Close"].firstMatch.tap()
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
    // The latest imported session is within the seven-day activity strip.
    let activeDay = app.buttons.matching(NSPredicate(format: "value == %@", "Workout")).firstMatch
    XCTAssertTrue(activeDay.waitForExistence(timeout: 10))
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
    let first = app.buttons["pick-local-56b4f496-fd9c-5cc2-a4c2-17b6ad0a1e86"]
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

extension NavigationTests {
  @MainActor
  func testEditSavedWorkoutKeepsExistingValuesAndAddsCompletedSet() {
    let app = launch(
      importing: """
        Date,Time,Duration minutes,Workout,Exercise,Weight,Unit,Reps,RPE
        2025-01-05,17:00,34,Chest Day,Flat Barbell Bench Press,115,lb,8,8.5
        """)
    XCTAssertTrue(app.buttons["start-workout"].waitForExistence(timeout: 25))
    app.tabBars.buttons["Profile"].tap()
    let saved = app.descendants(matching: .any).matching(identifier: "session-Chest Day")
    XCTAssertTrue(saved.firstMatch.waitForExistence(timeout: 10))
    saved.firstMatch.tap()
    let edit = app.buttons["edit-workout"].firstMatch
    XCTAssertTrue(edit.waitForExistence(timeout: 10))
    edit.tap()
    let add = app.buttons["history-add-set"].firstMatch
    XCTAssertTrue(add.waitForExistence(timeout: 10))
    XCTAssertEqual(app.textFields["history-input-Minutes"].firstMatch.value as? String, "34")
    XCTAssertEqual(app.textFields["history-input-lb"].firstMatch.value as? String, "115")
    add.tap()
    let reps = app.textFields.matching(identifier: "history-input-Reps")
    XCTAssertTrue(reps.element(boundBy: 1).waitForExistence(timeout: 10))
    snapshot("111-EditHistory")
    app.buttons["history-save"].firstMatch.tap()
    XCTAssertTrue(edit.waitForExistence(timeout: 10))
    edit.tap()
    XCTAssertTrue(reps.element(boundBy: 1).waitForExistence(timeout: 10))
    XCTAssertEqual(reps.element(boundBy: 1).value as? String, "8")
  }
}

extension NavigationTests {
  @MainActor
  func testPauseWarmUpsAndUndo() {
    let app = launch(
      importing: """
        Date,Workout,Exercise,Weight,Unit,Reps
        2025-02-04,Previous,Bench Press,225,lb,6
        """)
    let routines = app.tabBars.buttons["Routines"].firstMatch
    XCTAssertTrue(routines.waitForExistence(timeout: 25))
    routines.tap()
    let start = app.buttons["start-Upper Day"].firstMatch
    XCTAssertTrue(start.waitForExistence(timeout: 12))
    if !start.isHittable { app.swipeUp() }
    start.tap()
    let pause = app.buttons["pause-workout"].firstMatch
    XCTAssertTrue(pause.waitForExistence(timeout: 12))
    pause.tap()
    XCTAssertEqual(pause.label, "Resume workout")
    XCTAssertFalse(app.buttons["Complete set"].firstMatch.isEnabled)
    pause.tap()
    let menu = app.buttons["exercise-options"].firstMatch
    XCTAssertTrue(menu.waitForExistence(timeout: 10))
    menu.tap()
    let warmup = app.buttons["Add Warm-up Sets"].firstMatch
    XCTAssertTrue(warmup.waitForExistence(timeout: 10))
    warmup.tap()
    let insert = app.buttons["insert-warmups"].firstMatch
    XCTAssertTrue(insert.waitForExistence(timeout: 10))
    XCTAssertTrue(insert.isEnabled)
    snapshot("106-WarmUps")
    if !insert.isHittable { app.swipeUp() }
    insert.tap()
    let first = app.buttons["set-options"].firstMatch
    XCTAssertTrue(first.waitForExistence(timeout: 10))
    XCTAssertEqual(first.label, "Set 1, Warm-up Set")
    let loads = app.textFields.matching(identifier: "set-input-lb")
    assertWeight(loads.firstMatch, "90")
    first.tap()
    let remove = app.buttons["Remove set"].firstMatch
    XCTAssertTrue(remove.waitForExistence(timeout: 10))
    let undo = app.buttons["undo-remove-set"].firstMatch
    remove.tap()
    // Tap immediately. Additional accessibility queries consume the timed Undo window.
    undo.tap()
    // The next two rows are also marked W. Check the actual restored load and order.
    for (index, weight) in ["90", "135", "180", "225"].enumerated() {
      assertWeight(loads.element(boundBy: index), weight)
    }
    XCTAssertEqual(first.label, "Set 1, Warm-up Set")
    XCTAssertFalse(app.buttons["Skip"].exists)
    XCTAssertFalse(
      app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Per side")).firstMatch
        .exists)
    snapshot("107-WarmUpRows")
  }
}

extension NavigationTests {
  @MainActor
  func testRoutinesUseOneListWithLongPressActions() {
    let app = launch()
    XCTAssertTrue(app.buttons["start-workout"].waitForExistence(timeout: 25))
    app.tabBars.buttons["Routines"].tap()
    let title = app.buttons["edit-routine-Upper Day"].firstMatch
    XCTAssertTrue(title.waitForExistence(timeout: 10))
    XCTAssertTrue(app.buttons["edit-routine-Full Body A"].firstMatch.waitForExistence(timeout: 5))
    XCTAssertTrue(app.buttons["start-Upper Day"].firstMatch.exists)
    XCTAssertFalse(app.buttons["new-folder"].exists)
    XCTAssertFalse(app.staticTexts["No Folder"].exists)
    snapshot("112-Routines")
    title.press(forDuration: 1.1)
    XCTAssertTrue(app.buttons["Duplicate"].firstMatch.waitForExistence(timeout: 10))
    XCTAssertTrue(app.buttons["Export"].firstMatch.exists)
    XCTAssertFalse(app.buttons["Move to Folder"].exists)
    app.buttons["Edit"].firstMatch.tap()
    XCTAssertTrue(app.textFields["routine-title"].firstMatch.waitForExistence(timeout: 10))
    XCTAssertFalse(app.staticTexts["Folder"].exists)
  }
}

extension NavigationTests {
  @MainActor
  func testDumbbellRowShowsBothSidesAndCountsVolumeOnce() {
    let app = launch(
      collection: """
        {"version":1,"exercises":[
          {"id":"bench-supported-single-arm-dumbbell-row","name":"Dumbbell Row","target":"Lats","equipment":"Dumbbells","category":"Pull","metric":"weightReps"}
        ]}
        """)
    let start = app.buttons["start-workout"].firstMatch
    XCTAssertTrue(start.waitForExistence(timeout: 25))
    start.tap()
    let add = app.buttons["add-exercise"].firstMatch
    XCTAssertTrue(add.waitForExistence(timeout: 12))
    add.tap()
    let row = app.buttons["pick-bench-supported-single-arm-dumbbell-row"].firstMatch
    XCTAssertTrue(row.waitForExistence(timeout: 12))
    row.tap()
    let selected = app.buttons["add-selected"].firstMatch
    XCTAssertTrue(selected.waitForExistence(timeout: 12))
    selected.tap()
    let hint = app.buttons["rep-count-hint"].firstMatch
    XCTAssertTrue(hint.waitForExistence(timeout: 12))
    XCTAssertTrue(hint.label.contains("counts both"))
    let weight = app.textFields["set-input-lb"].firstMatch
    let reps = app.textFields["set-input-reps"].firstMatch
    XCTAssertTrue(weight.waitForExistence(timeout: 12))
    weight.tap()
    weight.typeText("40")
    reps.tap()
    reps.typeText("10")
    let done = app.toolbars.buttons["Done"].firstMatch
    if done.exists && done.isHittable { done.tap() }
    let complete = app.buttons["Complete set"].firstMatch
    XCTAssertTrue(complete.waitForExistence(timeout: 10))
    complete.tap()
    XCTAssertTrue(app.buttons["Undo set"].firstMatch.waitForExistence(timeout: 10))
    XCTAssertTrue(hint.label.contains("10 per side = 20 total reps"))
    XCTAssertTrue(app.staticTexts["800 lb"].firstMatch.waitForExistence(timeout: 10))
    snapshot("110-RepsPerSide")
    hint.tap()
    XCTAssertTrue(app.alerts["Counting reps"].firstMatch.waitForExistence(timeout: 10))
    snapshot("111-CountingHelp")
  }
}
