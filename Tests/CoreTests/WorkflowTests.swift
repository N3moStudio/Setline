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
