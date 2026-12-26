import XCTest

@testable import SetlineCore

final class RestAdjustmentTests: XCTestCase {
  private let start = Date(timeIntervalSince1970: 1_800_000_000)
  private let lift = Exercise(
    id: "row", name: "Ring Row", category: "Pull", equipment: "Rings", target: "Back",
    metric: .reps, aliases: [])
  private func at(_ seconds: Double) -> Date { start.addingTimeInterval(seconds) }

  private func workout() -> (Journal, Block) {
    let block = Block(exercise: lift, sets: [Entry(reps: 8), Entry(reps: 7)])
    var log = Journal(current: Session(start: start, blocks: [block]))
    log.settings.options.restAlert = true
    log.setRest(30, for: lift)
    log.mark(block.id, block.sets[0].id, now: start)
    return (log, block)
  }

  func testAdjustingRunningRestReschedulesOnlyThatAlert() {
    var (log, _) = workout()
    let scheduled = Session(start: at(600))
    log.scheduled = [scheduled]
    log.settings.options.reminders = true
    log.settings.options.minutesBefore = 5
    let calendar = log.alerts.filter { !$0.rest }
    XCTAssertEqual(calendar.map(\.fire), [at(300)])
    XCTAssertEqual(log.restStartedAt, start)
    XCTAssertEqual(log.restUntil, at(30))

    log.adjustRest(by: 15, now: at(8))
    XCTAssertEqual(log.restStartedAt, start)
    XCTAssertEqual(log.restUntil, at(45))
    XCTAssertEqual(
      log.alerts.filter(\.rest),
      [TrainingReminder(id: "rest", fire: at(45), rest: true, workoutID: log.current?.id)])
    log.adjustRest(by: -15, now: at(10))
    XCTAssertEqual(log.restStartedAt, start)
    XCTAssertEqual(log.alerts.filter(\.rest).map(\.fire), [at(30)])
    log.skipRest()
    XCTAssertNil(log.restStartedAt)
    XCTAssertNil(log.restUntil)
    XCTAssertEqual(log.alerts, calendar)
    XCTAssertEqual(log.rest(for: lift), 30)
    XCTAssertEqual(log.current?.completed, 1)
    let skipped = log
    log.skipRest()
    log.adjustRest(by: 15, now: at(11))
    XCTAssertEqual(log, skipped)
  }

  func testSubtractingRemainingTimeOrMoreCancelsRest() {
    for remaining in [15.0, 4.0] {
      var (log, _) = workout()
      log.adjustRest(by: -15, now: at(30 - remaining))
      XCTAssertNil(log.restStartedAt)
      XCTAssertNil(log.restUntil)
      XCTAssertTrue(log.alerts.isEmpty)
    }
  }

  func testAddingTimeAfterExpiryStartsFromNow() {
    var (log, _) = workout()
    XCTAssertTrue(TrainingReminder.upcoming(log.alerts, after: at(30)).isEmpty)
    let expired = log
    log.adjustRest(by: 0, now: at(60))
    XCTAssertEqual(log, expired)
    log.adjustRest(by: 15, now: at(60))
    XCTAssertEqual(log.restStartedAt, at(60))
    XCTAssertEqual(log.restUntil, at(75))
    XCTAssertEqual(log.alerts.map(\.fire), [at(75)])
    XCTAssertEqual(log.rest(for: lift), 30)
  }

  func testUndoNextSetAndFinishClearOrReplaceRest() {
    var (log, block) = workout()
    log.mark(block.id, block.sets[0].id, now: at(2))
    XCTAssertNil(log.restStartedAt)
    XCTAssertNil(log.restUntil)
    XCTAssertTrue(log.alerts.isEmpty)
    log.mark(block.id, block.sets[0].id, now: at(3))
    log.adjustRest(by: 15, now: at(4))
    log.mark(block.id, block.sets[1].id, now: at(10))
    XCTAssertEqual(log.restStartedAt, at(10))
    XCTAssertEqual(log.restUntil, at(40))
    XCTAssertEqual(log.alerts.map(\.fire), [at(40)])
    XCTAssertTrue(log.finish(at: at(12)))
    XCTAssertNil(log.restStartedAt)
    XCTAssertNil(log.restUntil)
    XCTAssertTrue(log.alerts.isEmpty)
    XCTAssertEqual(log.history.first?.completed, 2)
  }

  func testLegacyJournalWithoutRestStartKeepsDeadlineAndCanAdjust() throws {
    let (log, _) = workout()
    let encoded = try JSONEncoder().encode(log)
    var old = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
    XCTAssertNotNil(old.removeValue(forKey: "restStartedAt"))
    var loaded = try JSONDecoder().decode(
      Journal.self, from: JSONSerialization.data(withJSONObject: old))
    XCTAssertNil(loaded.restStartedAt)
    XCTAssertEqual(loaded.restUntil, at(30))
    XCTAssertEqual(loaded.alerts, log.alerts)
    loaded.adjustRest(by: 15, now: at(10))
    XCTAssertEqual(loaded.restStartedAt, at(10))
    XCTAssertEqual(loaded.restUntil, at(45))
    let saved = try JSONEncoder().encode(loaded)
    XCTAssertEqual(try JSONDecoder().decode(Journal.self, from: saved), loaded)
  }
}
