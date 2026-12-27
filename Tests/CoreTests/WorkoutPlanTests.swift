import XCTest

@testable import SetlineCore

final class WorkoutPlanTests: XCTestCase {
  private let when = Date(timeIntervalSince1970: 1_767_186_000)
  private let goal = RepRange(low: 8, high: 12)

  private func exercise(_ id: String, metric: Metric = .weightReps) -> Exercise {
    Exercise(
      id: id, name: id, category: "Push", equipment: metric.weight ? "Barbell" : "Bodyweight",
      target: "Chest", metric: metric, aliases: [])
  }
  private func plan(_ metric: Metric = .weightReps) -> Routine {
    Routine(
      name: "Upper",
      blocks: ["bench", "row", "press"].map { name in
        Block(
          exercise: exercise(name, metric: metric),
          sets: [
            Entry(reps: 3, warmup: true), Entry(reps: 8, repRange: goal),
            Entry(reps: 8, repRange: goal),
          ])
      })
  }
  private func log(_ reps: [Int], metric: Metric = .weightReps, rpe: Double = 8) -> (
    Journal, Routine
  ) {
    let routine = plan(metric)
    var book = Journal(savedRoutines: [routine])
    var session = routine.session(at: when, overrides: [:])
    let targets = reps.map {
      Entry(kg: metric.weight ? 52 : 0, reps: $0, done: true, rpe: rpe, repRange: goal)
    }
    session.blocks[0].sets = [Entry(kg: 20, reps: 2, done: true, warmup: true)] + targets
    book.current = session
    XCTAssertTrue(book.finish(at: when.addingTimeInterval(50)))
    XCTAssertTrue(book.start(routine, at: when.addingTimeInterval(120)))
    return (book, routine)
  }
  private func cue(_ log: Journal) throws -> ProgressionCue? {
    let session = try XCTUnwrap(log.current)
    return log.progression(for: session.blocks[0], in: session)
  }
  func testPreviousColumnMatchesRoutineIDIndependentlyOfAutofill() throws {
    let routine = plan()
    let bench = routine.blocks[0].exercise
    let strength = Entry(kg: 100, reps: 4, done: true, rpe: 8.5)
    let volume = Entry(kg: 60, reps: 12, done: true, rpe: 7)
    let older = Session(
      start: when, name: "Before rename", blocks: [Block(exercise: bench, sets: [strength])],
      routineID: routine.id)
    let newer = Session(
      start: when.addingTimeInterval(60), name: routine.name,
      blocks: [Block(exercise: bench, sets: [volume])], routineID: UUID())
    for autofill in [true, false] {
      var log = Journal(history: [older, newer], savedRoutines: [routine])
      log.settings.options.autofillPrevious = autofill
      log.settings.options.compareSameRoutine = true
      log.setRest(85, for: bench)
      XCTAssertTrue(log.start(routine, at: when.addingTimeInterval(120)))
      let active = try XCTUnwrap(log.current)
      let target = active.blocks[0].sets[1]
      XCTAssertEqual(target.kg, autofill ? volume.kg : 0)
      XCTAssertEqual(target.reps, autofill ? 12 : 8)
      XCTAssertEqual(target.rpe, autofill ? volume.rpe : nil)
      XCTAssertEqual(target.repRange, goal)
      XCTAssertEqual(log.previousColumn(for: bench, in: active)?.sets, [strength])
      log.settings.options.compareSameRoutine = false
      XCTAssertEqual(log.previousColumn(for: bench, in: active)?.sets, [volume])
      XCTAssertEqual(log.current, active)
      XCTAssertEqual(log.history, [older, newer])
      XCTAssertEqual(log.routines, [routine])
      XCTAssertEqual(log.rest(for: bench), 85)
    }
  }

  func testSameRoutineNeverBorrowsAnotherPlanButQuickWorkoutsStillCompare() {
    let bench = exercise("bench")
    let previous = Session(
      start: when, blocks: [Block(exercise: bench, sets: [Entry(kg: 45, reps: 5, done: true)])],
      routineID: UUID())
    var log = Journal(history: [previous])
    let quick = Session(start: when.addingTimeInterval(60))
    let routine = plan().session(at: quick.start, overrides: [:])
    XCTAssertEqual(log.previousColumn(for: bench, in: routine)?.date, when)
    log.settings.options.compareSameRoutine = true
    XCTAssertNil(log.previousColumn(for: bench, in: routine))
    XCTAssertEqual(log.previousColumn(for: bench, in: quick)?.date, when)
  }

  func testRoutineComparisonSkipsIncompatibleOrIncompleteHistoryAndKeepsBlockOrder() {
    let bench = exercise("bench")
    let active = plan().session(at: when.addingTimeInterval(120), overrides: [:])
    let session = Session(
      start: when,
      blocks: [
        Block(
          exercise: bench,
          sets: [
            Entry(kg: 20, reps: 5, done: true, warmup: true), Entry(kg: 65, reps: 8, done: true),
          ]),
        Block(exercise: bench, sets: [Entry(kg: 55, reps: 10, done: true)]),
      ], routineID: active.routineID)
    let skipped = Session(
      start: when.addingTimeInterval(60),
      blocks: [
        Block(exercise: bench, sets: [Entry(kg: 50, reps: 8)]),
        Block(exercise: exercise("bench", metric: .reps), sets: [Entry(reps: 15, done: true)]),
      ], routineID: active.routineID)
    let later = Session(
      start: active.start,
      blocks: [Block(exercise: bench, sets: [Entry(kg: 100, reps: 3, done: true)])],
      routineID: active.routineID)
    var log = Journal(history: [skipped, session, later])
    log.settings.options.compareSameRoutine = true
    XCTAssertEqual(log.previousColumn(for: bench, in: active)?.sets.map(\.kg), [65, 55])
  }

  func testPreviousColumnSettingSurvivesBackupAndDefaultsToAnyForOlderJournals() throws {
    var log = Journal()
    log.settings.options.autofillPrevious = false
    let old = try JSONEncoder().encode(log)
    XCTAssertFalse(String(decoding: old, as: UTF8.self).contains("sameRoutinePrevious"))
    var restored = try JSONDecoder().decode(Journal.self, from: old)
    XCTAssertFalse(restored.settings.options.compareSameRoutine)
    restored.settings.options.compareSameRoutine = true
    let backup = try JournalBackup.read(JournalBackup(restored).encoded())
    let settings = backup.restoring(over: log).settings
    XCTAssertTrue(settings.options.compareSameRoutine)
    XCTAssertFalse(settings.options.autofillPrevious)
    restored.settings.options.compareSameRoutine = false
    XCTAssertEqual(restored, log)
  }

  func testRangeHintsDoNotChangeThePlanOrPreviousPerformance() throws {
    let (book, routine) = log([13, 12])
    XCTAssertEqual(try cue(book), .increaseLoad)
    let block = try XCTUnwrap(book.current?.blocks.first)
    XCTAssertEqual(block.commonRepRange, goal)
    XCTAssertEqual(block.sets.map(\.reps), [3, 13, 12])
    XCTAssertEqual(block.sets.last?.kg, 52)
    XCTAssertEqual(block.sets.last?.rpe, 8)
    XCTAssertEqual(book.routines, [routine])
    XCTAssertTrue(block.sets[1].summary(.kg).contains("8–12 reps"))
    XCTAssertTrue(book.history[0].blocks[0].sets[1].summary(.kg).contains("13 reps"))
    XCTAssertEqual(try cue(log([7, 6]).0), .reduceLoad)
    XCTAssertEqual(try cue(log([12, 12], metric: .reps).0), .increaseReps)
    XCTAssertEqual(try cue(log([6, 7], metric: .reps).0), .reduceReps)
  }
  func testIncomparableResultsDoNotGenerateRecommendations() throws {
    for result in [[11, 12], [7, 8], [11, 10], [13], [13, 13, 13]] {
      XCTAssertNil(try cue(log(result).0))
    }
    XCTAssertNil(try cue(log([12, 12], rpe: 10).0))
    var (book, _) = log([12, 12])
    book.history[0].blocks[0].sets[1].type = .failure
    XCTAssertNil(try cue(book))
    book.history[0].blocks[0].sets[1].type = .normal
    book.history[0].routineID = UUID()
    XCTAssertNil(try cue(book))
    book.history[0].routineID = book.current?.routineID
    book.current?.blocks[0].sets[1].done = true
    XCTAssertNil(try cue(book))
    book.current?.blocks[0].sets[1].done = false
    book.current?.blocks[0].sets[2].repRange = nil
    XCTAssertNil(try cue(book))
  }
  func testQuickWorkoutsRecallActualsWithoutRoutineTargets() throws {
    var (book, _) = log([10, 11])
    book.current = Session(start: when.addingTimeInterval(120))
    let block = book.newBlock(exercise("bench"))
    XCTAssertEqual(block.sets.map(\.reps), [10, 11])
    XCTAssertTrue(block.sets.allSatisfy { $0.repRange == nil })
    book.current?.blocks.append(block)
    book.addSet(to: block.id)
    XCTAssertNil(book.current?.blocks.first?.sets.last?.repRange)
    XCTAssertNil(try cue(book))
  }
  func testInvalidRangeIsNotImported() throws {
    var routine = plan()
    routine.blocks[0].sets[1].repRange = RepRange(low: 12, high: 8)
    XCTAssertFalse(routine.valid)
    let backup = try JournalBackup(Journal(savedRoutines: [routine])).encoded()
    XCTAssertThrowsError(try JournalBackup.read(backup))
    XCTAssertFalse(plan(.time).valid)
  }
  func testLinkAndUnlinkKeepsAllExercisesAndClearsOrphanGroups() throws {
    var blocks = plan().blocks
    let ids = blocks.map(\.id)
    blocks.link(ids[0], with: ids[1])
    XCTAssertEqual(blocks.linkLayout, [1, 1, nil])
    blocks.link(ids[2], with: ids[1])
    XCTAssertEqual(blocks.linkLayout, [1, 1, 1])
    XCTAssertEqual(blocks.groupLabel(for: blocks[2]), "Superset 1 · 3 of 3")
    blocks.unlink(ids[1])
    XCTAssertEqual(blocks.linkLayout, [1, nil, 1])
    blocks.unlink(ids[0])
    XCTAssertEqual(blocks.linkLayout, [nil, nil, nil])
    XCTAssertEqual(blocks.map(\.id), ids)
  }
  func testSupersetFollowsRoundAndPreservesManualTimers() throws {
    var routine = plan(.reps)
    let ids = routine.blocks.map(\.id)
    routine.blocks.link(ids[0], with: ids[1])
    var book = Journal(savedRoutines: [routine])
    book.setRest(45, for: routine.blocks[1].exercise)
    XCTAssertTrue(book.start(routine, at: when))
    let blocks = try XCTUnwrap(book.current?.blocks)
    XCTAssertEqual(book.current?.nextBlock?.id, blocks[0].id)
    book.mark(blocks[0].id, blocks[0].sets[0].id, now: when)
    XCTAssertNil(book.restUntil)
    XCTAssertEqual(book.current?.nextBlock?.id, blocks[1].id)
    book.mark(blocks[1].id, blocks[1].sets[0].id, now: when)
    XCTAssertEqual(book.restUntil, when.addingTimeInterval(45))
    XCTAssertEqual(book.current?.nextSupersetBlock(after: blocks[1].id), blocks[0].id)
    XCTAssertEqual(book.current?.nextBlock?.id, blocks[0].id)
    for entry in blocks[0].sets.dropFirst() { book.mark(blocks[0].id, entry.id, now: when) }
    XCTAssertNil(book.current?.nextSupersetBlock(after: blocks[1].id))
    XCTAssertEqual(book.current?.nextBlock?.id, blocks[1].id)
    XCTAssertNil(book.pendingRoutineUpdate)
    let data = try JournalBackup(book).encoded()
    XCTAssertEqual(try JournalBackup.read(data).journal.current, book.current)
  }
  func testLiveActivityFinishesSeparatedSupersetBeforeUnrelatedExercise() {
    var blocks = plan(.reps).blocks
    for i in blocks.indices { blocks[i].sets = [Entry(reps: 8)] }
    let ids = blocks.map(\.id)
    blocks.link(ids[0], with: ids[2])
    var workout = Session(blocks: blocks)
    XCTAssertEqual(workout.nextBlock?.id, ids[0])
    workout.blocks[0].sets[0].done = true
    XCTAssertEqual(workout.nextSupersetBlock(after: ids[0]), ids[2])
    XCTAssertEqual(workout.nextBlock?.id, ids[2])
    workout.blocks[2].sets[0].done = true
    XCTAssertEqual(workout.nextBlock?.id, ids[1])
    workout.blocks[1].sets[0].done = true
    XCTAssertNil(workout.nextBlock)
  }
  func testRepeatingAnOlderWorkoutDoesNotUndoNewRoutineLinks() throws {
    var routine = plan(.reps)
    let previous = routine.session(at: when, overrides: [:])
    let ids = routine.blocks.map(\.id)
    routine.blocks.link(ids[0], with: ids[2])
    var journal = Journal(savedRoutines: [routine])
    journal.current = previous.repeated(at: when.addingTimeInterval(3600))
    XCTAssertNil(journal.pendingRoutineUpdate)
    let current = try XCTUnwrap(journal.current?.blocks)
    journal.current?.blocks.link(current[0].id, with: current[1].id)
    XCTAssertEqual(journal.pendingRoutineUpdate?.blocks.linkLayout, [1, 1, nil])
  }
  func testChangingOnlyLinksCanUpdateRoutineAndKeepsHistoryClean() throws {
    let routine = plan(.reps)
    var book = Journal(savedRoutines: [routine])
    XCTAssertTrue(book.start(routine, at: when))
    let blocks = try XCTUnwrap(book.current?.blocks)
    book.current?.blocks.link(blocks[0].id, with: blocks[1].id)
    XCTAssertEqual(book.pendingRoutineUpdate?.blocks.linkLayout, [1, 1, nil])
    book.mark(blocks[0].id, blocks[0].sets[1].id, now: when)
    var keep = book
    XCTAssertTrue(keep.finish(updatingRoutine: false))
    XCTAssertEqual(keep.routines, [routine])
    XCTAssertTrue(book.finish(updatingRoutine: true))
    XCTAssertEqual(book.routines.first?.blocks.linkLayout, [1, 1, nil])
    XCTAssertNil(book.history.first?.blocks.first?.supersetID)
    XCTAssertEqual(book.routines.first?.blocks.first?.sets, routine.blocks.first?.sets)
  }
  func testReplacementPreservesLinkButNotUnrelatedTargets() throws {
    var routine = plan()
    let ids = routine.blocks.map(\.id)
    routine.blocks.link(ids[0], with: ids[1])
    var book = Journal(savedRoutines: [routine])
    XCTAssertTrue(book.start(routine, at: when))
    let block = try XCTUnwrap(book.current?.blocks.first)
    book.replaceExercise(block.id, with: exercise("curls"))
    XCTAssertEqual(book.current?.blocks.linkLayout, [1, 1, nil])
    XCTAssertNil(book.current?.blocks.first?.commonRepRange)
    XCTAssertEqual(book.pendingRoutineUpdate?.blocks.linkLayout, [1, 1, nil])
  }

  func testAddedSetCanUpdateThePlanWithoutSavingUnfinishedSetsToHistory() throws {
    let routine = plan(.reps)
    var book = Journal(savedRoutines: [routine])
    book.setRest(95, for: routine.blocks[0].exercise)
    XCTAssertTrue(book.start(routine, at: when))
    let block = try XCTUnwrap(book.current?.blocks.first)
    book.current?.blocks[0].sets[1].reps = 11
    book.current?.blocks[0].sets[1].rpe = 8
    book.mark(block.id, block.sets[1].id, now: when)
    XCTAssertNil(book.pendingRoutineUpdate)
    book.addSet(to: block.id)
    book.current?.blocks[0].sets[3].type = .dropset
    book.current?.blocks[0].sets[3].rpe = 9
    book.current?.blocks[0].note = "Only today"
    book = try JournalBackup.read(JournalBackup(book).encoded()).restoring(over: book)
    XCTAssertEqual(book.restUntil, when.addingTimeInterval(95))
    XCTAssertEqual(book.pendingRoutineUpdate?.setCount, routine.setCount + 1)
    var keep = book
    let end = when.addingTimeInterval(200)
    XCTAssertTrue(keep.finish(at: end))
    XCTAssertEqual(keep.routines, [routine])
    XCTAssertTrue(book.finish(at: end, updatingRoutine: true))
    XCTAssertEqual(book.history, keep.history)
    XCTAssertEqual(book.history.first?.completed, 1)
    XCTAssertNil(book.history.first?.initialSetIDs)
    XCTAssertEqual(book.history.first?.blocks.first?.sets.first?.reps, 11)
    XCTAssertEqual(book.history.first?.blocks.first?.sets.first?.rpe, 8)
    let saved = book.routines[0].blocks[0]
    XCTAssertEqual(Array(saved.sets.prefix(3)), routine.blocks[0].sets)
    XCTAssertEqual(saved.sets.last?.type, .dropset)
    XCTAssertEqual(saved.sets.last?.repRange, goal)
    XCTAssertNil(saved.sets.last?.rpe)
    XCTAssertNil(saved.note)
    XCTAssertEqual(book.rest(for: block.exercise), 95)
    XCTAssertTrue(book.start(book.routines[0], at: end.addingTimeInterval(60)))
    XCTAssertEqual(book.current?.blocks[0].sets.count, 4)
    XCTAssertNil(book.pendingRoutineUpdate)
  }

  func testRemovingAMiddleSetPreservesDistinctTargetsAcrossReorderAndRepeatedLifts() throws {
    var routine = plan()
    routine.blocks[0].sets = [
      Entry(kg: 20, reps: 5, warmup: true), Entry(kg: 85, reps: 5),
      Entry(kg: 70, reps: 8, repRange: goal), Entry(kg: 60, reps: 14),
    ]
    routine.blocks[2].exercise = routine.blocks[0].exercise
    let ids = routine.blocks.map(\.id)
    routine.blocks.link(ids[0], with: ids[1])
    var book = Journal(savedRoutines: [routine])
    XCTAssertTrue(book.start(routine, at: when))
    let block = try XCTUnwrap(book.current?.blocks.first)
    book.current?.blocks[0].sets[1].kg = 87.5
    book.mark(block.id, block.sets[1].id, now: when)
    book.removeSet(block.sets[2].id, from: block.id)
    var expected = routine
    expected.blocks[0].sets.remove(at: 2)
    XCTAssertEqual(book.pendingRoutineUpdate, expected)
    book.current?.blocks.swapAt(0, 1)
    expected.blocks.swapAt(0, 1)
    XCTAssertTrue(book.finish(at: when.addingTimeInterval(100), updatingRoutine: true))
    XCTAssertEqual(book.routines, [expected])
    XCTAssertEqual(book.history[0].blocks[0].sets[0].kg, 87.5)
  }

  func testNoUpdateForRevertedCountsOlderRepeatsAndQuickWorkouts() throws {
    let routine = plan(.reps)
    var book = Journal(savedRoutines: [routine])
    XCTAssertTrue(book.start(routine, at: when))
    let block = try XCTUnwrap(book.current?.blocks.first)
    book.addSet(to: block.id)
    let added = try XCTUnwrap(book.current?.blocks.first?.sets.last?.id)
    book.removeSet(added, from: block.id)
    XCTAssertNil(book.pendingRoutineUpdate)
    book.mark(block.id, block.sets[1].id)
    XCTAssertTrue(book.finish())
    book.current = book.history[0].repeated(at: when.addingTimeInterval(3600))
    XCTAssertNil(book.pendingRoutineUpdate)
    book.addSet(to: try XCTUnwrap(book.current?.blocks.first?.id))
    XCTAssertNil(book.pendingRoutineUpdate)
    book.current = Session(blocks: [block])
    book.addSet(to: block.id)
    XCTAssertNil(book.current?.initialSetIDs)
    XCTAssertNil(book.pendingRoutineUpdate)
  }

  func testLastSetRemovalInLegacyDraftClearsOnlyTheEmptyExerciseOnUpdate() throws {
    var routine = plan(.reps)
    routine.blocks[0].sets = [Entry(reps: 6)]
    let ids = routine.blocks.map(\.id)
    routine.blocks.link(ids[0], with: ids[1])
    var book = Journal(savedRoutines: [routine])
    XCTAssertTrue(book.start(routine, at: when))
    book.current?.initialSetIDs = nil
    let blocks = try XCTUnwrap(book.current?.blocks)
    book.removeSet(blocks[0].sets[0].id, from: blocks[0].id)
    book.mark(blocks[1].id, blocks[1].sets[1].id)
    let update = try XCTUnwrap(book.pendingRoutineUpdate)
    XCTAssertTrue(update.valid)
    XCTAssertEqual(update.blocks.map(\.id), Array(ids.dropFirst()))
    XCTAssertEqual(update.blocks.linkLayout, [nil, nil])
    XCTAssertTrue(book.finish())
    XCTAssertEqual(book.routines, [routine])
  }
}
