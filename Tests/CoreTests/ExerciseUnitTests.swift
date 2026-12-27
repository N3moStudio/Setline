import Foundation
import XCTest

@testable import SetlineCore

final class ExerciseUnitTests: XCTestCase {
  private let press = Exercise(
    id: "bench", name: "Bench Press", category: "Push", equipment: "Barbell",
    target: "Chest", metric: .weightReps, aliases: [])
  private let fly = Exercise(
    id: "fly", name: "Chest Fly", category: "Push", equipment: "Machine",
    target: "Chest", metric: .weightReps, aliases: [])
  private let when = Date(timeIntervalSince1970: 1_777_777_777)

  private func workout() -> Session {
    Session(
      start: when,
      blocks: [
        Block(
          exercise: press, sets: [Entry(kg: Unit.lb.kilos(100), reps: 8, done: true, rpe: 7.5)]),
        Block(exercise: fly, sets: [Entry(kg: 25, reps: 12, done: true)]),
      ])
  }

  func testExplicitChoiceFollowsExerciseIDAndDefaultCanBeRestored() throws {
    let data = try JSONEncoder().encode(Settings())
    XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("exerciseWeightUnits"))
    var settings = try JSONDecoder().decode(Settings.self, from: data)
    settings.setWeightUnit(.lb, for: press)
    settings.unit = .kg
    XCTAssertEqual(settings.weightUnit(for: press), .lb)
    XCTAssertEqual(settings.weightUnit(for: fly), .kg)
    var renamed = press
    renamed.name = "Wide Bench"
    XCTAssertEqual(settings.weightUnit(for: renamed), .lb)
    settings.setWeightUnit(nil, for: renamed)
    XCTAssertEqual(settings.weightUnit(for: press), .kg)
    XCTAssertNil(settings.exerciseWeightUnits)
  }

  func testNonWeightedMovementsCannotAcquireUnitOverrides() throws {
    for metric in Metric.allCases {
      var ex = fly
      ex.metric = metric
      var settings = Settings()
      settings.setWeightUnit(.kg, for: ex)
      XCTAssertEqual(settings.preferredWeightUnit(for: ex), metric.weight ? .kg : nil)
    }
    var bad = workout()
    bad.end = when.addingTimeInterval(120)
    bad.blocks[1].exercise.metric = .reps
    bad.blocks[1].loggedWeightUnit = .lb
    let backup = try JournalBackup(Journal(history: [bad])).encoded()
    XCTAssertThrowsError(try JournalBackup.read(backup))
  }

  func testSwitchingUnitsLeavesActiveLoadRPEAndTimerUnchanged() throws {
    var log = Journal(current: workout())
    log.settings.options.weightStep = 1.25
    log.setRest(95, for: fly)
    log.restStartedAt = when
    log.restUntil = when.addingTimeInterval(95)
    let before = log.current
    for _ in 0..<50 {
      log.settings.setWeightUnit(.kg, for: fly)
      log.settings.setWeightUnit(.lb, for: fly)
    }
    log.settings.setWeightUnit(.kg, for: fly)
    XCTAssertEqual(log.current, before)
    XCTAssertEqual(log.restUntil, when.addingTimeInterval(95))
    XCTAssertEqual(log.rest(for: fly), 95)
    let saved = try JournalBackup.read(JournalBackup(log).encoded()).restoring(over: log)
    XCTAssertEqual(saved, log)
    XCTAssertEqual(saved.settings.weightUnit(for: fly), .kg)
  }

  func testHistoryKeepsOriginalUnitsAndRepeatUsesCurrentPreference() throws {
    var log = Journal(current: workout())
    log.settings.setWeightUnit(.kg, for: fly)
    XCTAssertTrue(log.finish(at: when.addingTimeInterval(1800)))
    let past = try XCTUnwrap(log.history.first)
    XCTAssertEqual(past.loggedUnit, .lb)
    XCTAssertEqual(past.blocks.map(\.loggedWeightUnit), [nil, .kg])
    log.settings.setWeightUnit(nil, for: fly)
    XCTAssertEqual(log.history.first, past)
    XCTAssertEqual(log.settings.weightUnit(for: fly), .lb)
    let copy = past.repeated(at: when.addingTimeInterval(86_400))
    XCTAssertTrue(copy.blocks.allSatisfy { $0.loggedWeightUnit == nil })
    XCTAssertTrue(Routine.from(past).valid)
    XCTAssertEqual(copy.blocks.last?.sets.first?.kg, 25)
    XCTAssertEqual(log.previous(for: fly)?.sets.first?.kg, 25)
  }

  func testExerciseGraphsConvertOnceWhileMuscleAndWorkoutTotalsStayGlobal() throws {
    let record = workout()
    var log = Journal(history: [record])
    log.settings.setWeightUnit(.kg, for: fly)
    let calendar = Calendar(identifier: .gregorian)
    func value(_ group: Grouping, _ key: String, _ metric: VolumeMeasure?) throws -> Double {
      try XCTUnwrap(
        log.series(
          grouping: group, target: key, period: .month, calendar: calendar, measure: metric
        ).first?.value)
    }
    XCTAssertEqual(try value(.exercise, fly.id, .load), 300, accuracy: 1e-9)
    XCTAssertEqual(try value(.exercise, fly.id, nil), 35, accuracy: 1e-9)
    XCTAssertEqual(try value(.exercise, press.id, .load), 800, accuracy: 1e-9)
    XCTAssertEqual(try value(.exercise, fly.id, .reps), 12)
    let expected = 800 + Unit.lb.display(300)
    XCTAssertEqual(try value(.muscle, "Chest", .load), expected, accuracy: 1e-9)
    XCTAssertEqual(try value(.category, "Push", .load), expected, accuracy: 1e-9)
    XCTAssertEqual(log.settings.unit.display(record.load), expected, accuracy: 1e-9)
    XCTAssertEqual(log.bests(fly.id)[12], 25)
  }
}
