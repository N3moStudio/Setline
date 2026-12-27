import XCTest

@testable import SetlineCore

final class ActiveRoutineTests: XCTestCase {
  private func catalog() throws -> [Exercise] {
    let resources = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources")
    let base = try JSONDecoder().decode(
      [Exercise].self, from: Data(contentsOf: resources.appendingPathComponent("catalog.json")))
    let manifest = try Data(contentsOf: resources.appendingPathComponent("Art/Exercises.json"))
    return try ExerciseCollection(data: manifest, base: base).catalog(from: base)
  }

  func testAllSuggestedAndStarterRoutinesUseOnlyActiveExercises() throws {
    let active = try catalog()
    XCTAssertEqual(active.count, 451)
    let available = Set(active.map(\.id))
    let suggestions = DiscoverRoutine.library(active).map(\.routine)
    XCTAssertEqual(suggestions.count, 37)
    XCTAssertEqual(suggestions.flatMap(\.blocks).count, 150)
    let starters = Routine.examples(active)
    XCTAssertEqual(starters.map(\.name), ["Upper Day", "Full Body A"])
    XCTAssertEqual(starters.map { $0.blocks.count }, [6, 5])
    XCTAssertEqual(starters.map(\.setCount), [16, 14])
    for routine in suggestions + starters {
      XCTAssertTrue(routine.valid, routine.name)
      let ids = Set(routine.blocks.map(\.exercise.id))
      XCTAssertEqual(ids.count, routine.blocks.count, routine.name)
      XCTAssertTrue(ids.isSubset(of: available), routine.name)
    }
  }

  func testUnavailableMovementDoesNotProducePartialSuggestion() throws {
    let active = try catalog().filter { $0.id != "air-bike-ride" }
    let suggestions = DiscoverRoutine.library(active)
    XCTAssertFalse(suggestions.contains { $0.id == "Mixed Intervals" })
    XCTAssertTrue(suggestions.contains { $0.id == "Bike & Row" })
  }
}
