import XCTest

@testable import SetlineCore

final class HistoryImportTests: XCTestCase {
  let bench = Exercise(
    id: "flat-barbell-bench-press", name: "Flat Barbell Bench Press",
    category: "Push", equipment: "Barbell", target: "Chest", metric: .weightReps,
    aliases: ["Bench Press"])
  let history = #"""
    {
      "workouts":[
        {"name":"Upper","date":"2025-03-03","unit":"lbs","note":"Short on time","durationMinutes":48,
         "exercises":[
            {"name":"Bench Press","notes":["Good start","One-off cue"],"pinnedNotes":["Pause","Lower slowly"],
             "sets":[{"weight":65,"reps":12,"type":"warm-up"},{"weight":115,"reps":6,"rpe":9.5,"note":"Slow finish"}]},
            {"name":"Bench Press","notes":["After rows"],"sets":[{"weight":105,"reps":8}]}
         ]},
        {"name":"Lower","date":"2025-03-04","time":"19:15","unit":"kg",
         "exercises":[{"name":"My leg exercise","pinnedNotes":["Low seat"],"sets":[{"weight":75,"reps":9}]}]},
        {"name":"Upper","date":"2025-03-03","time":"18:20","unit":"kg",
         "exercises":[{"name":"Bench Press","pinnedNotes":["Pause","Elbows"],"sets":[{"weight":57,"reps":5,"type":"dropset"}]}]}
      ]
    }
    """#
  func parse(_ string: String) throws -> SetlinePack {
    try SetlinePack.read(Data(string.utf8), library: [bench])
  }

  func testPromptExampleAndMarkdownFences() throws {
    let example = try XCTUnwrap(
      ChatHistory.prompt.split(whereSeparator: \.isNewline).first { $0.first == "{" })
    let pack = try parse("```json\n" + example + "\n```")
    let session = try XCTUnwrap(pack.workouts.first)
    XCTAssertEqual(session.start, try HistoryDate.local("2026-03-14", time: "18:30"))
    XCTAssertEqual(session.note, "Morning swim before lifting.")
    XCTAssertEqual(session.end, session.start.addingTimeInterval(2700))
    XCTAssertEqual(session.blocks[0].sets.first?.rpe, 9.5)
    XCTAssertEqual(session.blocks[0].pinnedAtFinish?.texts, ["Keep shoulder blades together."])
    XCTAssertEqual(session.blocks[0].note?.texts, ["Last set felt heavy."])
  }

  func testLocalDaysChronologyPinsAndPreviousSets() throws {
    let pack = try parse(history)
    let original = Journal(
      current: Session(name: "Live"), notes: [bench.id: NoteList(["Existing", "Pause"])])
    let plan = try ImportPlan(pack, into: original, catalog: [bench])
    XCTAssertEqual(plan.workoutNotes, 1)
    XCTAssertEqual(plan.exerciseNotes, 4)
    XCTAssertEqual(plan.pinnedCount, 3)
    let saved = plan.applying(to: original)
    XCTAssertEqual(saved.current, original.current)
    XCTAssertEqual(saved.history.map(\.name), ["Lower", "Upper", "Upper"])
    XCTAssertEqual(saved.notes[bench.id]?.texts, ["Existing", "Pause", "Elbows", "Lower slowly"])
    let first = try XCTUnwrap(saved.history.last)
    XCTAssertEqual(first.start, try HistoryDate.local("2025-03-03", time: "12:00"))
    XCTAssertEqual(first.note, "Short on time")
    XCTAssertEqual(
      first.blocks[0].note?.texts, ["Good start", "One-off cue", "Set 2 · Slow finish"])
    XCTAssertEqual(first.blocks[0].pinnedAtFinish?.texts, ["Pause", "Lower slowly"])
    XCTAssertEqual(first.blocks[1].note?.texts, ["After rows"])
    XCTAssertNil(first.blocks[1].pinnedAtFinish)
    XCTAssertEqual(first.blocks[0].sets[0].type, .warmup)
    XCTAssertEqual(first.blocks[0].sets[1].kg, 115 * 0.45359237, accuracy: 0.00001)
    XCTAssertEqual(saved.previous(for: bench)?.sets.first?.type, .dropset)
    XCTAssertEqual(saved.previous(for: bench)?.sets.first?.kg, 57)
    XCTAssertEqual(saved.history.first?.end, saved.history.first?.start)
    XCTAssertEqual(
      saved.monthStats(first.start, calendar: .current, now: try HistoryDate.local("2025-03-10"))
        .workouts, 3)
    XCTAssertTrue(saved.validForRestore)
    let again = try ImportPlan(parse(history), into: saved, catalog: [bench])
    XCTAssertEqual(again.skipped, 3)
    XCTAssertEqual(again.changes, 0)
    XCTAssertEqual(again.applying(to: saved), saved)
    let restored = try JournalBackup.read(JournalBackup(saved).encoded()).journal
    XCTAssertEqual(restored.notes, saved.notes)
    XCTAssertEqual(restored.history, saved.history)
    let csv = try parse(saved.csv)
    XCTAssertEqual(csv.workouts.last?.blocks[0].note, first.blocks[0].note)
    XCTAssertEqual(csv.workouts.last?.blocks[0].pinnedAtFinish, first.blocks[0].pinnedAtFinish)
    let redacted = saved.report(for: saved.history, includeNotes: false)
    XCTAssertFalse(
      redacted.contains("Slow finish") || redacted.contains("Pause")
        || redacted.contains("Short on time"))
  }

  func testChooseOnlySomeDaysAndMoveWithoutChangingDuration() throws {
    let pack = try parse(history)
    var draft = HistorySelection()
    let first = pack.workouts[0]
    draft.excluded = [pack.workouts[1].id, pack.workouts[2].id]
    let desired = try HistoryDate.local("2024-02-29", time: "23:45")
    draft.starts[first.id] = desired
    draft.keepPins = false
    let original = Journal(notes: [bench.id: "Keep me"])
    let plan = try ImportPlan(pack, into: original, catalog: [bench], selection: draft)
    XCTAssertEqual(plan.exercises.count, 0)
    XCTAssertEqual(plan.workouts.count, 1)
    XCTAssertEqual(plan.pinnedCount, 0)
    let result = plan.applying(to: original)
    XCTAssertEqual(result.history.first?.start, desired)
    XCTAssertEqual(result.history.first?.end, desired.addingTimeInterval(48 * 60))
    XCTAssertEqual(
      result.history.first?.blocks.first?.pinnedAtFinish?.texts, ["Pause", "Lower slowly"])
    XCTAssertEqual(result.notes, original.notes)
    XCTAssertEqual(result.overrides, original.overrides)
    XCTAssertEqual(pack.workouts.first?.start, try HistoryDate.local("2025-03-03"))
    draft.excluded.insert(first.id)
    XCTAssertEqual(
      try ImportPlan(pack, into: original, catalog: [bench], selection: draft).changes, 0)
  }

  func testDatedCSVWithNotesOnDifferentRows() throws {
    let csv = """
      Date,Time,Duration minutes,Workout,Exercise,Set,Weight,Unit,Reps,RPE,Workout note,Exercise note,Pinned note
      2025-01-02,07:15,40,Push,Bench Press,1,100,lb,8,7,,First,Brace
      2025-01-02,07:15,,Push,Bench Press,2,110,lb,6,9.5,"Morning, early",Second,Pause
      2025-01-02,07:15,,Push,Bench Press,3,95,lb,8,8,"Morning, early",Second,Pause
      """
    let pack = try parse(csv)
    let workout = try XCTUnwrap(pack.workouts.first)
    XCTAssertEqual(pack.workouts.count, 1)
    XCTAssertEqual(workout.note, "Morning, early")
    XCTAssertEqual(workout.completed, 3)
    XCTAssertEqual(workout.end, workout.start.addingTimeInterval(2400))
    XCTAssertEqual(workout.blocks.first?.note?.texts, ["First", "Second"])
    XCTAssertEqual(workout.blocks.first?.pinnedAtFinish?.texts, ["Brace", "Pause"])
    XCTAssertEqual(workout.blocks[0].sets[1].kg, 110 * 0.45359237, accuracy: 0.000001)
    XCTAssertEqual(workout.loggedUnit, .lb)
    let justDate = try parse("Date,Workout,Exercise,Reps\n2025-02-03,Pull,Body Row,10").workouts[0]
    XCTAssertEqual(justDate.start, try HistoryDate.local("2025-02-03"))
    let utc = try parse("Start,Workout,Exercise,Reps\n2025-02-03T01:00:00-05:00,Pull,Body Row,10")
      .workouts[0]
    XCTAssertEqual(utc.start, try Date("2025-02-03T06:00:00Z", strategy: .iso8601))
  }

  func testInvalidDateOrSetNeverImportsAPartialLog() throws {
    for invalid in [
      history.replacingOccurrences(of: "2025-03-04", with: "2025-02-29"),
      history.replacingOccurrences(of: "19:15", with: "24:01"),
      history.replacingOccurrences(of: "lbs", with: "stone"),
      history.replacingOccurrences(of: "9.5", with: "9.1"),
      history.replacingOccurrences(of: "\"unit\":\"lbs\",", with: ""),
      "Workout,Exercise,Reps\nDay,Row,8",
      "Date,Workout,Exercise,Reps\n2025-04-31,Pull,Row,8",
      "Date,Workout,Exercise,Weight,Reps\n2025-04-30,Pull,Row,90,8",
      "Date,Workout,Exercise,Reps\n2025-04-30,Push,Bench Press,8",
    ] { XCTAssertThrowsError(try parse(invalid), invalid) }
    let zone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
    XCTAssertThrowsError(try HistoryDate.local("2025-03-09", time: "02:15", zone: zone))
    XCTAssertEqual(
      try HistoryDate.local("2025-03-09", zone: zone),
      try Date("2025-03-09T16:00:00Z", strategy: .iso8601))
  }
  func testTimeDistanceCSVAndNoteVariants() throws {
    let pack = try parse(
      """
      Date,Workout,Exercise,Seconds,Meters,Set note
      2026-04-01,Conditioning,Shuttle drills,37,120,Test
      2026-04-01,Conditioning,Shuttle drills,41,120,Cool down
      """)
    let block = try XCTUnwrap(pack.workouts.first?.blocks.first)
    XCTAssertEqual(block.sets.last?.seconds, 41)
    XCTAssertEqual(block.sets.last?.meters, 120)
    XCTAssertEqual(block.note?.texts, ["Set 1 · Test", "Set 2 · Cool down"])
    let other = try parse(
      #"""
      {"workouts":[{"date":"2026-04-02","name":"Core","workout_note":"Day off work",
      "exercises":[{"name":"Side Plank","exercise_notes":["Steady","Good"],"pinned_note":"Breathe",
      "sets":[{"seconds":45,"notes":["Left side"]}]}]}]}
      """#)
    let session = try XCTUnwrap(other.workouts.first)
    XCTAssertEqual(session.note, "Day off work")
    XCTAssertEqual(session.blocks.first?.pinnedAtFinish?.texts, ["Breathe"])
    XCTAssertEqual(session.blocks.first?.note?.texts, ["Steady", "Good", "Set 1 · Left side"])
  }
}
