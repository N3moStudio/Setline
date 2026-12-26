import XCTest

@testable import SetlineCore

final class StatsDetailTests: XCTestCase {
  private let pulldown = Exercise(
    id: "pulldown", name: "Cable Lat Pulldown", category: "Pull",
    equipment: "Cable", target: "Back", metric: .weightReps, aliases: [],
    secondary: ["Lats", "Biceps"])
  private let work = Entry(kg: 40, reps: 10, done: true)
  private let warmUp = Entry(kg: 50, reps: 2, done: true, warmup: true)

  func testDistributionUsesPrimaryTargetAndMapAvoidsDoubleCounting() {
    var full = pulldown
    full.target = "Full body"
    full.secondary = nil
    let session = Session(blocks: [
      Block(exercise: pulldown, sets: [work, work, warmUp, Entry()]),
      Block(exercise: full, sets: [work]),
    ])
    let heat = MuscleHeat([session])
    XCTAssertEqual(heat.sets(for: ["Back", "Lats"]), 3)
    XCTAssertEqual(heat.sets(for: ["Biceps"]), 3)
    XCTAssertEqual(heat.sets(for: ["Chest"]), 1)
    let counts = Dictionary(
      uniqueKeysWithValues: Journal(history: [session]).muscleSets(since: .distantPast))
    let comparison = MuscleComparison(
      selected: counts, previous: ["Upper back": 1, "Lats": 3, "Custom": 1])
    XCTAssertEqual(comparison.axes.first(where: { $0.title == "Back" })?.previous, 4)
    XCTAssertEqual(comparison.axes.first(where: { $0.title == "Back" })?.selected, 2)
    XCTAssertEqual(comparison.axes.first(where: { $0.title == "Arms" })?.selected, 0)
    XCTAssertEqual(comparison.maximum, 4)
    XCTAssertEqual(comparison.axes.map(\.selected).reduce(0, +), 3)
    XCTAssertEqual(comparison.axes.map(\.previous).reduce(0, +), 5)
    XCTAssertEqual(MuscleComparison(selected: [:], previous: [:]).maximum, 0)
  }

  func testMainExercisesAndRecordsExcludeWarmupsAndDuplicateBlocks() {
    var renamed = pulldown
    renamed.name = "Pulldown"
    let block = Block(exercise: pulldown, sets: [work, warmUp])
    let book = Journal(
      history: [
        Session(blocks: [block, block]),
        Session(blocks: [Block(exercise: pulldown, sets: [warmUp])]),
        Session(blocks: [block]),
      ], overrides: [pulldown.id: renamed])
    XCTAssertEqual(book.exerciseRanks.count, 1)
    XCTAssertEqual(book.exerciseRanks.first?.count, 2)
    XCTAssertEqual(book.exerciseRanks.first?.exercise.name, "Pulldown")
    XCTAssertEqual(book.exerciseRanks.first?.heaviest, 40)
  }

  func testPeriodRespectsFirstWeekdayAndExcludesFutureWorkouts() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
    calendar.firstWeekday = 2
    let monday = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 3, day: 9)))
    let now = monday.addingTimeInterval(45)
    let previous = monday.addingTimeInterval(-1)
    let book = Journal(history: [
      Session(start: previous), Session(start: monday), Session(start: now.addingTimeInterval(2)),
    ])
    XCTAssertEqual(
      book.completedSessions(in: .week, containing: now, calendar: calendar, now: now).map(\.start),
      [monday])
    XCTAssertEqual(
      book.completedSessions(in: .week, containing: previous, calendar: calendar, now: now).map(
        \.start), [previous])
    XCTAssertEqual(
      book.completedSessions(in: .month, containing: now, calendar: calendar, now: now).map(
        \.start), [monday, previous])
  }
}
