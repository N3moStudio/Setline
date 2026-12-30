import XCTest

@testable import SetlineCore

final class StrongImportTests: XCTestCase {
  private let row = Exercise(
    id: "bench-supported-single-arm-dumbbell-row", name: "Bench-Supported Single-Arm Dumbbell Row",
    category: "Pull", equipment: "Dumbbells", target: "Back", metric: .weightReps,
    aliases: ["Dumbbell Row"])

  func testStrongExportReimportsTotalsOnceWithoutPromotingNotes() throws {
    let start = try HistoryDate.local("2025-08-13", time: "12:34:56")
    let entries = SetType.allCases.map { type in
      var entry = Entry(kg: 20.25, reps: 8, done: true, rpe: 8.5, repsPerSide: true)
      entry.type = type
      return entry
    }
    let workout = Session(
      start: start, end: start.addingTimeInterval(3900), name: "Pull, A",
      blocks: [
        Block(
          exercise: row, sets: entries, note: "Steady, controlled\nSecond line",
          pinnedAtFinish: "Reminder")
      ],
      note: "Workout, notes")
    let text = try SetlineCSV.strongWorkouts([workout], includeNotes: true) { _ in "Dumbbell Row" }
    XCTAssertTrue(SetlineCSV.isStrong(text))
    let pack = try SetlineCSV.parseStrong(text, library: [row], unit: .kg)
    let imported = try XCTUnwrap(pack.workouts.first)
    XCTAssertEqual(imported.start, start)
    XCTAssertEqual(imported.end, workout.end)
    XCTAssertEqual(imported.name, workout.name)
    XCTAssertEqual(imported.note, workout.note)
    let block = try XCTUnwrap(imported.blocks.first)
    XCTAssertEqual(block.note?.texts, ["Steady, controlled\nSecond line · Reminder"])
    XCTAssertNil(block.pinnedAtFinish)
    XCTAssertEqual(block.sets.map(\.type), SetType.allCases)
    XCTAssertTrue(
      block.sets.allSatisfy {
        $0.totalReps == 16 && !$0.countsPerSide && $0.kg == 20.25 && $0.rpe == 8.5
      })
    XCTAssertTrue(pack.routines.isEmpty)
    XCTAssertEqual(
      try ImportPlan(pack, into: Journal(history: [workout]), catalog: [row]).changes, 0)
  }

  func testLabelledStrongExportUsesMetersAndSeconds() throws {
    let csv = """
      "Workout #";"Date";"Workout Name";"Duration (sec)";"Exercise Name";"Set Order";"Weight (kg)";"Reps";"RPE";"Distance (meters)";"Seconds";"Notes";"Workout Notes"
      12;2026-06-03 07:12:00;Bike;784;Indoor cycle;1;0;0;;8000;780;"Gym; hill";Early
      """
    XCTAssertTrue(SetlineCSV.isStrong(csv))
    let pack = try SetlineCSV.parseStrong("\u{feff}" + csv, library: [], unit: .kg)
    let session = try XCTUnwrap(pack.workouts.first)
    XCTAssertEqual(session.name, "Bike")
    XCTAssertEqual(session.end, session.start.addingTimeInterval(784))
    let block = try XCTUnwrap(session.blocks.first)
    XCTAssertEqual(block.note?.texts, ["Gym; hill"])
    XCTAssertEqual(block.exercise.metric, .distanceTime)
    XCTAssertEqual(block.sets.first?.meters, 8000)
    XCTAssertEqual(block.sets.first?.seconds, 780)
    XCTAssertThrowsError(try SetlineCSV.parseStrong(csv, library: [], unit: .lb))
  }

  func testLegacyWeightsAreExplicitAndTimeIsNeverGuessed() throws {
    let csv = """
      Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE
      2026-02-01 12:00:00,Run,30s,Jog,1,0,0,0.125,30,,,
      2026-02-02 15:00:00,Pull,,Dumbbell Row,1,50,12,0,0,,,
      """
    let history = try SetlineCSV.parseStrong(csv, library: [row], unit: .lb).workouts
    XCTAssertEqual(history.count, 2)
    XCTAssertEqual(history[0].end, history[0].start.addingTimeInterval(30))
    XCTAssertEqual(history[0].blocks.first?.sets.first?.meters, 125)
    XCTAssertEqual(history[1].end, history[1].start)
    XCTAssertEqual(history[1].blocks.first?.sets.first?.kg, Unit.lb.kilos(50))
    XCTAssertFalse(SetlineCSV.isStrong("Date,Exercise,Reps\n2026-03-01,Bench,8"))
    for bad in ["30", "3h3h", "3oops", "-3m"] {
      XCTAssertThrowsError(
        try SetlineCSV.parseStrong(
          csv.replacingOccurrences(of: "30s", with: bad), library: [row], unit: .kg))
    }
    XCTAssertThrowsError(
      try SetlineCSV.parseStrong(
        csv.replacingOccurrences(of: "Distance", with: "Distance (yards)"), library: [row],
        unit: .kg))
  }
}
