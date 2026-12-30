import Foundation
import XCTest

@testable import SetlineCore

final class TransferWorkflowTests: XCTestCase {
  private let ex = Exercise(
    id: "press", name: "Flat Barbell Bench Press", category: "Push", equipment: "Barbell",
    target: "Chest", metric: .weightReps, aliases: [])
  private var plan: Routine {
    Routine(
      name: "Push", blocks: [Block(exercise: ex, sets: [Entry(kg: 40, reps: 6)])],
      instructions: "Private instructions")
  }
  private func session(_ name: String, _ days: Int = 0) -> Session {
    let start = Date(timeIntervalSince1970: 1_775_304_000 + Double(days) * 86400)
    return Session(
      start: start, end: start.addingTimeInterval(90), name: name,
      blocks: [
        Block(
          exercise: ex, sets: [Entry(kg: 40, reps: 8, done: true)], note: "Private exercise",
          pinnedAtFinish: "Private pin")
      ], note: "Private session")
  }

  func testSelectingRoutineDoesNotMixInWorkoutHistoryAndNextIsSeparate() throws {
    let routine = plan
    let history = [session("Do not export")]
    var batch = TransferBatch(.routines, routines: [routine, plan], workouts: history)
    XCTAssertThrowsError(try batch.file(.setline, journal: Journal()))
    batch.toggle([routine.id])
    let file = try batch.file(.setline, journal: Journal(history: history))
    let pack = try SetlinePack.read(file.data, library: [ex])
    XCTAssertEqual(pack.routines.map(\.id), [routine.id])
    XCTAssertTrue(pack.workouts.isEmpty)
    XCTAssertNil(pack.routines[0].instructions)
    let completed = TransferReceipt(
      target: .hevy, incoming: false, summary: "", routines: 1, workouts: [])
    guard case .exportHistory(.hevy) = completed.next(hasHistory: true) else {
      return XCTFail("Missing Hevy follow-up")
    }
    XCTAssertNil(completed.next(hasHistory: false))
    XCTAssertThrowsError(try batch.file(.strong, journal: Journal()))
  }

  func testImportedHistoryFollowUpUsesOnlyNewSessionsAndResetsConsent() throws {
    let saved = session("Already saved", -2)
    let included = session("Upper")
    let excluded = session("Not selected", -1)
    let log = Journal(history: [saved])
    let package = SetlinePack.export(
      log, workouts: [saved, included, excluded], includeNotes: true)
    let result = try ImportPlan(
      package, into: log, catalog: [ex], selection: HistorySelection(excluded: [excluded.id]))
    let receipt = TransferReceipt(
      target: .setline, incoming: true, summary: "", routines: 0, workouts: result.workouts)
    guard case .codex = receipt.next(hasHistory: false) else { return XCTFail() }
    var batch = receipt.codexBatch()
    let applied = result.applying(to: log)
    XCTAssertEqual(batch.chosenWorkouts.map(\.id), [included.id])
    let file = try batch.file(.codex, journal: applied)
    XCTAssertTrue(file.filename.hasSuffix(".md"))
    let text = String(decoding: file.data, as: UTF8.self)
    XCTAssertTrue(text.contains("Upper"))
    XCTAssertFalse(text.contains("Private"))
    XCTAssertFalse(text.contains("Already saved"))
    XCTAssertFalse(text.contains("Not selected"))
    XCTAssertFalse(text.contains("Previous working sets"))
    batch.includeNotes = true
    XCTAssertTrue(batch.markdown(applied).contains("Private session"))
    batch.toggle([included.id])
    XCTAssertFalse(batch.includeNotes)
    XCTAssertNil(
      TransferReceipt(
        target: .codex, incoming: false, summary: "", routines: 0, workouts: result.workouts
      ).next(hasHistory: true))
  }

  func testOnlyHistoryFromMixedFileAndDateFilter() throws {
    let first = session("Early", -12)
    let last = session("Late")
    let package = SetlinePack.export(Journal(), routines: [plan], workouts: [first, last])
    let subset = package.onlyWorkouts()
    try subset.validate()
    XCTAssertTrue(subset.routines.isEmpty)
    var batch = TransferBatch(.history, workouts: subset.workouts)
    batch.toggle(Set(batch.visibleWorkouts(days: 7, now: last.start).map(\.id)))
    XCTAssertEqual(batch.chosenWorkouts.map(\.id), [last.id])
    for target in [TransferTarget.setline, .csv] {
      let file = try batch.file(target, journal: Journal())
      let parsed = try SetlinePack.read(file.data, library: [ex])
      XCTAssertEqual(parsed.workouts.map(\.name), ["Late"])
    }
  }
}
