import XCTest

@testable import SetlineCore

final class FormGuideTests: XCTestCase {
  private var catalog: [Exercise] {
    get throws {
      let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Resources/catalog.json")
      return try JSONDecoder().decode([Exercise].self, from: Data(contentsOf: url))
    }
  }

  func testEveryBundledMovementHasDistinctOrderedSteps() throws {
    let movements = try catalog
    XCTAssertFalse(movements.isEmpty)
    for exercise in movements {
      let steps = FormGuide.steps(for: exercise)
      XCTAssertGreaterThanOrEqual(steps.count, 3, exercise.name)
      XCTAssertEqual(Set(steps).count, steps.count, exercise.name)
      for step in steps {
        XCTAssertFalse(step.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, exercise.name)
      }
    }
  }

  func testEquipmentAndMovementVariantsUseTheRightCues() throws {
    let exercises = try catalog
    func instructions(_ id: String) throws -> String {
      let exercise = try XCTUnwrap(exercises.first { $0.id == id })
      return FormGuide.steps(for: exercise).joined(separator: " ").lowercased()
    }
    XCTAssertTrue(try instructions("flat-barbell-bench-press").contains("spotter"))
    XCTAssertTrue(try instructions("wide-grip-cable-lat-pulldown").contains("overhand"))
    XCTAssertFalse(try instructions("underhand-cable-lat-pulldown").contains("overhand"))
    XCTAssertTrue(try instructions("45-bench-back-extension").contains("hip crease"))
    XCTAssertNotEqual(
      try instructions("conventional-barbell-deadlift"),
      try instructions("barbell-romanian-deadlift"))
    XCTAssertNotEqual(
      try instructions("sled-leg-press-calf-raise"),
      try instructions("45-sled-leg-press"))
    XCTAssertNotEqual(
      try instructions("suspension-ring-row"),
      try instructions("suspension-ring-biceps-curl"))
  }

  func testCustomMovementCannotBorrowStepsFromNameOrArtwork() throws {
    var exercise = try XCTUnwrap(catalog.first)
    exercise.artwork = exercise.id
    exercise.id = UUID().uuidString
    XCTAssertTrue(FormGuide.steps(for: exercise).isEmpty)
  }
}
