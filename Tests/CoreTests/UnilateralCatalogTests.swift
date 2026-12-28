import XCTest

@testable import SetlineCore

final class UnilateralCatalogTests: XCTestCase {
  private func library() throws -> [String: Exercise] {
    let resources = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources")
    let base = try JSONDecoder().decode(
      [Exercise].self, from: Data(contentsOf: resources.appendingPathComponent("catalog.json")))
    let index = try ExerciseCollection(
      data: Data(contentsOf: resources.appendingPathComponent("Art/Exercises.json")), base: base)
    let catalog = index.catalog(from: base)
    return Dictionary(
      uniqueKeysWithValues: try catalog.map { (try XCTUnwrap(index.byID[$0.id]).name, $0) })
  }

  func testPerSideDefaultsCoverTheBundledGuides() throws {
    let catalog = try library()
    XCTAssertEqual(catalog.count, 451)
    let defaults = catalog.values.filter(\.usesPerSideReps)
    XCTAssertEqual(defaults.count, 87)
    XCTAssertEqual(defaults.filter { $0.metric == .weightReps }.count, 57)
    XCTAssertEqual(defaults.filter { $0.metric == .reps }.count, 30)
    for (name, exercise) in catalog {
      if name.contains("Single Arm") || name.contains("Single Leg") || name.contains("Lunge")
        || name.contains("Split Squat")
      {
        XCTAssertTrue(exercise.usesPerSideReps, name)
      }
      if !exercise.metric.repsRequired { XCTAssertFalse(exercise.usesPerSideReps, name) }
    }
  }

  func testGuidedMovementDeterminesTheDefaultEvenWithSimilarNames() throws {
    let catalog = try library()
    for name in [
      "Dumbbell Row", "Concentration Curl", "Kettlebell Clean", "Triceps Extension (Cable)",
      "Standing Leg Curls", "Step Up", "Shoulder Taps", "Cable Core Pallof Press", "Dead Bug",
      "Hip Abduction (Cable)", "Renegade Row (Dumbbell)", "One Arm Push Up",
    ] {
      XCTAssertTrue(try XCTUnwrap(catalog[name]).usesPerSideReps, name)
    }
    for name in [
      "Bent Over Row (Dumbbell)", "Bicep Curl (Dumbbell)", "Hammer Curl (Dumbbell)",
      "Kettlebell Swing", "Triceps Extension (Dumbbell)", "Seated Leg Curl (Machine)",
      "Lateral Box Jump", "Plank Pushup", "Russian Twist (Weighted)", "Flutter Kicks",
      "Hip Abduction (Machine)", "Iso-Lateral Row (Machine)", "Lateral Raise (Cable)",
      "Side Plank", "Suitcase Carry (Dumbbell)", "Split Jerk",
    ] {
      XCTAssertFalse(try XCTUnwrap(catalog[name]).usesPerSideReps, name)
    }
  }

  func testOverridesRespectTrackingTypeAndSurviveCoding() throws {
    var row = try XCTUnwrap(library()["Dumbbell Row"])
    row.name = "Renamed Row"
    row.aliases = []
    XCTAssertTrue(row.usesPerSideReps)
    row.perSideOverride = false
    XCTAssertTrue(row.defaultsToPerSide)
    XCTAssertFalse(row.usesPerSideReps)
    row.perSideOverride = nil
    XCTAssertTrue(row.usesPerSideReps)
    row.id = "custom"
    row.name = "Single Arm Cable Row"
    XCTAssertFalse(row.usesPerSideReps)
    row.perSideOverride = true
    let saved = try JSONDecoder().decode(Exercise.self, from: JSONEncoder().encode(row))
    XCTAssertTrue(saved.usesPerSideReps)
    for metric in Metric.allCases {
      row.metric = metric
      XCTAssertEqual(row.usesPerSideReps, metric.repsRequired)
    }
  }
}
