import XCTest

@testable import SetlineCore

final class WorkflowTests: XCTestCase {
  private let row = Exercise(
    id: "row", name: "Ring Row", category: "Pull", equipment: "Rings", target: "Back",
    metric: .reps, aliases: ["Inclined Row"], secondary: ["Biceps"])
  private let now = Date(timeIntervalSince1970: 1_772_107_200)
  private var catalog: [Exercise] {
    get throws {
      let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(
          "Resources/catalog.json")
      return try JSONDecoder().decode([Exercise].self, from: Data(contentsOf: url))
    }
  }
  func testRoutineOnlyTransferFiltersHistoryAndUnselectedExercises() throws {
    let library = try catalog
    let examples = Routine.examples(library)
    var upper = try XCTUnwrap(examples.first)
    upper.instructions = "Keep two reps in reserve."
    let other = try XCTUnwrap(examples.last)
    let first = try XCTUnwrap(upper.blocks.first?.exercise)
    let completed = Session(
      start: now, end: now.addingTimeInterval(60),
      blocks: [Block(exercise: row, sets: [Entry(reps: 8, done: true)])], note: "Private")
    var book = Journal(history: [completed], savedRoutines: [upper, other])
    book.notes[row.id] = "Not in this routine"
    book.notes[first.id] = "Pause"
    book.setRest(120, for: first)
    let pack = SetlinePack.export(
      book, exercises: [row], routines: book.routines, workouts: book.history, includeNotes: true)
    let received = try SetlinePack.read(pack.encoded(), library: library)
    let selected = received.routineSubset(into: Journal(), excluding: [other.id])
    XCTAssertEqual(selected.routines.map(\.id), [upper.id])
    XCTAssertEqual(selected.routines.first?.instructions, upper.instructions)
    XCTAssertEqual(Set(selected.exercises.map(\.id)), Set(upper.blocks.map(\.exercise.id)))
    XCTAssertEqual(Array(selected.cues.keys), [first.id])
    XCTAssertTrue(selected.workouts.isEmpty)
    let plan = try ImportPlan(selected, into: Journal(), catalog: library)
    let imported = plan.applying(to: Journal())
    XCTAssertTrue(imported.history.isEmpty)
    XCTAssertEqual(imported.routines.map(\.setCount), [upper.setCount])
    XCTAssertEqual(imported.rest(for: first), 120)
    XCTAssertNil(imported.overrides[row.id])
    XCTAssertTrue(selected.routineSubset(into: imported).routines.isEmpty)
    let none = received.routineSubset(into: imported, excluding: [other.id])
    XCTAssertTrue(none.exercises.isEmpty && none.cues.isEmpty && none.routines.isEmpty)
  }

  func testRoutineExportDefaultPrivacyAndDuplicateName() throws {
    let plan = Routine(name: "Pull A", blocks: [Block(exercise: row)], instructions: "Private")
    var book = Journal(savedRoutines: [plan])
    book.notes[row.id] = "Private"
    let pack = SetlinePack.export(book, routines: [plan])
    let received = try SetlinePack.read(pack.encoded(), library: [])
    XCTAssertTrue(received.cues.isEmpty)
    XCTAssertNil(received.routines.first?.instructions)
    var existing = plan
    existing.id = UUID()
    existing.name = "PULL-A"
    let filtered = received.routineSubset(into: Journal(savedRoutines: [existing]))
    XCTAssertTrue(filtered.routines.isEmpty && filtered.exercises.isEmpty)
  }

  func testExampleMigrationAndFreshStart() throws {
    let library = try catalog
    var log = Journal()
    log.installExamplesIfNeeded(library)
    XCTAssertEqual(log.routines.map(\.setCount), [16, 14])
    let routine = try XCTUnwrap(log.routines.first)
    XCTAssertTrue(log.start(routine, at: now))
    let current = try XCTUnwrap(log.current)
    XCTAssertFalse(log.start(routine))
    XCTAssertEqual(current.routineID, routine.id)
    XCTAssertNotEqual(current.blocks.first?.sets.first?.id, routine.blocks.first?.sets.first?.id)
    XCTAssertTrue(current.working.isEmpty)
    XCTAssertFalse(log.finish())
    log.routines = []
    log.installExamplesIfNeeded(library)
    XCTAssertTrue(log.routines.isEmpty)
  }

  func testReplaceAndFinishEitherKeepsOrUpdatesTheSameRoutine() throws {
    let first = Block(exercise: row, sets: [Entry(reps: 8), Entry(reps: 7)])
    let second = Block(exercise: row, sets: [Entry(reps: 12)])
    let routine = Routine(name: "Pull", blocks: [first, second], instructions: "Start with rows")
    let replacement = try XCTUnwrap(try catalog.first { $0.id == "flat-barbell-bench-press" })
    let last = Block(exercise: replacement, sets: [Entry(kg: 60, reps: 9, done: true, rpe: 8)])
    var book = Journal(
      history: [Session(start: now.addingTimeInterval(-3600), blocks: [last])],
      savedRoutines: [routine])
    book.notes[row.id] = "Old cue"
    book.notes[replacement.id] = "New cue"
    book.setRest(120, for: replacement)
    XCTAssertTrue(book.start(routine, at: now))
    let original = try XCTUnwrap(book.current?.blocks.first)
    book.replaceExercise(original.id, with: replacement)
    let swap = try XCTUnwrap(book.current?.blocks.first)
    XCTAssertEqual(swap.sets.count, 2)
    XCTAssertEqual(swap.sets.first?.kg, 60)
    XCTAssertEqual(swap.sets.first?.rpe, 8)
    XCTAssertEqual(swap.sets.last?.reps, 0)
    XCTAssertFalse(swap.sets[0].done)
    XCTAssertNotNil(book.pendingRoutineUpdate)
    XCTAssertFalse(book.finish(updatingRoutine: true))
    XCTAssertEqual(book.routines, [routine])
    book.mark(swap.id, swap.sets[0].id, now: now)
    XCTAssertEqual(book.restUntil, now.addingTimeInterval(120))
    book.current?.blocks[0].note = "Just today"
    book = try JSONDecoder().decode(Journal.self, from: JSONEncoder().encode(book))
    var keep = book
    XCTAssertTrue(keep.finish(at: now))
    XCTAssertEqual(keep.routines, [routine])
    XCTAssertTrue(book.finish(at: now, updatingRoutine: true))
    XCTAssertEqual(book.history, keep.history)
    XCTAssertEqual(book.history[0].blocks.count, 1)
    XCTAssertEqual(book.history[0].blocks[0].sets.count, 1)
    XCTAssertEqual(book.history[0].blocks[0].note, "Just today")
    XCTAssertEqual(book.history[0].blocks[0].pinnedAtFinish, "New cue")
    XCTAssertEqual(book.notes[row.id], "Old cue")
    XCTAssertNil(book.restUntil)
    XCTAssertEqual(book.routines.count, 1)
    let updated = book.routines[0]
    XCTAssertTrue(updated.valid)
    XCTAssertEqual(updated.id, routine.id)
    XCTAssertEqual(updated.name, routine.name)
    XCTAssertEqual(updated.instructions, routine.instructions)
    XCTAssertEqual(updated.blocks[1], second)
    XCTAssertEqual(updated.blocks[0].exercise.id, replacement.id)
    XCTAssertEqual(updated.blocks[0].sets.count, 2)
    XCTAssertNil(updated.blocks[0].sets[0].rpe)
    XCTAssertTrue(book.start(updated))
    XCTAssertNil(book.pendingRoutineUpdate)
    XCTAssertEqual(book.current?.blocks[0].exercise.id, replacement.id)
  }

  func testRoutinePromptFollowsListEditsOnlyAndNeverRecreatesADeletedRoutine() throws {
    let routine = try XCTUnwrap(Routine.examples(try catalog).first)
    var book = Journal(savedRoutines: [routine])
    XCTAssertTrue(book.start(routine, at: now))
    book.current?.blocks[0].sets[0] = Entry(kg: 90, reps: 4, done: true, rpe: 8)
    XCTAssertNil(book.pendingRoutineUpdate)
    book.current?.blocks.append(Block(exercise: row))
    XCTAssertEqual(book.pendingRoutineUpdate?.blocks.last?.exercise, row)
    book.current?.blocks.removeLast()
    XCTAssertNil(book.pendingRoutineUpdate)
    book.current?.blocks.swapAt(0, 1)
    XCTAssertEqual(book.pendingRoutineUpdate?.blocks[0], routine.blocks[1])
    book.current?.blocks.removeFirst()
    XCTAssertEqual(book.pendingRoutineUpdate?.blocks.count, routine.blocks.count - 1)
    book.routines = []
    XCTAssertNil(book.pendingRoutineUpdate)
    XCTAssertFalse(book.finish(updatingRoutine: true))
    XCTAssertNotNil(book.current)
    XCTAssertTrue(book.finish())
    XCTAssertTrue(book.routines.isEmpty)
  }

  func testCommonSearchesStartWithFamiliarLiftsAndRespectSpecificQueries() throws {
    let items = Journal().library(try catalog)
    let index = ExerciseSearch(items: items)
    XCTAssertEqual(index.results(for: ""), items)
    let bench = index.results(for: "bench press")
    XCTAssertEqual(
      Array(bench.prefix(4)).map(\.id),
      [
        "flat-barbell-bench-press",
        "flat-dumbbell-bench-press", "incline-barbell-bench-press-30",
        "incline-dumbbell-bench-press",
      ])
    XCTAssertEqual(index.results(for: "press BENCH barbell").first?.id, "flat-barbell-bench-press")
    XCTAssertEqual(
      index.results(for: "kettlebell bench press").first?.id, "double-kettlebell-bench-press")
    XCTAssertEqual(index.results(for: "RDL").first?.id, "barbell-romanian-deadlift")
    XCTAssertEqual(
      index.results(for: "Cable Twist (Down to up)").first?.id, "low-to-high-cable-wood-chop")
    XCTAssertEqual(
      index.results(for: "Cable Twist (Up to down)").first?.id, "high-to-low-cable-wood-chop")
    XCTAssertEqual(
      index.results(for: "Seated Cable Row - V Grip (Cable)").first?.id,
      "close-grip-seated-cable-row")
    XCTAssertEqual(index.results(for: "squat").first?.id, "high-bar-barbell-back-squat")
    XCTAssertEqual(Set(bench.map(\.id)), Set(items.filter { $0.matches("bench press") }.map(\.id)))
  }
  func testSearchRanksCompletedWorkoutsOnceAndBreaksTiesByRecency() throws {
    let items = try catalog
    let first = try XCTUnwrap(items.first { $0.id == "incline-dumbbell-bench-press" })
    let other = try XCTUnwrap(items.first { $0.id == "flat-barbell-bench-press" })
    let entry = Entry(kg: 20, reps: 5, done: true)
    let earlier = Session(
      start: now.addingTimeInterval(-1000), blocks: [Block(exercise: first, sets: [entry])])
    let recent = Session(
      start: now,
      blocks: [Block(exercise: other, sets: [entry]), Block(exercise: other, sets: [entry])])
    var history = [earlier, recent]
    XCTAssertEqual(
      ExerciseSearch(items: items, history: history).results(for: "bench press").first?.id, other.id
    )
    history.append(Session(start: now.addingTimeInterval(-2000), blocks: earlier.blocks))
    let index = ExerciseSearch(items: items, history: history)
    XCTAssertEqual(index.results(for: "bench press").first?.id, first.id)
    XCTAssertEqual(index.results(for: other.name).first?.id, other.id)
  }
  func testSearchAcrossTheCatalogAndCustomMovements() throws {
    let items = try catalog
    let custom = Exercise(
      id: "my-rows", name: "Seated Training Band Rows", category: "Pull",
      equipment: "Resistance band", target: "Back", metric: .reps, aliases: ["Home rowing drill"])
    let search = ExerciseSearch(items: items + [custom])
    for item in items + [custom] {
      XCTAssertEqual(search.results(for: item.name).first?.id, item.id, item.name)
    }
    let examples = [
      "chest": "flat-barbell-bench-press", "RDL": "barbell-romanian-deadlift",
      "KB swings": "two-hand-kettlebell-swing", "pushups": "standard-floor-push-up",
      "pull ups": "overhand-bodyweight-pull-up", "planks": "forearm-front-plank",
      "running": "outdoor-easy-run", "DB curls": "standing-dumbbell-biceps-curl",
      "lat pulldown": "wide-grip-cable-lat-pulldown", "squats": "high-bar-barbell-back-squat",
      "leg press": "45-sled-leg-press", "hip thrust": "bench-supported-barbell-hip-thrust",
      "benchpress": "flat-barbell-bench-press", "home rowing drill": custom.id,
      "cable row": "close-grip-seated-cable-row", "swimming": "freestyle-lap-swim",
      "resistance bands": "resistance-band-pull-apart",
    ]
    for (query, id) in examples {
      XCTAssertEqual(search.results(for: query).first?.id, id, query)
    }
    XCTAssertTrue(search.results(for: "RDL").allSatisfy { $0.name.contains("Deadlift") })
    XCTAssertTrue(search.results(for: "cardio").first?.category == "Conditioning")
  }
  func testExploreSessionsResolveTheWholeSelector() throws {
    let items = DiscoverRoutine.library(try catalog)
    XCTAssertEqual(items.count, 37)
    XCTAssertEqual(Set(items.map(\.id)).count, items.count)
    for item in items {
      XCTAssertTrue(item.routine.valid, item.id)
      XCTAssertTrue(item.routine.blocks.flatMap(\.sets).allSatisfy { !$0.done && $0.rpe == nil })
    }
    XCTAssertEqual(items.flatMap { $0.routine.blocks }.count, 150)
  }

  func testPinnedAndSessionNotesNeverBleedIntoOtherBlocks() throws {
    let a = Block(exercise: row, sets: [Entry(reps: 7, done: true, rpe: 8.5)])
    let b = Block(exercise: row, sets: [Entry(reps: 10, done: true)])
    let session = Session(start: now, blocks: [a, b])
    var log = Journal(current: session, notes: [row.id: "Pinned"])
    log.setSessionNote("Overall", sessionID: session.id)
    log.setSessionNote("First only", sessionID: session.id, blockID: a.id)
    XCTAssertTrue(log.finish(at: now.addingTimeInterval(120)))
    log.notes[row.id] = "Revised"
    log.setSessionNote("Afterwards", sessionID: session.id, blockID: b.id)
    let saved = try XCTUnwrap(log.history.first)
    XCTAssertEqual(saved.blocks.map(\.pinnedAtFinish), ["Pinned", "Pinned"])
    XCTAssertEqual(saved.blocks.map(\.note), ["First only", "Afterwards"])
    XCTAssertEqual(saved.note, "Overall")
    let next = saved.repeated(at: now)
    XCTAssertNil(next.note)
    XCTAssertTrue(next.blocks.allSatisfy { $0.note == nil && $0.pinnedAtFinish == nil })
    XCTAssertFalse(next.blocks.flatMap(\.sets).contains { $0.done || $0.rpe != nil })
    let text = log.report(for: log.history)
    for term in ["Pinned", "8.5 RPE", "Overall", "First only", "Afterwards"] {
      XCTAssertTrue(text.contains(term))
      if term != "8.5 RPE" {
        XCTAssertFalse(log.report(for: log.history, includeNotes: false).contains(term))
      }
    }
    XCTAssertFalse(text.contains("Revised"))
  }

  func testPreviousSetsByDateWarmupAndAdditionalTarget() throws {
    let old = Session(
      start: now.addingTimeInterval(-7200),
      blocks: [Block(exercise: row, sets: [Entry(reps: 55, done: true)])])
    let working = [5, 6, 7, 9].map { Entry(reps: $0, done: true, rpe: 7) }
    let first = Entry(reps: 2, done: true, warmup: true)
    let recent = Session(
      start: now.addingTimeInterval(-3600), blocks: [Block(exercise: row, sets: [first] + working)])
    var log = Journal(history: [old, recent])
    XCTAssertEqual(log.previous(for: row, before: recent.start)?.sets.first?.reps, 55)
    let block = log.newBlock(row)
    XCTAssertEqual(block.sets.map(\.reps), [5, 6, 7])
    log.current = Session(start: now, blocks: [block])
    log.addSet(to: block.id)
    let new = try XCTUnwrap(log.current?.blocks.first?.sets.last)
    XCTAssertEqual(new.reps, 9)
    XCTAssertEqual(new.rpe, 7)
    XCTAssertFalse(new.done)
    XCTAssertTrue(row.matches("biceps ring"))
  }

  func testExerciseTimerAndMusclesDependOnSetCompletion() {
    var movement = row
    movement.restSeconds = 55
    let work = Entry(reps: 10, rpe: 9.5)
    let block = Block(exercise: movement, sets: [work])
    var log = Journal(current: Session(blocks: [block]))
    XCTAssertEqual(log.current?.muscles, [])
    log.mark(block.id, work.id, now: now)
    XCTAssertEqual(log.restUntil, now.addingTimeInterval(55))
    XCTAssertEqual(log.current?.muscles, ["Back", "Biceps"])
    log.mark(block.id, work.id, now: now)
    XCTAssertNil(log.restUntil)
    movement.restSeconds = 0
    log.saveExercise(movement)
    log.mark(block.id, work.id, now: now)
    XCTAssertNil(log.restUntil)
    XCTAssertFalse(Entry(reps: 4, rpe: 8.25).valid(for: .reps))
    XCTAssertFalse(Entry(reps: 4, rpe: 10.5).valid(for: .reps))
  }

  func testHevyCSVTemplatesImportOnce() throws {
    let text = """
      title,start_time,end_time,description,exercise_title,exercise_notes,set_index,set_type,weight_lbs,reps,rpe
      TEMPLATE - Sample - NOT COMPLETED,2025-01-10 09:00:00,2025-01-10 09:01:00,Setup,Bench Press (Barbell),REST: 75 seconds,0,normal,0,7,
      Sample,2025-01-09 09:00:00,2025-01-09 09:42:00,"Session, early",Bench Press (Barbell),Smooth,0,warmup,0,5,
      Sample,2025-01-09 09:00:00,2025-01-09 09:42:00,,Bench Press (Barbell),,1,dropset,100,5,8.5
      """
    let library = try catalog
    let pack = try SetlinePack.read(Data(text.utf8), library: library)
    let plan = try ImportPlan(pack, into: Journal(), catalog: library)
    XCTAssertEqual(plan.routines.count, 1)
    XCTAssertEqual(plan.workouts.count, 1)
    XCTAssertEqual(plan.cues.count, 1)
    XCTAssertEqual(plan.edited.first?.restSeconds, 75)
    let workout = try XCTUnwrap(plan.workouts.first)
    XCTAssertEqual(workout.note, "Session, early")
    XCTAssertEqual(workout.blocks.count, 1)
    XCTAssertEqual(workout.routineID, plan.routines.first?.id)
    XCTAssertEqual(workout.blocks.first?.sets.map(\.type), [.warmup, .dropset])
    XCTAssertEqual(workout.blocks.first?.sets.first?.zeroLoad, true)
    XCTAssertEqual(workout.working.first?.rpe, 8.5)
    XCTAssertEqual(workout.load, 226.796185, accuracy: 0.00001)
    XCTAssertNil(plan.routines.first?.blocks.first?.sets.first?.zeroLoad)
    let after = plan.applying(to: Journal())
    let twice = try SetlinePack.read(Data(text.utf8), library: after.library(library))
    XCTAssertEqual(try ImportPlan(twice, into: after, catalog: library).changes, 0)
    XCTAssertEqual(try SetlinePack.read(pack.encoded(), library: library), pack)
  }

  func testPortableAndCSVPrivacyAndRoundTrip() throws {
    let entry = Entry(reps: 12, done: true, rpe: 6.5)
    let block = Block(
      exercise: row, sets: [entry], note: "=secret, \"quoted\"\nsecond line",
      pinnedAtFinish: "secret cue")
    let s = Session(
      start: now, end: now.addingTimeInterval(50), blocks: [block], note: "secret workout")
    let log = Journal(
      history: [s], notes: [row.id: "secret pin"], photos: ["private.jpg"],
      profileName: "private name")
    let portable = SetlinePack.export(log, exercises: [row], workouts: log.history)
    let plain = String(decoding: try portable.encoded(), as: UTF8.self)
    XCTAssertFalse(plain.contains("secret"))
    XCTAssertFalse(plain.contains("private"))
    XCTAssertFalse(SetlineCSV.workouts(log.history, includeNotes: false).contains("secret"))
    let csv = try SetlinePack.read(Data(log.csv.utf8), library: [row])
    XCTAssertEqual(csv.workouts.first?.blocks.first?.note, block.note)
    XCTAssertEqual(csv.workouts.first?.blocks.first?.sets.first?.rpe, 6.5)
    XCTAssertEqual(csv.workouts.first?.note, s.note)
    let all = SetlinePack.export(log, exercises: [row], workouts: [s], includeNotes: true)
    let imported = try SetlinePack.read(Data(SetlineCSV.library(all).utf8), library: [])
    XCTAssertEqual(imported.exercises, [row])
    XCTAssertEqual(imported.cues, log.notes)
  }

  func testLibraryConflictsAndInvalidData() throws {
    var local = Journal(notes: [row.id: "keep"])
    var other = row
    other.name = "New Row"
    let pack = SetlinePack(exercises: [other], cues: [row.id: "replacement"])
    let plan = try ImportPlan(pack, into: local, catalog: [row])
    XCTAssertEqual(plan.changes, 0)
    let update = try ImportPlan(pack, into: local, catalog: [row], updateMatches: true)
    local = update.applying(to: local)
    XCTAssertEqual(local.notes[row.id], "keep")
    XCTAssertTrue(local.overrides[row.id]?.aliases.contains(row.name) == true)
    for text in [
      "name,track\n\"Unclosed,reps", "exercise,category\nPress,Unknown", "name,name\nX,X",
      "name,rest seconds\nPress,99999", "name,id\nRow,../row", "{}",
    ] {
      XCTAssertThrowsError(try SetlinePack.read(Data(text.utf8), library: [row]), text)
    }
    XCTAssertThrowsError(try SetlinePack.read(JournalBackup(local).encoded(), library: [row]))
  }

  func testTrendRangesRestDaysAndWeeklyDuration() {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    let day = calendar.date(from: DateComponents(year: 2025, month: 1, day: 10, hour: 16))!
    let block = Block(
      exercise: row, sets: [Entry(reps: 12, done: true), Entry(reps: 7, done: true, warmup: true)])
    let first = Session(start: day.addingTimeInterval(-3600), end: day, blocks: [block])
    let second = Session(
      start: day.addingTimeInterval(-7200), end: day.addingTimeInterval(-5400), blocks: [block])
    let log = Journal(history: [first, second])
    let stats = log.monthStats(day, calendar: calendar, now: day)
    XCTAssertEqual(stats.workouts, 2)
    XCTAssertEqual(stats.rest, 9)
    let week = log.graph(.duration, range: .quarter, calendar: calendar, now: day)
    XCTAssertEqual(week.count, 13)
    XCTAssertEqual(week.last?.value, 1.5)
    XCTAssertEqual(log.graph(.reps, range: .all, calendar: calendar, now: day).last?.value, 24)
    XCTAssertEqual(log.graph(.sets, range: .year, calendar: calendar, now: day).count, 12)
  }
}
