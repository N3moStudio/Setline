import Foundation
import XCTest

@testable import SetlineCore

final class UnilateralLoggingTests: XCTestCase {
  private let row = Exercise(
    id: "bench-supported-single-arm-dumbbell-row", name: "Dumbbell Row", category: "Pull",
    equipment: "Dumbbells", target: "Lats", metric: .weightReps, aliases: [])
  private let bug = Exercise(
    id: "alternating-bodyweight-dead-bug", name: "Dead Bug", category: "Core",
    equipment: "Bodyweight", target: "Abs", metric: .reps, aliases: [])
  private let day = Date(timeIntervalSince1970: 1_770_000_000)
  private var set: Entry { Entry(kg: Unit.lb.kilos(40), reps: 10, done: true, repsPerSide: true) }
  private func session(_ entries: [Entry], offset: Double = 0) -> Session {
    let start = day.addingTimeInterval(offset)
    return Session(
      start: start, end: start.addingTimeInterval(180),
      blocks: [Block(exercise: row, sets: entries)], loggedUnit: .lb)
  }

  func testOneSetCountsBothSidesOnlyForVolumeAndTotalReps() throws {
    var journal = Journal()
    var block = journal.newBlock(row)
    XCTAssertEqual(block.repColumn, "Reps/side")
    block.sets[0].setWeight(40, in: .lb)
    block.sets[0].reps = 10
    journal.current = Session(blocks: [block])
    journal.mark(block.id, block.sets[0].id)
    let saved = try XCTUnwrap(journal.current)
    XCTAssertNil(journal.restUntil)
    XCTAssertEqual(saved.completed, 1)
    XCTAssertEqual(saved.totalReps, 20)
    XCTAssertEqual(GraphValue.reps.value(saved, .lb), 20)
    XCTAssertEqual(GraphValue.load.value(saved, .lb), 800, accuracy: 0.001)
    journal.history = [saved]
    XCTAssertEqual(journal.muscleSets(since: day).first?.value, 1)
    let progress = ExerciseProgress(exercise: row, history: [saved])
    let record = try XCTUnwrap(progress.records.first)
    XCTAssertEqual(record.values[.reps], 10)
    XCTAssertEqual(record.values[.totalReps], 20)
    XCTAssertEqual(record.values[.max], set.estimatedMax)
    XCTAssertEqual(record.bestByReps, [10: set.kg])
    XCTAssertEqual(record.values[.setVolume], set.kg * 20)
    XCTAssertEqual(record.values[.volume], set.kg * 20)
    XCTAssertTrue(journal.report(for: [saved]).contains("10 reps/side"))
    journal.mark(block.id, block.sets[0].id)
    XCTAssertEqual(journal.current?.totalReps, 0)
    XCTAssertEqual(journal.current?.load, 0)
  }

  func testUnevenSidesDifferentLoadsAndWarmUps() throws {
    let left = Entry(kg: 15, reps: 8, done: true, repsPerSide: false)
    let right = Entry(kg: 16, reps: 9, done: true, repsPerSide: false)
    var warm = set
    warm.warmup = true
    warm.id = UUID()
    let saved = session([warm, set, left, right, row.newSet(reps: 12)])
    XCTAssertEqual(saved.totalReps, 37)
    XCTAssertEqual(saved.working.count, 3)
    XCTAssertEqual(saved.load, set.kg * 20 + 264, accuracy: 0.001)
    let block = saved.blocks[0]
    XCTAssertEqual(block.repColumn, "Reps")
    XCTAssertEqual(block.repLabel(set), "10/side")
    XCTAssertEqual(block.repLabel(left), "8 total")
    let journal = Journal(history: [saved])
    func value(_ measure: VolumeMeasure) -> Double {
      journal.series(target: row.id, period: .year, calendar: .current, measure: measure).first?
        .value ?? -1
    }
    XCTAssertEqual(value(.reps), 37)
    XCTAssertEqual(value(.sets), 3)
    XCTAssertEqual(value(.load), Unit.lb.display(saved.load), accuracy: 0.001)
    let rows = WarmUpPlan().preview(for: block, target: 100, settings: Settings())
    XCTAssertFalse(rows.isEmpty)
    XCTAssertTrue(rows.allSatisfy { $0.entry.warmup && $0.entry.countsPerSide })
  }

  func testLegacyTotalsNeverDoubleOrDisplaceSingleSideRecords() throws {
    let old = session([Entry(kg: 21, reps: 23, done: true, rpe: 9)])
    let saved = session([set], offset: 3600)
    var journal = Journal(history: [old])
    XCTAssertFalse(journal.achievements(in: saved).contains { $0.measure.dependsOnRepBasis })
    journal.history.append(saved)
    let progress = ExerciseProgress(exercise: row, history: journal.history)
    XCTAssertEqual(progress.results[0].value(.totalReps), 23)
    XCTAssertEqual(progress.results[0].value(.volume), 483)
    XCTAssertEqual(progress.records.first?.values[.reps], 10)
    XCTAssertEqual(progress.records.first?.values[.heaviest], 21)
    XCTAssertEqual(journal.bests(row.id), [10: set.kg])
    XCTAssertEqual(journal.weightStats(row.id).estimated, set.estimatedMax)
    XCTAssertEqual(
      journal.series(target: row.id, period: .year, calendar: .current).first?.value,
      Unit.lb.display(set.estimatedMax))
    var improved = set
    improved.reps = 11
    let records = journal.achievements(in: session([improved], offset: 7200))
    let record = try XCTUnwrap(records.first { $0.measure == .reps })
    XCTAssertTrue(record.repsPerSide)
    XCTAssertEqual(record.prior, 10)
    XCTAssertEqual(record.current, 11)
    let restored = try JournalBackup.read(JournalBackup(journal).encoded()).journal
    XCTAssertEqual(restored.history, journal.history)
    XCTAssertEqual(restored.history.map(\.totalReps), [23, 20])
  }

  func testAutofillDoesNotGuessOrDoubleImportedNumbers() throws {
    let old = session([Entry(kg: 24, reps: 17, done: true, rpe: 9)])
    var log = Journal(history: [old])
    log.settings.options.autofillPrevious = true
    let fresh = log.newBlock(row)
    XCTAssertEqual(fresh.sets[0].kg, 24)
    XCTAssertEqual(fresh.sets[0].reps, 0)
    XCTAssertTrue(fresh.sets[0].countsPerSide)
    XCTAssertNil(fresh.sets[0].rpe)
    XCTAssertEqual(old.repeated(at: .now).blocks[0].repColumn, "Total reps")
    let routine = Routine(name: "Row", blocks: [Block(exercise: row, sets: [row.newSet(reps: 8)])])
    XCTAssertTrue(log.start(routine))
    let first = try XCTUnwrap(log.current?.blocks.first)
    XCTAssertEqual(first.sets[0].reps, 8)
    XCTAssertEqual(first.sets[0].totalReps, 16)
    log.addSet(to: first.id)
    XCTAssertEqual(log.current?.blocks.first?.sets.map(\.totalReps), [16, 16])
    log.replaceExercise(first.id, with: bug)
    XCTAssertTrue(log.current?.blocks.first?.hasPerSideReps == true)
    let new = session([set], offset: 3600)
    log.history.append(new)
    XCTAssertEqual(log.newBlock(row).sets[0].reps, 10)
    var changed = row
    changed.perSideOverride = false
    XCTAssertEqual(log.newBlock(changed).sets[0].reps, 0)
    XCTAssertFalse(log.newBlock(changed).sets[0].countsPerSide)
    XCTAssertEqual(new.repeated(at: .now).blocks[0].sets[0].totalReps, 20)
    XCTAssertEqual(Routine.from(new).blocks[0].sets[0].reps, 10)
  }

  func testRepOnlyRanksAreIndependentOfHistoryOrder() throws {
    let total = Session(blocks: [Block(exercise: bug, sets: [Entry(reps: 30, done: true)])])
    let sides = Session(blocks: [
      Block(exercise: bug, sets: [Entry(reps: 12, done: true, repsPerSide: true)])
    ])
    for history in [[sides, total], [total, sides]] {
      let ranks = Journal(history: history).exerciseRanks
      XCTAssertTrue(try XCTUnwrap(ranks.first).repsPerSide)
      XCTAssertEqual(ranks.first?.mostReps, 12)
      XCTAssertEqual(ranks.first?.count, 2)
    }
    XCTAssertEqual(sides.totalReps, 24)
    XCTAssertEqual(total.totalReps, 30)
    XCTAssertEqual(Routine.examples([bug]).first?.blocks.first?.sets.first?.totalReps, 20)
  }

  func testProgressionRequiresMatchingCountingMethods() {
    var effort = set
    effort.repRange = RepRange(low: 8, high: 10)
    var old = session([effort])
    old.routineID = UUID()
    let now = old.repeated(at: .now)
    let plan = now.blocks[0]
    XCTAssertEqual(Journal(history: [old]).progression(for: plan, in: now), .increaseLoad)
    old.blocks[0].sets[0].repsPerSide = nil
    XCTAssertNil(Journal(history: [old]).progression(for: plan, in: now))
  }
}
