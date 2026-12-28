import Foundation
import XCTest

@testable import SetlineCore

final class SideTransferTests: XCTestCase {
  private let row = Exercise(
    id: "bench-supported-single-arm-dumbbell-row", name: "Single Arm Dumbbell Row",
    category: "Pull", equipment: "Dumbbells", target: "Back", metric: .weightReps, aliases: [])

  private func workout() -> Session {
    let date = Date(timeIntervalSince1970: 1_775_000_000)
    let block = Block(
      exercise: row,
      sets: [
        Entry(kg: Unit.lb.kilos(40), reps: 10, done: true, rpe: 8.5, repsPerSide: true),
        Entry(kg: 18, reps: 15, done: true, repsPerSide: false),
        Entry(kg: 17, reps: 12, done: true),
      ], note: "Secret, \"smooth\"\nsecond line", pinnedAtFinish: "Secret pin",
      loggedWeightUnit: .lb)
    return Session(
      start: date, end: date.addingTimeInterval(3900), name: "Pull, A", blocks: [block],
      loggedUnit: .kg, note: "Secret workout")
  }

  func testSetlineTransfersKeepSideMarkersIndependentOfExerciseDefault() throws {
    var session = workout()
    session.blocks[0].exercise.perSideOverride = false
    let pack = SetlinePack.export(Journal(), workouts: [session])
    let exerciseCSV = SetlineCSV.library(pack)
    let library = try SetlinePack.read(Data(exerciseCSV.utf8), library: [])
    XCTAssertEqual(library.exercises.first?.perSideOverride, false)
    let csv = SetlineCSV.workouts([session], includeNotes: false)
    for file in [Data(csv.utf8), try pack.encoded()] {
      let imported = try SetlinePack.read(file, library: [row])
      let block = try XCTUnwrap(imported.workouts.first?.blocks.first)
      XCTAssertEqual(block.exercise.perSideOverride, false)
      XCTAssertEqual(block.sets.map(\.repsPerSide), [true, false, nil])
      XCTAssertEqual(block.sets.map(\.reps), [10, 15, 12])
      XCTAssertEqual(block.sets.map(\.totalReps), [20, 15, 12])
      XCTAssertNil(block.note)
    }
  }

  func testHevyAndLegacyRowsDoNotDoubleEvenOnKnownSingleArmExercise() throws {
    XCTAssertTrue(row.usesPerSideReps)
    for csv in [
      "Date,Exercise,kg,Reps\n2026-06-01,\(row.name),18,17",
      "title,start_time,exercise_title,weight_kg,reps,reps_per_side\nPull,2026-06-01,\(row.name),18,17,true",
    ] {
      let pack = try SetlinePack.read(Data(csv.utf8), library: [row])
      let set = try XCTUnwrap(pack.workouts.first?.blocks.first?.sets.first)
      XCTAssertNil(set.repsPerSide)
      XCTAssertEqual(set.totalReps, 17)
      let outgoing = try SetlineCSV.strongWorkouts(pack.workouts, includeNotes: false)
      XCTAssertEqual(try SetlineCSV.records(outgoing)[1][6], "17")
    }
  }

  func testChatOnlyConvertsExplicitSideCounts() throws {
    let chat = """
      {"workouts":[{"date":"2026-05-30","name":"Pull","unit":"kg","exercises":[
        {"name":"\(row.name)","sets":[{"weight":12,"reps":7,"repsPerSide":true},{"weight":12,"reps":13}]}
      ]}]}
      """
    let pack = try SetlinePack.read(Data(chat.utf8), library: [row])
    XCTAssertEqual(pack.workouts.first?.blocks.first?.sets.map(\.totalReps), [14, 13])
  }

  func testUnclearRepFlagsAndTimedSetsAreRejected() {
    for csv in [
      "Date,Exercise,kg,Reps,Reps per side\n2026-06-01,\(row.name),18,10,both",
      "Date,Exercise,Seconds,Reps per side\n2026-06-01,Plank,35,true",
    ] {
      XCTAssertThrowsError(try SetlinePack.read(Data(csv.utf8), library: [row])) {
        XCTAssertTrue($0.localizedDescription.contains("Row 2"))
      }
    }
  }

  func testStrongLayoutCombinesRepsOnceKeepsKgAndHonorsConsent() throws {
    var session = workout()
    session.blocks[0].sets.append(Entry(kg: 25, reps: 20, repsPerSide: true))
    let csv = try SetlineCSV.strongWorkouts([session], includeNotes: false) { _ in "Dumbbell Row" }
    XCTAssertTrue(
      csv.hasPrefix(
        "Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE\r\n"
      ))
    XCTAssertFalse(csv.contains("Secret"))
    let records = try SetlineCSV.records(csv)
    XCTAssertEqual(records.count, 4)
    XCTAssertTrue(records.allSatisfy { $0.count == 12 })
    XCTAssertEqual(
      Array(records[1].dropFirst()),
      [
        "Pull, A", "1h 5m", "Dumbbell Row", "1", "18.1436948", "20", "0", "0", "", "", "8.5",
      ])
    XCTAssertEqual(records.dropFirst().map { $0[6] }, ["20", "15", "12"])
    let visible = try SetlineCSV.records(SetlineCSV.strongWorkouts([session], includeNotes: true))
    XCTAssertEqual(visible[1][9], "Secret, \"smooth\"\nsecond line · Secret pin")
    XCTAssertEqual(visible[1][10], "Secret workout")
  }

  func testStrongWorkoutBoundariesAndTimeDistance() throws {
    let first = workout()
    let run = Exercise(
      id: "run", name: "Run", category: "Conditioning", equipment: "Other",
      target: "Full body", metric: .distanceTime, aliases: [])
    var second = first
    second.id = UUID()
    second.blocks.append(
      Block(exercise: run, sets: [Entry(seconds: 360, meters: 1250, done: true)]))
    XCTAssertThrowsError(try SetlineCSV.strongWorkouts([second, first], includeNotes: false))
    second.start = first.start.addingTimeInterval(86400)
    second.end = second.start.addingTimeInterval(900)
    second.blocks[0].sets[0].type = .warmup
    let csv = try SetlineCSV.strongWorkouts([second, first], includeNotes: false)
    let rows = try SetlineCSV.records(csv)
    XCTAssertEqual(rows[1][0], rows[3][0])
    XCTAssertNotEqual(rows[3][0], rows[4][0])
    XCTAssertEqual(rows[4][2], "15m")
    XCTAssertEqual(rows.dropFirst().map { $0[4] }, ["1", "2", "3", "W", "1", "2", "1"])
    XCTAssertEqual(Array(rows[7][5...8]), ["0", "0", "1.25", "360"])
  }
}
