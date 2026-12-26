import XCTest

@testable import SetlineCore

final class RestAlertTests: XCTestCase {
  private let now = Date(timeIntervalSince1970: 1_800_000_000)

  func testAllowingAlertsDoesNotChooseATimer() throws {
    let lift = Exercise(
      id: "bench", name: "Flat Barbell Bench Press", category: "Push", equipment: "Barbell",
      target: "Chest", metric: .weightReps, aliases: [])
    let entry = Entry(kg: 40, reps: 10)
    let block = Block(exercise: lift, sets: [entry])
    let workout = Session(start: now, blocks: [block])
    var log = Journal(current: workout)
    log.settings.options.restAlert = true
    log.mark(block.id, entry.id, now: now)
    XCTAssertNil(log.restUntil)
    XCTAssertTrue(log.alerts.isEmpty)

    log.mark(block.id, entry.id, now: now)
    log.setRest(75, for: lift)
    log.mark(block.id, entry.id, now: now)
    let reminder = try XCTUnwrap(log.alerts.first)
    XCTAssertEqual(reminder.workoutID, workout.id)
    XCTAssertEqual(reminder.fire, now.addingTimeInterval(75))
    log.restUntil = now.addingTimeInterval(90)
    XCTAssertEqual(log.alerts.map(\.id), [reminder.id])
    XCTAssertEqual(log.alerts.first?.fire, now.addingTimeInterval(90))
    log.settings.options.restAlert = false
    XCTAssertTrue(log.alerts.isEmpty)
    XCTAssertEqual(log.restUntil, now.addingTimeInterval(90))
    log.settings.options.restAlert = true
    XCTAssertTrue(log.finish(at: now.addingTimeInterval(10)))
    XCTAssertTrue(log.alerts.isEmpty)
  }

  func testRunningRestKeepsSlotEvenWithFullCalendar() {
    var log = Journal(
      current: Session(start: now), restUntil: now.addingTimeInterval(600),
      scheduled: (0...100).map { Session(start: now.addingTimeInterval(Double($0))) })
    log.settings.options.restAlert = true
    log.settings.options.reminders = true
    log.settings.options.minutesBefore = 0
    let pending = TrainingReminder.upcoming(log.alerts, after: now)
    XCTAssertEqual(pending.count, 60)
    XCTAssertEqual(pending.first?.id, "rest")
    XCTAssertEqual(pending.last?.fire, now.addingTimeInterval(59))
    XCTAssertTrue(pending.allSatisfy { $0.fire > now })
    log.restUntil = nil
    let afterSkip = TrainingReminder.upcoming(log.alerts, after: now)
    XCTAssertTrue(afterSkip.allSatisfy { !$0.rest })
    XCTAssertEqual(afterSkip.last?.fire, now.addingTimeInterval(60))
  }
}
