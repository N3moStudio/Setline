import Foundation
import XCTest

@testable import SetlineCore

final class ReplacementSuggestionTests: XCTestCase {
  private struct Fixture {
    let collection: ExerciseCollection
    let catalog: [Exercise]
    let families: [[String]]
    init() throws {
      let resources = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources")
      func read(_ path: String) throws -> Data {
        try Data(contentsOf: resources.appendingPathComponent(path))
      }
      let base = try JSONDecoder().decode([Exercise].self, from: read("catalog.json"))
      collection = try ExerciseCollection(data: read("Art/Exercises.json"), base: base)
      catalog = collection.catalog(from: base)
      families = try JSONDecoder().decode([[String]].self, from: read("Art/Alternatives.json"))
    }
    func exercise(_ title: String) throws -> Exercise {
      try XCTUnwrap(catalog.first { collection.byID[$0.id]?.name == title })
    }
    func choices(for item: Exercise, items: [Exercise]? = nil) -> [String] {
      ExerciseAlternatives.rankedIDs(
        for: item, among: items ?? catalog, catalog: catalog, collection: collection,
        families: families)
    }
  }

  func testShelfUsesOtherEquipmentAndLeavesEveryRemainingRowSelectableOnce() throws {
    let f = try Fixture()
    let bench = try f.exercise("Bench Press (Barbell)")
    let alternatives = f.choices(for: bench)
    let matches = f.catalog.filter { $0.id != bench.id }
    let shelf = ExerciseFilters.sections(
      matches, recentIDs: alternatives, limit: 4, forPicker: true)
    XCTAssertEqual(
      shelf.recent.map { f.collection.byID[$0.id]?.name },
      [
        "Bench Press (Dumbbell)", "Bench Press (Smith Machine)", "Bench Press (Cable)",
        "Chest Press (Machine)",
      ])
    XCTAssertEqual((shelf.recent + shelf.results).count, matches.count)
    XCTAssertEqual(Set((shelf.recent + shelf.results).map(\.id)), Set(matches.map(\.id)))
    let filter = ExerciseFilters(equipment: ["Resistance band"], muscles: ["Chest"])
    let filtered = ExerciseFilters.sections(
      matches.filter(filter.matches), recentIDs: alternatives, limit: 4, forPicker: true)
    XCTAssertEqual(filtered.recent, [try f.exercise("Chest Press (Band)")])
  }

  func testNeverInventsSuggestionsFromSimilarNamesOrMuscles() throws {
    let f = try Fixture()
    let bench = try f.exercise("Bench Press (Barbell)")
    let fly = try f.exercise("Chest Fly (Dumbbell)")
    let squat = try f.exercise("Squat (Barbell)")
    let calf = try f.exercise("Standing Calf Raise (Barbell)")
    XCTAssertFalse(f.choices(for: bench).contains(fly.id))
    XCTAssertFalse(f.choices(for: squat).contains(calf.id))
    XCTAssertTrue(f.choices(for: try f.exercise("Swimming")).isEmpty)
    var edited = bench
    edited.name = "Unrelated movement"
    XCTAssertTrue(f.choices(for: edited).isEmpty)
    XCTAssertTrue(f.choices(for: try f.exercise("Bench Press (Dumbbell)"), items: [edited]).isEmpty)
    edited = bench
    edited.id = UUID().uuidString
    XCTAssertTrue(f.choices(for: edited).isEmpty)
    edited = bench
    edited.restSeconds = 60
    XCTAssertEqual(f.choices(for: edited), f.choices(for: bench))
  }

  func testFamilyNamesMatchTheLibraryAndRankingsAreDistinct() throws {
    let f = try Fixture()
    let names = Set(f.collection.byID.values.map(\.name))
    var covered = Set<String>()
    for family in f.families {
      XCTAssertTrue(Set(family).isSubset(of: names), family.description)
      XCTAssertGreaterThanOrEqual(family.count, 2)
      XCTAssertEqual(Set(family).count, family.count)
      covered.formUnion(family)
    }
    for item in f.catalog {
      let ranked = f.choices(for: item)
      XCTAssertFalse(ranked.contains(item.id))
      XCTAssertEqual(ranked.count, Set(ranked).count)
      let title = try XCTUnwrap(f.collection.byID[item.id]?.name)
      XCTAssertEqual(!ranked.isEmpty, covered.contains(title), title)
    }
    XCTAssertGreaterThanOrEqual(covered.count, 380)
  }
}
