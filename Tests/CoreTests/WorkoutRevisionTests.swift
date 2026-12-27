import XCTest

@testable import SetlineCore

final class WorkoutRevisionTests: XCTestCase {
  let bench = Exercise(
    id: "bench", name: "Bench Press", category: "Push", equipment: "Barbell",
    target: "Chest", metric: .weightReps, aliases: ["Bench"])
  let start = Date(timeIntervalSince1970: 1_765_000_000)

  func workout(_ kg: Double, reps: Int = 5, offset: TimeInterval = 0) -> Session {
    let date = start.addingTimeInterval(offset)
    return Session(
      start: date, end: date.addingTimeInterval(500),
      blocks: [
        Block(exercise: bench, sets: [Entry(kg: kg, reps: reps, done: true)])
      ])
  }

  func testPauseFreezesWorkoutAndTimedEntriesAcrossRelaunch() throws {
    var active = workout(50)
    active.end = nil
    let block = active.blocks[0]
    active.blocks[0].sets.append(Entry(started: start.addingTimeInterval(40)))
    active.togglePause(at: start.addingTimeInterval(60))
    var book = Journal(current: active)
    book.mark(block.id, block.sets[0].id)
    XCTAssertEqual(book.current, active)
    book = try JournalBackup.read(JournalBackup(book).encoded()).journal
    XCTAssertEqual(book.current?.activeSeconds(at: start.addingTimeInterval(200)), 60)
    book.current?.togglePause(at: start.addingTimeInterval(200))
    XCTAssertEqual(book.current?.blocks[0].sets[1].elapsed(at: start.addingTimeInterval(210)), 30)
    book.current?.togglePause(at: start.addingTimeInterval(220))
    XCTAssertTrue(book.finish(at: start.addingTimeInterval(480)))
    let finished = try XCTUnwrap(book.history.first)
    XCTAssertNil(finished.pausedAt)
    XCTAssertNil(finished.pausedSeconds)
    XCTAssertEqual(finished.start, start)
    XCTAssertEqual(finished.duration, 80)
    XCTAssertEqual(HealthExport(finished)?.end, start.addingTimeInterval(80))
  }

  func testRemovalUndoPreservesSetIDAndDoesNotReviveOrDuplicate() throws {
    var active = workout(55)
    active.end = nil
    active.blocks[0].sets[0].rpe = 8.5
    let block = active.blocks[0]
    let removed = try XCTUnwrap(RemovedSet(session: active, block: block.id, set: block.sets[0].id))
    var book = Journal(current: active)
    book.removeSet(removed.id, from: block.id)
    XCTAssertEqual(book.current?.completed, 0)
    removed.restore(in: &book)
    removed.restore(in: &book)
    XCTAssertEqual(book.current, active)
    book.current = Session()
    removed.restore(in: &book)
    XCTAssertTrue(book.current!.blocks.isEmpty)
  }

  func testRecordsAreEarnedAndRecomputedAfterEdits() {
    let previous = workout(50)
    var current = workout(55, offset: 1000)
    current.blocks[0].sets.append(Entry(kg: 99, reps: 12, done: true, warmup: true))
    let book = Journal(history: [workout(90, offset: 1500), current, previous])
    XCTAssertTrue(book.achievements(in: previous).isEmpty)
    let record = book.achievements(in: current).first
    XCTAssertEqual(record?.measure, .heaviest)
    XCTAssertEqual(record?.current, 55)
    XCTAssertEqual(record?.prior, 50)
    var before = current
    before.blocks[0].sets[0].done = false
    XCTAssertEqual(book.newRecord(in: current, versus: before, for: bench.id), record)
    current.blocks[0].sets[0].kg = 50
    XCTAssertTrue(book.achievements(in: current).isEmpty)
  }

  func testAssistanceNeverWinsWeightRecords() {
    var before = workout(30)
    before.blocks[0].exercise.id = "machine-assisted-pull-up"
    var now = workout(60, offset: 2000)
    now.blocks[0].exercise.id = "machine-assisted-pull-up"
    let book = Journal(history: [before])
    XCTAssertTrue(book.achievements(in: now).isEmpty)
    now.blocks[0].sets[0].reps += 1
    XCTAssertEqual(book.achievements(in: now).map(\.measure), [.reps, .totalReps])
  }

  func testHealthWritesOnlyFinishedWorkoutsAndRealBodyWeight() {
    var item = workout(75)
    XCTAssertEqual(HealthExport(item)?.id, item.id)
    XCTAssertEqual(HealthExport(item)?.kind, .strength)
    item.end = item.start
    XCTAssertNil(HealthExport(item))
    item.end = nil
    XCTAssertNil(HealthExport(item))
    let mass = Measurement(when: start, kind: "Body Weight", value: 72.7)
    XCTAssertEqual(HealthExport(mass)?.kind, .bodyMass(72.7))
    XCTAssertNil(HealthExport(Measurement(when: start, kind: "Waist", value: 84)))
  }
}
