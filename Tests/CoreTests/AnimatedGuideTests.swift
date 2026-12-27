import XCTest

@testable import SetlineCore

final class AnimatedGuideTests: XCTestCase {
  private func resources() throws -> ([Exercise], Data) {
    let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources")
    let base = try JSONDecoder().decode(
      [Exercise].self, from: Data(contentsOf: directory.appendingPathComponent("catalog.json")))
    return (base, try Data(contentsOf: directory.appendingPathComponent("Art/Exercises.json")))
  }

  func testEveryListedMovementHasItsOwnGuideAndSearchResult() throws {
    let (base, manifest) = try resources()
    let library = try ExerciseCollection(data: manifest, base: base)
    let visible = library.visibleLibrary(Journal().library(library.catalog(from: base)))
    XCTAssertEqual(visible.count, 451)
    XCTAssertEqual(visible.map(\.id), library.orderedIDs)
    let search = ExerciseSearch(items: visible, displayNames: library.byID.mapValues(\.name))
    var guides = Set<[String]>()
    for item in visible {
      let row = try XCTUnwrap(library.byID[item.id])
      XCTAssertEqual(item.target, row.target, row.name)
      XCTAssertEqual(item.equipment, row.equipment, row.name)
      XCTAssertEqual(search.results(for: row.name).first?.id, item.id, row.name)
      let instructions = FormGuide.instructions(for: item, base: base, library: library)
      XCTAssertEqual(instructions, row.steps, row.name)
      XCTAssertGreaterThanOrEqual(instructions.count, 3, row.name)
      XCTAssertTrue(guides.insert(instructions).inserted, row.name)
      let tips = try XCTUnwrap(row.mistakes, row.name)
      XCTAssertEqual(tips.count, 2, row.name)
      XCTAssertEqual(Set(tips).count, 2, row.name)
      XCTAssertTrue(Set(tips).isDisjoint(with: instructions), row.name)
    }
    for query in ["Flat Barbell Bench Press", "Bench Press", "Bench Press (Barbell)"] {
      XCTAssertEqual(search.results(for: query).first?.id, "flat-barbell-bench-press", query)
    }
  }

  func testRetiredOverridesStayInHistoryWithoutReturningToThePicker() throws {
    let (base, manifest) = try resources()
    let index = try ExerciseCollection(data: manifest, base: base)
    let retired = base.filter { index.byID[$0.id] == nil }
    XCTAssertEqual(retired.count, 206)
    let old = try XCTUnwrap(retired.first { $0.metric == .weightReps })
    let personal = Exercise(
      id: "personal", name: "My Custom Lift", category: "Legs", equipment: "Barbell",
      target: "Quads", metric: .weightReps, aliases: [])
    let workout = Session(
      blocks: [old, personal].map {
        Block(exercise: $0, sets: [Entry(kg: 40, reps: 6, done: true)])
      })
    var log = Journal(history: [workout])
    for var item in retired {
      item.restSeconds = 75
      log.saveExercise(item)
    }
    log.saveExercise(personal)
    let library = try ExerciseCollection(data: manifest, base: base, local: log.overrides)
    let visible = library.visibleLibrary(log.library(library.catalog(from: base)))
    let search = ExerciseSearch(items: visible, history: log.history)
    XCTAssertEqual(search.results(for: "").map(\.id), index.orderedIDs + [personal.id])
    XCTAssertEqual(search.results(for: personal.name).first, personal)
    let picker = ExerciseFilters.sections(visible, recentIDs: search.recentIDs, forPicker: true)
    XCTAssertEqual(picker.recent, [personal])
    XCTAssertEqual(picker.results.map(\.id), index.orderedIDs)
    XCTAssertEqual(log.history, [workout])
    XCTAssertEqual(log.previous(for: old)?.sets.first?.reps, 6)
    XCTAssertEqual(log.overrides[old.id]?.restSeconds, 75)
  }
}
