import Foundation
import XCTest

@testable import SetlineCore

final class WarmUpPlanTests: XCTestCase {
  private let bench = Exercise(
    id: "bench", name: "Bench Press", category: "Push", equipment: "Barbell",
    target: "Chest", metric: .weightReps, aliases: [])

  func testFormulaUsesWorkingWeightAndAvailablePairedLoads() {
    let plan = WarmUpPlan()
    let block = Block(exercise: bench)
    let loads = plan.preview(for: block, target: 135, settings: Settings())
    XCTAssertEqual(loads.map(\.step.percent), [40, 60, 80])
    XCTAssertEqual(loads.map(\.step.reps), [5, 5, 3])
    XCTAssertEqual(loads.map { Unit.lb.display($0.kg).rounded() }, [55, 80, 110])
    XCTAssertTrue(loads.allSatisfy { !$0.entry.done && $0.entry.warmup && $0.entry.rpe == nil })
    let metric = plan.preview(for: block, target: 100, settings: Settings(unit: .kg))
    XCTAssertEqual(metric.map(\.kg), [40, 60, 80])
  }

  func testUndoRestoresFirstWarmUpBeforeOtherWarmUpsAndWorkingSet() throws {
    let work = Entry(kg: Unit.lb.kilos(225), reps: 6)
    var block = Block(exercise: bench, sets: [work])
    let plan = WarmUpPlan().preview(for: block, target: 225, settings: Settings())
    block.applyWarmUps(plan.map(\.entry))
    XCTAssertEqual(block.sets.map { Unit.lb.display($0.kg).rounded() }, [90, 135, 180, 225])
    let session = Session(blocks: [block])
    var journal = Journal(current: session)
    let first = try XCTUnwrap(block.sets.first)
    let removal = try XCTUnwrap(RemovedSet(session: session, block: block.id, set: first.id))
    journal.removeSet(first.id, from: block.id)
    XCTAssertEqual(journal.current?.blocks.first?.sets, Array(block.sets.dropFirst()))
    removal.restore(in: &journal)
    XCTAssertEqual(journal.current?.blocks.first?.sets, block.sets)
    XCTAssertNil(journal.restUntil)
  }

  func testFractionalLoadsAndMixedUnitsUseGymEquipment() {
    let gym = Gym(name: "Gym", unit: .kg, bar: 15, plates: [5, 3])
    var settings = Settings()
    settings.options.gyms = [gym]
    settings.options.selectedGym = gym.id
    let block = Block(exercise: bench)
    var plan = WarmUpPlan()
    let loads = plan.preview(for: block, target: Unit.lb.display(67.5), settings: settings)
    XCTAssertEqual(loads.map(\.kg), [27, 41, 53])
    XCTAssertTrue(loads.allSatisfy { gym.load(kg: $0.kg)?.unloaded == 0 })
    plan.kilos.plate = 5
    let rounded = plan.preview(for: block, target: Unit.lb.display(67.5), settings: settings)
    XCTAssertEqual(rounded.map(\.kg), [25, 45, 55])
    settings.setWeightUnit(.kg, for: bench)
    XCTAssertEqual(plan.preview(for: block, target: 67.5, settings: settings), rounded)
  }

  func testNoUnreachableDuplicateOrWorkingWeightWarmUps() {
    let plan = WarmUpPlan()
    let block = Block(exercise: bench)
    let settings = Settings(unit: .kg)
    XCTAssertEqual(plan.preview(for: block, target: 25, settings: settings).map(\.kg), [20])
    for invalid in [0, 20, 15, -1, Double.nan, .infinity, 99999] {
      XCTAssertTrue(plan.preview(for: block, target: invalid, settings: settings).isEmpty)
    }
    var ex = bench
    ex.equipment = "Dumbbells"
    var custom = plan
    custom.kilos.dumbbell = 1.25
    let light = custom.preview(for: Block(exercise: ex), target: 7.5, settings: settings)
    XCTAssertEqual(light.map(\.kg), [2.5, 5, 6.25])
    XCTAssertEqual(custom.pounds.dumbbell, plan.pounds.dumbbell)
    XCTAssertTrue(
      custom.preview(for: Block(exercise: ex), target: 1.25, settings: settings).isEmpty)
  }

  func testUnsupportedMetricsAndAssistanceAreExcluded() {
    for metric in Metric.allCases {
      var item = bench
      item.metric = metric
      XCTAssertEqual(WarmUpPlan.supports(item), metric == .weightReps)
    }
    var exercise = bench
    exercise.id = "machine-assisted-pull-up"
    exercise.name = "My Pull Up"
    XCTAssertFalse(WarmUpPlan.supports(exercise))
    exercise.id = "local-4ec0e564-ab39-5c88-8789-3c9f1bca1854"
    exercise.name = "Dip"
    XCTAssertFalse(WarmUpPlan.supports(exercise))
    exercise.id = "custom"
    exercise.name = "Chin Up (Assisted)"
    XCTAssertFalse(WarmUpPlan.supports(exercise))
  }

  func testReapplyingReplacesOnlyPendingWarmUpsAndHonorsNewCompletions() {
    let work = Entry(kg: 100, reps: 9, done: true, rpe: 8.5)
    let next = Entry(kg: 105, reps: 6, repRange: RepRange(low: 5, high: 8))
    var block = Block(exercise: bench, sets: [work, next], supersetID: UUID())
    let original = block
    let loads = WarmUpPlan().preview(for: block, target: 100, settings: Settings(unit: .kg))
    let rows = loads.map(\.entry)
    block.applyWarmUps(rows)
    block.applyWarmUps(rows)
    XCTAssertEqual(block.sets, rows + original.sets)
    let done = Entry(kg: 40, reps: 4, done: true, warmup: true)
    block.sets[0] = done
    block.applyWarmUps(rows)
    XCTAssertEqual(block.sets, [done] + rows.dropFirst() + original.sets)
    XCTAssertEqual(block.supersetID, original.supersetID)
    XCTAssertEqual(block.work, [work])
    let remaining = WarmUpPlan().preview(for: block, target: 100, settings: Settings(unit: .kg))
    XCTAssertEqual(remaining.map(\.kg), [60, 80])
    let before = block
    block.applyWarmUps([])
    XCTAssertEqual(block, before)
  }

  func testPlanPersistsAndNewTargetsRemainPortableWithoutStartingRest() throws {
    var plan = WarmUpPlan()
    plan.steps[0] = .init(percent: 25, reps: 8)
    plan.addStep()
    plan.pounds.dumbbell = 2.5
    var journal = Journal()
    XCTAssertNil(journal.settings.options.warmUpPlan)
    journal.settings.options.warmUpPlan = plan
    var block = Block(exercise: bench, sets: [Entry(kg: 100, reps: 8)])
    block.applyWarmUps(
      plan.preview(for: block, target: 225, settings: journal.settings).map(\.entry))
    journal.routines = [Routine(name: "Push", blocks: [block])]
    let restored = try JournalBackup.read(JournalBackup(journal).encoded()).journal
    XCTAssertEqual(restored.settings.options.warmUpPlan, plan)
    XCTAssertEqual(restored.routines.first?.blocks.first, block)
    XCTAssertNil(restored.restUntil)
    XCTAssertEqual(restored.rest(for: bench), 0)
    var invalid = plan
    invalid.steps[0].percent = 100
    XCTAssertTrue(invalid.preview(for: block, target: 225, settings: journal.settings).isEmpty)
  }
}
