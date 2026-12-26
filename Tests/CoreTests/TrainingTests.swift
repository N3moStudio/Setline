import XCTest

@testable import SetlineCore

final class TrainingTests: XCTestCase {
  let bench = Exercise(
    id: "bench", name: "Flat Barbell Bench Press", category: "Push", equipment: "Barbell",
    target: "Chest", metric: .weightReps, aliases: ["Bench Press"])
  let when = Date(timeIntervalSince1970: 1_767_186_000)
  func testDeleteOnlyTheSelectedWorkoutEvenWithIdenticalNameAndTime() throws {
    let kept = Session(
      start: when, name: "Full Body A",
      blocks: [
        Block(exercise: bench, sets: [Entry(kg: 50, reps: 5, done: true)])
      ], note: "Keep")
    let removed = Session(
      start: when, name: kept.name,
      blocks: [
        Block(exercise: bench, sets: [Entry(kg: 70, reps: 5, done: true)])
      ], note: "Remove")
    var book = Journal(history: [removed, kept], current: Session(name: kept.name))
    book.notes[bench.id] = NoteList()
    _ = book.notes[bench.id]?.add(.init("Keep pin"))
    book.scheduled = [kept.repeated(at: when)]
    var expected = book
    expected.history = [kept]
    book.deleteWorkout(id: removed.id)
    book.deleteWorkout(id: removed.id)
    XCTAssertEqual(book, expected)
    XCTAssertEqual(book.bests(bench.id), [5: 50])
    XCTAssertEqual(
      try JSONDecoder().decode(Journal.self, from: JSONEncoder().encode(book)), expected)
  }

  func testFinishCountsMatchSavedSets() {
    let sets = [
      Entry(kg: 35, reps: 6, done: true, warmup: true),
      Entry(kg: 50, reps: 5, done: true, rpe: 7.5),
      Entry(kg: 50, reps: 5), Entry(reps: 5, done: true),
    ]
    let workout = Session(blocks: [Block(exercise: bench, sets: sets)])
    XCTAssertEqual(workout.completed, 2)
    XCTAssertEqual(workout.unfinished, 2)
    var book = Journal(current: workout)
    XCTAssertTrue(book.finish())
    XCTAssertEqual(book.history.first?.blocks.first?.sets, Array(sets.prefix(2)))
    XCTAssertEqual(book.history.first?.unfinished, 0)
  }

  func testCannotFinishEmpty() {
    var book = Journal(current: Session())
    XCTAssertFalse(book.finish())
    XCTAssertNotNil(book.current)
    XCTAssertTrue(book.history.isEmpty)
  }
  func testOptionalWorkoutNamesAndEmptySessions() {
    let block = Block(exercise: bench, sets: [Entry(kg: 60, reps: 5, done: true)])
    let long = "Upper Body Strength and Hypertrophy with Extra Chest and Shoulder Accessories"
    for name in ["", "  \n ", long] {
      var log = Journal(current: Session(name: name, blocks: [block]))
      XCTAssertEqual(log.current?.displayName, name.nonBlank ?? "Quick Workout")
      XCTAssertTrue(log.finish())
      XCTAssertEqual(log.history.first?.name, name.nonBlank ?? "Quick Workout")
    }
    let plan = Routine(name: long, blocks: [Block(exercise: bench)])
    var fromRoutine = Journal(
      current: Session(name: " ", blocks: [block], routineID: plan.id), savedRoutines: [plan])
    XCTAssertTrue(fromRoutine.finish())
    XCTAssertEqual(fromRoutine.history.first?.name, long)
    var unfinished = Journal(current: Session(name: long, blocks: [Block(exercise: bench)]))
    XCTAssertFalse(unfinished.finish())
    XCTAssertTrue(unfinished.history.isEmpty)
  }
  func testInputForAllTrackingModes() {
    for metric in Metric.allCases { XCTAssertFalse(Entry().valid(for: metric)) }
    XCTAssertTrue(Entry(reps: 10).valid(for: .reps))
    XCTAssertTrue(Entry(seconds: 90).valid(for: .time))
    XCTAssertTrue(Entry(seconds: 30, meters: 75).valid(for: .distanceTime))
    XCTAssertTrue(Entry(kg: 25, meters: 40).valid(for: .weightDistance))
    XCTAssertTrue(Entry(kg: 25, seconds: 30).valid(for: .weightTime))
    XCTAssertTrue(Entry(kg: 25, reps: 10).valid(for: .weightReps))
    XCTAssertFalse(Entry(kg: .infinity, reps: 1).valid(for: .weightReps))
  }
  func testExerciseRestStartsOffAndPersistsForOnlyThatExercise() throws {
    let set = Entry(kg: 40, reps: 12)
    let item = Block(exercise: bench, sets: [set])
    var book = Journal(current: Session(blocks: [item]))
    book.mark(item.id, set.id, now: when)
    XCTAssertNil(book.restUntil)
    book.mark(item.id, set.id, now: when)
    XCTAssertNil(book.restUntil)
    XCTAssertEqual(book.current?.completed, 0)
    book.setRest(105, for: bench)
    book = try JSONDecoder().decode(Journal.self, from: JSONEncoder().encode(book))
    var other = bench
    other.id = "incline"
    XCTAssertEqual(book.rest(for: other), 0)
    book.mark(item.id, set.id, now: when)
    XCTAssertEqual(book.restUntil, when.addingTimeInterval(105))
    book.mark(item.id, set.id, now: when)
    XCTAssertNil(book.restUntil)
    book.current?.blocks[0].sets[0].warmup = true
    book.mark(item.id, set.id, now: when)
    XCTAssertEqual(book.restUntil, when.addingTimeInterval(105))
    XCTAssertTrue(book.finish())
    XCTAssertNil(book.restUntil)
    XCTAssertEqual(book.rest(for: bench), 105)
    book.setRest(0, for: bench)
    XCTAssertEqual(book.rest(for: bench), 0)
  }
  func testOldJournalWithGlobalDurationsDoesNotStartAManualTimer() throws {
    var data = try XCTUnwrap(
      JSONSerialization.jsonObject(with: JSONEncoder().encode(Settings())) as? [String: Any])
    data["rest"] = 90
    data["warmup"] = 60
    let settings = try JSONDecoder().decode(
      Settings.self, from: JSONSerialization.data(withJSONObject: data))
    let block = Block(exercise: bench, sets: [Entry(kg: 35, reps: 6, warmup: true)])
    var book = Journal(current: Session(blocks: [block]), settings: settings)
    XCTAssertEqual(book.rest(for: bench), 0)
    book.mark(block.id, block.sets[0].id)
    XCTAssertNil(book.restUntil)
    XCTAssertFalse(
      String(decoding: try JSONEncoder().encode(settings), as: UTF8.self).contains("\"rest\":"))
  }
  func testOnlyCompletedWorkInStats() {
    let sets = [
      Entry(kg: 105, reps: 2, done: true, warmup: true), Entry(kg: 55, reps: 4),
      Entry(kg: 60, reps: 5, done: true),
    ]
    let item = Block(exercise: bench, sets: sets)
    var book = Journal(current: Session(blocks: [item]))
    XCTAssertTrue(book.finish())
    XCTAssertNil(book.current)
    XCTAssertEqual(book.history.first?.completed, 2)
    XCTAssertEqual(book.bests("bench"), [5: 60])
    XCTAssertEqual(book.weightStats("bench").estimated, 70, accuracy: 0.01)
    XCTAssertEqual(book.weightStats("bench").top, 60)
    XCTAssertEqual(Entry(kg: 50, reps: 1).estimatedMax, 50)
  }
  func testRenamePreservesHistoryAndLookup() {
    var book = Journal(history: [Session(blocks: [Block(exercise: bench)])])
    var renamed = bench
    renamed.name = "My press"
    book.saveExercise(renamed)
    XCTAssertEqual(book.library([bench]), [renamed])
    XCTAssertEqual(book.history.first?.blocks.first?.exercise.name, bench.name)
    XCTAssertTrue(renamed.matches("BENCH press"))
    XCTAssertTrue(bench.matches("Press barbell"))
    XCTAssertFalse(bench.matches("leg"))
  }
  func testRepeatHasNewIDs() {
    let finished = Session(blocks: [
      Block(exercise: bench, sets: [Entry(kg: 70, reps: 3, done: true)])
    ])
    let copy = finished.repeated(at: when)
    XCTAssertNotEqual(finished.id, copy.id)
    XCTAssertNotEqual(finished.blocks.first?.id, copy.blocks.first?.id)
    XCTAssertNotEqual(finished.blocks.first?.sets.first?.id, copy.blocks.first?.sets.first?.id)
    XCTAssertEqual(copy.completed, 0)
    XCTAssertEqual(copy.blocks.first?.sets.first?.kg, 70)
  }
  func testWorkingSetsAutofillByPositionWithoutModifyingPlanOrHistory() throws {
    let prior = [
      Entry(kg: 10, reps: 4, done: true, warmup: true),
      Entry(kg: 42, reps: 10, done: true, rpe: 7),
      Entry(kg: 45, reps: 8, done: true, rpe: 8.5),
      Entry(kg: 55, reps: 1, done: false),
      Entry(kg: 50, reps: 5, done: true, rpe: 9),
    ]
    let history = Session(start: when, blocks: [Block(exercise: bench, sets: prior)])
    let plan = Routine(
      name: "Upper",
      blocks: [
        Block(exercise: bench, sets: [Entry(kg: 5, reps: 5, warmup: true), Entry(reps: 6)]),
        Block(exercise: bench, sets: [Entry(), Entry(), Entry(reps: 12)]),
      ])
    var book = Journal(history: [history], savedRoutines: [plan])
    let date = when.addingTimeInterval(100)
    XCTAssertTrue(book.start(plan, at: date))
    let sets = try XCTUnwrap(book.current).blocks.flatMap(\.sets)
    XCTAssertEqual(sets.map(\.kg), [5, 42, 45, 50, 0])
    XCTAssertEqual(sets.map(\.reps), [5, 10, 8, 5, 12])
    XCTAssertEqual(sets.map(\.rpe), [nil, 7, 8.5, 9, nil])
    XCTAssertTrue(sets.allSatisfy { !$0.done && $0.started == nil })
    XCTAssertTrue(Set(sets.map(\.id)).isDisjoint(with: prior.map(\.id)))
    XCTAssertEqual(book.routines, [plan])
    XCTAssertEqual(book.history, [history])
    XCTAssertTrue(book.current!.working.isEmpty)
    book.current = nil
    XCTAssertEqual(book.newBlock(bench).sets.map(\.rpe), [7, 8.5, 9])
    let repeated = history.repeated(at: date, keepingEffort: true)
    XCTAssertEqual(repeated.blocks[0].sets.map(\.rpe), [nil, 7, 8.5, nil, 9])
    XCTAssertTrue(repeated.working.isEmpty)
    book.settings.options.autofillPrevious = false
    book = try JSONDecoder().decode(Journal.self, from: JSONEncoder().encode(book))
    XCTAssertTrue(book.start(plan, at: date))
    XCTAssertEqual(book.current?.blocks[0].sets[1].reps, 6)
    XCTAssertNil(book.current?.blocks[0].sets[1].rpe)
    XCTAssertEqual(book.newBlock(bench).sets.first?.kg, 0)
  }
  func testExercisePhotosStayOnThisDevice() throws {
    let photo = UUID()
    let local = Journal(exercisePhotos: [bench.id: photo])
    let stored = try JSONDecoder().decode(Journal.self, from: JSONEncoder().encode(local))
    XCTAssertEqual(stored.exercisePhotos?[bench.id], photo)
    let backup = try JournalBackup.read(JournalBackup(local).encoded())
    XCTAssertNil(backup.journal.exercisePhotos)
    XCTAssertEqual(backup.restoring(over: local).exercisePhotos, local.exercisePhotos)
    XCTAssertNil(backup.restoring(over: Journal()).exercisePhotos)
    let exported = try SetlinePack.export(local, exercises: [bench]).encoded()
    XCTAssertFalse(String(decoding: exported, as: UTF8.self).contains(photo.uuidString))
  }

  func testRoundTrip() throws {
    let book = Journal(
      current: Session(blocks: [Block(exercise: bench)]), notes: ["bench": "Set pin 2"])
    XCTAssertEqual(try JSONDecoder().decode(Journal.self, from: JSONEncoder().encode(book)), book)
    for unit in Unit.allCases {
      XCTAssertEqual(unit.display(unit.kilos(80)), 80, accuracy: 0.00001)
    }
  }
  func testConsecutiveWeeksAndGap() {
    var calendar = Calendar(identifier: .iso8601)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let sessions = [0, 1, 1, 2, 4].map {
      Session(start: when.addingTimeInterval(Double(-604800 * $0)))
    }
    let book = Journal(history: sessions)
    let stats = book.weekStats(now: when, calendar: calendar)
    XCTAssertEqual(stats.streak, 3)
    XCTAssertEqual(stats.count, 1)
    XCTAssertEqual(
      book.weekStats(now: when.addingTimeInterval(7 * 86400), calendar: calendar).streak, 3)
    XCTAssertEqual(
      book.weekStats(now: when.addingTimeInterval(14 * 86400), calendar: calendar).streak, 0)
  }
  func testCSV() {
    let session = Session(
      name: "=1,\"two\"",
      blocks: [Block(exercise: bench, sets: [Entry(kg: 25, reps: 5, done: true)])])
    let csv = Journal(history: [session]).csv
    XCTAssertTrue(csv.contains("\"'=1,\"\"two\"\"\""))
    XCTAssertTrue(csv.contains("25.0,5"))
  }
  func testLibrary() throws {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent()
    let data = try Data(contentsOf: root.appendingPathComponent("Resources/catalog.json"))
    let exercises = try JSONDecoder().decode([Exercise].self, from: data)
    XCTAssertEqual(exercises.count, 507)
    XCTAssertEqual(Set(exercises.map(\.id)).count, exercises.count)
    XCTAssertTrue(
      exercises.contains { $0.matches("RDL") && $0.name == "Barbell Romanian Deadlift" })
    for e in exercises {
      XCTAssertTrue(Exercise.groups.contains(e.category))
      XCTAssertTrue(
        FileManager.default.fileExists(
          atPath: root.appendingPathComponent("Resources/Art/" + e.id + ".png").path))
    }
  }
}

extension TrainingTests {
  func testAnalytics() {
    let bodyweight = Exercise(
      id: "push", name: "Push-Up", category: "Push", equipment: "Bodyweight", target: "Chest",
      metric: .reps, aliases: [])
    let blocks = [
      Block(
        exercise: bench,
        sets: [
          Entry(kg: 50, reps: 10, done: true), Entry(kg: 60, reps: 5, done: true, warmup: true),
        ]), Block(exercise: bodyweight, sets: [Entry(reps: 15, done: true)]),
    ]
    let book = Journal(
      history: [Session(start: when, blocks: blocks)], settings: Settings(unit: .kg))
    XCTAssertEqual(book.muscleSets(since: .distantPast).first?.value, 2)
    XCTAssertTrue(book.muscleSets(since: .distantFuture).isEmpty)
    XCTAssertEqual(
      book.series(
        grouping: .category, target: "Push", period: .month, calendar: .current, measure: .load
      ).first?.value, 500)
    XCTAssertEqual(
      book.series(
        grouping: .muscle, target: "Chest", period: .quarter, calendar: .current, measure: .reps
      ).first?.value, 25)
    XCTAssertEqual(
      book.series(target: "bench", period: .week, calendar: .current, measure: .sets).first?.value,
      1)
    XCTAssertTrue(book.series(target: "push", period: .year, calendar: .current).isEmpty)
    XCTAssertEqual(book.tracked.count, 2)
  }
}

extension TrainingTests {
  func testPlatePairsAndRemainder() {
    XCTAssertEqual(PlateLoad.calculate(total: 225, bar: 45, unit: .lb)?.plates, [45: 2])
    let load = PlateLoad.calculate(total: 61, bar: 20, unit: .kg)
    XCTAssertEqual(load?.plates, [20: 1])
    XCTAssertEqual(load?.unloaded, 1)
    XCTAssertNil(PlateLoad.calculate(total: 10, bar: 15, unit: .kg))
  }
}

extension TrainingTests {
  func testTimedSetRestartsAndOvertime() {
    var s = Entry(seconds: 30, started: when)
    XCTAssertEqual(s.elapsed(at: when.addingTimeInterval(-1)), 0)
    XCTAssertFalse(s.valid(for: .time))
    XCTAssertNil(s.next().started)
    var overtime = s
    s.stop(at: when.addingTimeInterval(47), cap: true)
    XCTAssertEqual(s.seconds, 30)
    XCTAssertTrue(s.valid(for: .time))
    overtime.stop(at: when.addingTimeInterval(47), cap: false)
    XCTAssertEqual(overtime.seconds, 47)
    var countUp = Entry(started: when)
    countUp.stop(at: when.addingTimeInterval(22), cap: true)
    XCTAssertEqual(countUp.seconds, 22)
  }

  func testMeasurementConversions() {
    var options = TrainingOptions()
    let waist = Measurement(
      kind: "Waist", value: options.storedValue(32, kind: "Waist", weight: .lb))
    XCTAssertEqual(waist.value, 81.28, accuracy: 0.0001)
    XCTAssertEqual(options.displayed(waist, weight: .kg), 32, accuracy: 0.0001)
    options.inches = false
    XCTAssertEqual(options.displayed(waist, weight: .lb), 81.28, accuracy: 0.0001)
    let fat = Measurement(kind: "Body Fat %", value: 15)
    XCTAssertEqual(options.displayed(fat, weight: .kg), 15)
    let weight = Measurement(
      kind: "Body Weight", value: options.storedValue(180, kind: "Body Weight", weight: .lb))
    XCTAssertEqual(options.displayed(weight, weight: .lb), 180, accuracy: 0.0001)
    XCTAssertEqual(options.displayed(weight, weight: .kg), 81.6466, accuracy: 0.0001)
  }

  func testGymSelectionAndExactPairs() {
    let gym = Gym(name: "Home", unit: .lb, bar: 45, plates: [45, 35])
    var settings = Settings(unit: .kg)
    settings.options.gyms = [gym]
    settings.options.selectedGym = gym.id
    XCTAssertEqual(settings.gym.name, "Home")
    let result = settings.gym.load(kg: Unit.lb.kilos(185))
    XCTAssertEqual(result?.plates, [35: 2])
    XCTAssertEqual(result?.unloaded ?? -1, 0, accuracy: 0.001)
    XCTAssertEqual(settings.gym.load(kg: Unit.lb.kilos(195))?.unloaded ?? -1, 10, accuracy: 0.001)
    settings.options.gyms.removeAll()
    XCTAssertEqual(settings.gym, Gym.standard(.kg))
    XCTAssertEqual(settings.gym.load(kg: 62.5)?.plates, [20: 1, 1.25: 1])
    XCTAssertNil(settings.gym.load(kg: 10))
  }

  func testReminderPreferences() {
    let session = Session(start: when)
    var log = Journal(restUntil: when, scheduled: [session])
    XCTAssertTrue(log.alerts.isEmpty)
    log.settings.options.reminders = true
    log.settings.options.restAlert = true
    XCTAssertEqual(log.alerts.count, 2)
    XCTAssertEqual(log.alerts.first?.fire, when)
    XCTAssertEqual(log.alerts.last?.fire, when.addingTimeInterval(-900))
    log.restUntil = nil
    XCTAssertEqual(log.alerts.map(\.id), [session.id.uuidString])
    log.scheduled = []
    XCTAssertTrue(log.alerts.isEmpty)
  }

  func testBackupKeepsLocalPhotosAndPermissions() throws {
    var source = Journal(
      current: Session(blocks: [Block(exercise: bench)]), notes: ["bench": "Level 3"],
      photos: ["source.jpg"])
    source.settings.options.restAlert = true
    let data = try JournalBackup(source, date: when).encoded()
    XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("source.jpg"))
    let backup = try JournalBackup.read(data)
    var device = Journal(photos: ["device.jpg"])
    device.settings.options.reminders = true
    let restored = backup.restoring(over: device)
    XCTAssertEqual(backup.created, when)
    XCTAssertEqual(restored.current, source.current)
    XCTAssertEqual(restored.notes, source.notes)
    XCTAssertEqual(restored.photos, device.photos)
    XCTAssertTrue(restored.settings.options.reminders)
    XCTAssertFalse(restored.settings.options.restAlert)
  }

  func testInvalidBackupRejectedBeforeReplacement() throws {
    let session = Session(blocks: [Block(exercise: bench)])
    let original = Journal(history: [session])
    var device = original
    func restore(_ data: Data) throws {
      let backup = try JournalBackup.read(data)
      device = backup.restoring(over: device)
    }
    let encoded = try JournalBackup(original).encoded()
    XCTAssertThrowsError(try restore(encoded.dropLast(8)))
    var invalid = Journal(history: [session, session])
    XCTAssertThrowsError(try restore(JournalBackup(invalid).encoded()))
    invalid.history.removeLast()
    invalid.history[0].blocks[0].exercise.artwork = "../image"
    XCTAssertThrowsError(try restore(JournalBackup(invalid).encoded()))
    XCTAssertEqual(device, original)
  }

  func testEarlierSettingsStillOpen() throws {
    let earlier = Settings(unit: .kg, monday: true)
    let bytes = try JSONEncoder().encode(earlier)
    let settings = try JSONDecoder().decode(Settings.self, from: bytes)
    XCTAssertEqual(settings.options.firstDay, 2)
    XCTAssertEqual(settings.unit, .kg)
    XCTAssertEqual(settings.options.timeStep, 15)
  }

  func testCompletedSetsKeepOriginalUnit() {
    let item = Block(exercise: bench, sets: [Entry(kg: 45, reps: 10, done: true)])
    var journal = Journal(current: Session(blocks: [item]), settings: Settings(unit: .kg))
    XCTAssertTrue(journal.finish())
    journal.settings.unit = .lb
    XCTAssertEqual(journal.history.first?.loggedUnit, .kg)
    XCTAssertEqual(journal.history.first?.blocks.first?.sets.first?.kg, 45)
  }
}
