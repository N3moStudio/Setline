import Foundation
import XCTest

@testable import SetlineCore

final class SessionEditTests: XCTestCase {
  private let now = Date(timeIntervalSince1970: 1_777_777_777.5)
  private let press = Exercise(
    id: "bench", name: "Bench Press", category: "Push", equipment: "Barbell",
    target: "Chest", metric: .weightReps, aliases: [])
  private let run = Exercise(
    id: "run", name: "Running", category: "Conditioning", equipment: "Treadmill",
    target: "Legs", metric: .distanceTime, aliases: [])
  private let row = Exercise(
    id: "bench-supported-single-arm-dumbbell-row", name: "Dumbbell Row",
    category: "Pull", equipment: "Dumbbells", target: "Back", metric: .weightReps, aliases: [])

  private var sample: Session {
    Session(
      start: now.addingTimeInterval(-7200), end: now.addingTimeInterval(-6000.25),
      name: "Upper",
      blocks: [
        Block(
          exercise: press, sets: [Entry(kg: 42.75, reps: 8, done: true, rpe: 8)],
          note: NoteList(["Slow", "Clean"]), pinnedAtFinish: "Old pin", loggedWeightUnit: .kg)
      ], loggedUnit: .lb, note: "Morning", routineID: UUID())
  }

  func testEditingPreservesIdentityNotesAndLiveStateWhileRecomputingStats() throws {
    let saved = sample
    var log = Journal(
      history: [saved], current: Session(), notes: [press.id: "New pin"],
      restUntil: now.addingTimeInterval(90), scheduled: [Session()],
      savedRoutines: [Routine.from(saved)])
    log.setRest(95, for: press)
    var edit = SessionEdit(editing: saved)
    edit.session.blocks[0].sets[0].kg = 45.25
    edit.session.blocks[0].sets[0].rpe = 9.5
    edit.session.blocks[0].sets[0].reps = 6
    edit.session.blocks[0].sets.append(Entry(kg: 20, reps: 10, warmup: true))
    XCTAssertEqual(log.history, [saved])
    var result = try edit.applying(to: log, now: now)
    XCTAssertEqual(result.history.count, 1)
    let history = try XCTUnwrap(result.history.popLast())
    XCTAssertEqual(history.id, saved.id)
    XCTAssertEqual(history.start, saved.start)
    XCTAssertEqual(history.end, saved.end)
    XCTAssertEqual(history.name, saved.name)
    XCTAssertEqual(history.note, saved.note)
    XCTAssertEqual(history.routineID, saved.routineID)
    XCTAssertEqual(history.loggedUnit, .lb)
    XCTAssertEqual(history.blocks[0].loggedWeightUnit, .kg)
    XCTAssertEqual(history.blocks[0].id, saved.blocks[0].id)
    XCTAssertEqual(history.blocks[0].note, saved.blocks[0].note)
    XCTAssertEqual(history.blocks[0].pinnedAtFinish, "Old pin")
    XCTAssertEqual(history.blocks[0].sets[0].id, saved.blocks[0].sets[0].id)
    XCTAssertEqual(history.blocks[0].sets[0].rpe, 9.5)
    XCTAssertEqual(history.completed, 2)
    XCTAssertEqual(history.load, 45.25 * 6)
    result.history = [saved]
    XCTAssertEqual(result, log)
  }

  func testCalendarEntryKeepsDateAndMixedUnitsAndRoundTrips() throws {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
    let date = try XCTUnwrap(cal.date(from: DateComponents(year: 2026, month: 3, day: 8)))
    var log = Journal(history: [sample], current: Session(), notes: [press.id: "Today only"])
    log.settings.setWeightUnit(.kg, for: press)
    var edit = SessionEdit(on: date, unit: .lb, calendar: cal, now: now)
    XCTAssertTrue(cal.isDate(edit.session.start, inSameDayAs: date))
    XCTAssertEqual(cal.component(.hour, from: edit.session.start), 12)
    edit.duration = 1234
    edit.add(press, settings: log.settings)
    edit.add(run, settings: log.settings)
    edit.session.blocks[0].sets = [Entry(kg: 30.25, reps: 8, rpe: 6.5)]
    edit.session.blocks[1].sets = [Entry(seconds: 540, meters: 1500.5)]
    edit.session.blocks[1].note = NoteList(["Tempo", " "])
    let updated = try edit.applying(to: log, now: now)
    let saved = try XCTUnwrap(updated.history.last)
    XCTAssertEqual(updated.current, log.current)
    XCTAssertEqual(saved.id, edit.id)
    XCTAssertEqual(saved.name, "Quick Workout")
    XCTAssertEqual(saved.duration, 1234)
    XCTAssertEqual(saved.blocks[0].loggedWeightUnit, .kg)
    XCTAssertNil(saved.blocks[0].pinnedAtFinish)
    XCTAssertNil(saved.blocks[1].loggedWeightUnit)
    XCTAssertEqual(saved.blocks[1].note, "Tempo")
    XCTAssertEqual(saved.completed, 2)
    let pack = SetlinePack.export(updated, workouts: [saved], includeNotes: true)
    let imported = try SetlinePack.read(pack.encoded(), library: [press, run])
    XCTAssertEqual(imported.workouts, [saved])
    XCTAssertThrowsError(try edit.applying(to: updated, now: now))
  }

  func testCalendarEntryDefaultsToPerSideAndReplacementUsesNewExercise() throws {
    let log = Journal()
    var edit = SessionEdit(on: now, unit: .kg, calendar: .current, now: now)
    edit.add(row, settings: log.settings)
    XCTAssertTrue(edit.session.blocks[0].sets[0].countsPerSide)
    edit.session.blocks[0].sets[0].kg = 40
    edit.session.blocks[0].sets[0].reps = 10
    let result = try edit.applying(to: log, now: now)
    let saved = try XCTUnwrap(result.history.first)
    XCTAssertEqual(saved.totalReps, 20)
    XCTAssertEqual(saved.completed, 1)
    XCTAssertEqual(saved.load, 800)
    XCTAssertEqual(saved.blocks[0].sets[0].reps, 10)

    edit.add(press, settings: log.settings, replacing: edit.session.blocks[0].id)
    XCTAssertFalse(edit.session.blocks[0].sets[0].countsPerSide)
    edit.add(row, settings: log.settings, replacing: edit.session.blocks[0].id)
    XCTAssertTrue(edit.session.blocks[0].sets[0].countsPerSide)
  }

  func testEditingAnOlderUnilateralWorkoutKeepsItsOriginalTotals() throws {
    var saved = sample
    saved.blocks[0].exercise = row
    let log = Journal(history: [saved])
    var edit = SessionEdit(editing: saved)
    edit.session.note = "Updated"
    let old = saved.blocks[0].sets[0]
    let changed = try edit.applying(to: log, now: now)
    XCTAssertEqual(changed.history[0].blocks[0].sets[0], old)
    XCTAssertEqual(changed.history[0].totalReps, 8)
    XCTAssertEqual(changed.history[0].load, 42.75 * 8)

    var second = old.nextForLogging(row, sameBlock: true)
    XCTAssertTrue(second.countsPerSide)
    XCTAssertEqual(second.reps, 0)
    XCTAssertEqual(second.kg, old.kg)
    second.reps = 10
    edit.session.blocks[0].sets.append(second)
    let mixed = try edit.applying(to: log, now: now)
    XCTAssertEqual(mixed.history[0].completed, 2)
    XCTAssertEqual(mixed.history[0].totalReps, 28)
    XCTAssertEqual(mixed.history[0].load, 42.75 * 28)

    // An explicit choice of Total is different from a legacy count with no flag.
    edit.session.blocks[0].sets[1].repsPerSide = false
    let corrected = try edit.applying(to: log, now: now)
    XCTAssertEqual(corrected.history[0].totalReps, 18)
    XCTAssertEqual(corrected.history[0].load, 42.75 * 18)
    let next = corrected.history[0].blocks[0].sets[1].nextForLogging(row, sameBlock: true)
    XCTAssertEqual(next.repsPerSide, false)
    XCTAssertEqual(next.reps, 10)
    XCTAssertEqual(log.history, [saved])
  }

  func testDateMoveResortsAndUpdatesPreviousWithoutDuplicating() throws {
    let session = sample
    var second = sample
    second.start = now.addingTimeInterval(-86400)
    second.end = second.start.addingTimeInterval(60)
    second.blocks[0].sets[0].reps = 10
    let log = Journal(history: [session, second])
    var edit = SessionEdit(editing: session)
    edit.session.start = now.addingTimeInterval(-172800)
    edit.duration = 3600
    let updated = try edit.applying(to: log, now: now)
    XCTAssertEqual(updated.history.map(\.id), [second.id, session.id])
    XCTAssertEqual(updated.history.last?.end, edit.session.start.addingTimeInterval(3600))
    XCTAssertEqual(updated.previous(for: press)?.sets.first?.reps, 10)
    edit.session.start = second.start
    edit.session.name = " upper "
    XCTAssertThrowsError(try edit.applying(to: log, now: now)) {
      XCTAssertEqual($0 as? SessionEdit.Issue, .duplicate)
    }
  }

  func testRefusesStaleOrInvalidEdits() throws {
    let session = sample
    let log = Journal(history: [session])
    var edit = SessionEdit(editing: session)
    var concurrent = log
    concurrent.history[0].note = "Changed during edit"
    XCTAssertThrowsError(try edit.applying(to: concurrent, now: now))
    XCTAssertThrowsError(try edit.applying(to: Journal(), now: now))
    for duration in [-1, .infinity, .nan, 7201] {
      edit.duration = duration
      XCTAssertThrowsError(try edit.applying(to: log, now: now))
    }
    edit.duration = 0
    for bad in [
      Entry(kg: 50), Entry(reps: 5), Entry(kg: 25, reps: 5, rpe: 9.3),
      Entry(kg: 25, reps: 5, started: now), Entry(kg: .nan, reps: 8),
    ] {
      edit.session.blocks[0].sets = [bad]
      XCTAssertThrowsError(try edit.applying(to: log, now: now))
    }
    edit.session.blocks[0].sets = [Entry(reps: 5, zeroLoad: true)]
    XCTAssertNoThrow(try edit.applying(to: log, now: now))
    edit.session.blocks[0].sets.removeAll()
    XCTAssertThrowsError(try edit.applying(to: log, now: now))
    edit.session.blocks.removeAll()
    XCTAssertThrowsError(try edit.applying(to: log, now: now))
  }

  func testReplacementNeverTransfersWeightOrPinsAndCleansUpLoneLinks() throws {
    var session = sample
    session.blocks.append(Block(exercise: press, sets: [Entry(kg: 40, reps: 6, done: true)]))
    let first = session.blocks[0].id
    session.blocks.link(first, with: session.blocks[1].id)
    let log = Journal(history: [session])
    var edit = SessionEdit(editing: session)
    edit.add(run, settings: log.settings, replacing: first)
    let replacement = edit.session.blocks[0]
    XCTAssertNil(replacement.note)
    XCTAssertNil(replacement.pinnedAtFinish)
    XCTAssertEqual(replacement.supersetID, session.blocks[0].supersetID)
    XCTAssertEqual(replacement.sets[0].kg, 0)
    edit.session.blocks[0].sets = [Entry(seconds: 240, meters: 600)]
    edit.session.blocks.removeLast()
    let result = try edit.applying(to: log, now: now)
    XCTAssertNil(result.history[0].blocks[0].supersetID)
    XCTAssertEqual(result.history[0].blocks[0].exercise, run)
  }
}
