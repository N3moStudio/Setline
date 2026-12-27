import Foundation
import XCTest

@testable import SetlineCore

final class MixedUnitTransferTests: XCTestCase {
  private let bench = Exercise(
    id: "bench", name: "Bench Press", category: "Push", equipment: "Barbell",
    target: "Chest", metric: .weightReps, aliases: [])
  private let row = Exercise(
    id: "row", name: "Dumbbell Row", category: "Pull", equipment: "Dumbbells",
    target: "Upper back", metric: .weightReps, aliases: [])

  private func workout() -> Session {
    let date = Date(timeIntervalSince1970: 1_775_000_000)
    return Session(
      start: date, end: date.addingTimeInterval(1800), name: "Mixed",
      blocks: [
        Block(
          exercise: bench,
          sets: [
            Entry(kg: Unit.lb.kilos(130), reps: 10, done: true),
            Entry(kg: Unit.lb.kilos(132.5), reps: 8, done: true),
          ], note: "Private reminder", loggedWeightUnit: .lb),
        Block(exercise: row, sets: [Entry(kg: 25, reps: 12, done: true)]),
      ], loggedUnit: .kg)
  }

  func testCSVAndNativeTransfersKeepOriginalWeightsWithoutChangingRecipientSettings() throws {
    let session = workout()
    let pack = SetlinePack.export(Journal(), workouts: [session])
    let csv = SetlineCSV.workouts([session], includeNotes: false)
    let records = try SetlineCSV.records(csv)
    XCTAssertEqual(records.first?.last, "Exercise unit")
    XCTAssertEqual(records.dropFirst().compactMap(\.last), ["lb", "lb", ""])
    XCTAssertEqual(Double(records[1][5]), Unit.lb.kilos(130))
    var recipient = Journal()
    recipient.settings.unit = .lb
    recipient.settings.setWeightUnit(.kg, for: bench)
    for bytes in [Data(csv.utf8), try pack.encoded()] {
      let imported = try SetlinePack.read(bytes, library: [bench, row])
      let plan = try ImportPlan(imported, into: recipient, catalog: [bench, row])
      let restored = plan.applying(to: recipient)
      let saved = try XCTUnwrap(restored.history.first)
      XCTAssertEqual(saved.loggedUnit, .kg)
      XCTAssertEqual(saved.blocks.map(\.loggedWeightUnit), [.lb, nil])
      XCTAssertEqual(
        saved.blocks.map { $0.sets.map(\.kg) }, session.blocks.map { $0.sets.map(\.kg) })
      XCTAssertEqual(saved.load, session.load)
      XCTAssertEqual(restored.settings, recipient.settings)
      XCTAssertNil(saved.blocks.first?.note)
    }
  }

  func testReviewUsesSavedExerciseUnitForBothSidesOfComparison() {
    let session = workout()
    var earlier = session
    earlier.id = UUID()
    earlier.start = session.start.addingTimeInterval(-86_400)
    earlier.blocks[0].loggedWeightUnit = nil
    earlier.blocks[0].sets = [Entry(kg: Unit.lb.kilos(120), reps: 9, done: true)]
    var journal = Journal(history: [session, earlier])
    journal.settings.unit = .lb
    journal.settings.setWeightUnit(.kg, for: bench)
    let report = journal.report(for: [session], includeNotes: false)
    XCTAssertTrue(report.contains("130 lb × 10 reps"))
    XCTAssertTrue(report.contains("120 lb × 9 reps"))
    XCTAssertTrue(report.contains("25 kg × 12 reps"))
    XCTAssertFalse(report.contains("Private reminder"))
  }

  func testUnrelatedCSVColumnsDoNotCreateDisplayOverrides() throws {
    for text in [
      "title,start_time,exercise_title,weight_lbs,reps,exercise_unit\nUpper,2026-06-01,Bench Press,100,6,kg",
      "Date,Exercise,Weight,Unit,Reps,Exercise unit\n2026-06-01,Bench Press,100,lb,6,kg",
    ] {
      let pack = try SetlinePack.read(Data(text.utf8), library: [bench])
      let session = try XCTUnwrap(pack.workouts.first)
      XCTAssertEqual(session.loggedUnit, .lb)
      XCTAssertNil(session.blocks.first?.loggedWeightUnit)
      XCTAssertEqual(session.blocks.first?.sets.first?.kg, Unit.lb.kilos(100))
    }
  }

  func testConflictingBlockDisplayUnitsAndInvalidValuesReportTheirRow() {
    let prefix = "2026-06-01,Bench Press,\(UUID()),\(UUID()),kg,45,8,"
    for incompatible in ["kg", "invalid"] {
      let csv = """
        Start,Exercise,Workout ID,Block ID,Unit,kg,Reps,Exercise unit
        \(prefix)lb
        \(prefix)\(incompatible)
        """
      XCTAssertThrowsError(try SetlinePack.read(Data(csv.utf8), library: [bench])) {
        XCTAssertTrue($0.localizedDescription.contains("Row 3"))
      }
    }
  }
}
