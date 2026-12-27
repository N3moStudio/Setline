import Foundation
import XCTest

@testable import SetlineCore

final class SupersetTransferTests: XCTestCase {
  private func read(_ csv: String) throws -> SetlinePack {
    try SetlinePack.read(Data(csv.utf8), library: [])
  }

  func testHevyAlternatingRoundsAndGroupsAreScopedToTheirWorkout() throws {
    let csv = """
      title,start_time,exercise_title,superset_id,set_index,reps
      Upper,2026-06-01,Push Up,0,0,10
      Upper,2026-06-01,Row,0,0,12
      Upper,2026-06-01,Push Up,0,1,8
      Upper,2026-06-01,Row,0,1,9
      Upper,2026-06-01,Curl,1,0,10
      Upper,2026-06-01,Press,1,0,8
      Upper,2026-06-01,Chin Up,,0,5
      Upper,2026-06-02,Push Up,0,0,11
      Upper,2026-06-02,Row,0,0,13
      """
    let history = try read(csv).workouts.sorted { $0.start < $1.start }
    XCTAssertEqual(history.count, 2)
    let first = try XCTUnwrap(history.first?.blocks)
    let second = try XCTUnwrap(history.last?.blocks)
    XCTAssertEqual(first.linkLayout, [1, 1, 2, 2, nil])
    XCTAssertEqual(second.linkLayout, [1, 1])
    XCTAssertNotEqual(first.first?.supersetID, second.first?.supersetID)
    XCTAssertEqual(first.map { $0.sets.map(\.reps) }, [[10, 8], [12, 9], [10], [8], [5]])
  }

  func testLinksAndRepRangesRoundTripWithoutLeakingNotesOrOverwritingActuals() throws {
    let session = try XCTUnwrap(
      read(
        """
        Date,Exercise,Set,Reps,Superset ID,Target reps min,Target reps max,Exercise note
        2026-06-01,Push Up,1,14,A,8,12,secret
        2026-06-01,Push Up,2,7,A,8,12,
        2026-06-01,Row,1,8,A,,,
        """
      ).workouts.first)
    let csv = SetlineCSV.workouts([session], includeNotes: false)
    XCTAssertFalse(csv.contains("secret"))
    let restored = try XCTUnwrap(read(csv).workouts.first)
    XCTAssertEqual(restored.blocks.map(\.supersetID), session.blocks.map(\.supersetID))
    XCTAssertEqual(restored.blocks.linkLayout, [1, 1])
    let sets = try XCTUnwrap(restored.blocks.first?.sets)
    XCTAssertEqual(sets.map(\.reps), [14, 7])
    XCTAssertEqual(sets.map(\.repRange), [RepRange(low: 8, high: 12), RepRange(low: 8, high: 12)])
    XCTAssertNil(restored.blocks.last?.sets.first?.repRange)
    XCTAssertEqual(Routine.from(restored).blocks.linkLayout, [1, 1])
  }

  func testHevyTemplatePreservesLinksAndDropsIncompletePairs() throws {
    let pack = try read(
      """
      title,start_time,exercise_title,superset_id,set_index,reps
      TEMPLATE - Upper - NOT COMPLETED,2026-06-01,Push Up,1,0,10
      TEMPLATE - Upper - NOT COMPLETED,2026-06-01,Row,1,0,12
      TEMPLATE - Upper - NOT COMPLETED,2026-06-01,Curl,2,0,8
      TEMPLATE - Upper - NOT COMPLETED,2026-06-01,Press,,0,9
      """)
    XCTAssertEqual(pack.routines.first?.blocks.linkLayout, [1, 1, nil, nil])
    XCTAssertTrue(pack.workouts.isEmpty)
  }

  func testReorderedSetlineRowsKeepTheCorrectNotesAndExerciseBlocks() throws {
    let first = UUID()
    let second = UUID()
    let third = UUID()
    let pack = try read(
      """
      Date,Exercise,Block ID,Reps,Superset ID,Exercise note
      2026-06-01,Push Up,\(first),10,A,
      2026-06-01,Row,\(second),12,A,
      2026-06-01,Push Up,\(first),8,,Lower slowly
      2026-06-01,Row,\(second),9,A,Short pause
      2026-06-01,Push Up,\(third),5,,
      """)
    let blocks = try XCTUnwrap(pack.workouts.first?.blocks)
    XCTAssertEqual(blocks.map(\.id), [first, second, third])
    XCTAssertEqual(blocks.map { $0.sets.map(\.reps) }, [[10, 8], [12, 9], [5]])
    XCTAssertEqual(blocks.map { $0.note?.texts.first }, ["Lower slowly", "Short pause", nil])
    XCTAssertEqual(blocks.linkLayout, [1, 1, nil])
  }

  func testOldCSVDefaultsAndEmptyLinks() throws {
    let workout = try XCTUnwrap(
      read(
        """
        Date,Exercise,Reps
        2026-06-01,Push Up,12
        2026-06-01,Row,10
        """
      ).workouts.first)
    XCTAssertEqual(workout.blocks.linkLayout, [nil, nil])
    XCTAssertTrue(workout.blocks.flatMap(\.sets).allSatisfy { $0.repRange == nil })
    let noLinks = try read(
      """
      title,start_time,exercise_title,superset_id,set_index,reps
      Upper,2026-06-01,Push Up,null,0,10
      Upper,2026-06-01,Row,null,0,12
      """)
    XCTAssertEqual(noLinks.workouts.first?.blocks.linkLayout, [nil, nil])
  }

  func testInvalidRangesAndConflictingMembershipReportRow() {
    for row in ["12,12,8", "12,8,8", "12,2.5,5", "12,,10", "12,8,", "12,0,10"] {
      XCTAssertThrowsError(
        try read("Date,Exercise,Reps,Target reps min,Target reps max\n2026-06-01,Push Up,\(row)")
      ) {
        XCTAssertTrue($0.localizedDescription.contains("Row 2"))
      }
    }
    XCTAssertThrowsError(
      try read("Date,Exercise,Seconds,Target reps min,Target reps max\n2026-06-01,Plank,30,8,10"))
    XCTAssertThrowsError(
      try read(
        """
        Date,Exercise,Set,Reps,Superset ID
        2026-06-01,Push Up,1,12,A
        2026-06-01,Push Up,2,10,B
        """)
    ) {
      XCTAssertTrue($0.localizedDescription.contains("Row 3"))
    }
  }
}
