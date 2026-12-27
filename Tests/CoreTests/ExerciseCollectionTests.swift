import XCTest

@testable import SetlineCore

final class ExerciseCollectionTests: XCTestCase {
  private typealias Row = ExerciseCollection.Row
  private let base = Exercise(
    id: "row", name: "Cable Row", category: "Pull", equipment: "Cable", target: "Back",
    metric: .weightReps, aliases: ["Low Row"])
  private let extraID = "local-DFCE0CF1-5980-48DC-A501-13F8549D9BC3"

  private func row(
    _ id: String, _ name: String, metric: Metric = .weightReps,
    picture: Data? = nil, steps: [String]? = nil
  ) -> Row {
    Row(
      id: id, name: name, category: "Pull", target: "Back", equipment: "Cable",
      metric: metric, picture: picture, steps: steps)
  }

  private func encoded(_ rows: [Row], version: Int = 1) throws -> Data {
    try JSONEncoder().encode(ExerciseCollection.Document(version: version, exercises: rows))
  }

  func testBundledLibrarySuppliesOrderedNamesAndMatchingInstructionsOnFirstLaunch() throws {
    let steps = ["Set the handle.", "Pull the handle toward you."]
    let data = try encoded([
      row(extraID, "Wide Row", steps: steps), row(base.id, "Seated Cable Row"),
    ])
    let library = try ExerciseCollection(data: data, base: [base])
    let catalog = Journal().library([base] + library.additions)
    let names = library.byID.mapValues(\.name)
    let ordered = library.filterLibrary(catalog, onlyCollection: true)
    let search = ExerciseSearch(items: ordered, displayNames: names)
    XCTAssertEqual(search.items.map(\.id), [extraID, base.id])
    XCTAssertEqual(search.results(for: "Seated Cable Row").first?.id, base.id)
    XCTAssertEqual(search.results(for: "Wide Row").first?.id, extraID)
    var custom = try XCTUnwrap(ordered.first)
    XCTAssertEqual(FormGuide.instructions(for: custom, base: [base], library: library), steps)
    custom.name = "Another movement"
    XCTAssertTrue(FormGuide.instructions(for: custom, base: [base], library: library).isEmpty)
  }

  func testRoundTripKeepsDisplayOrderPicturesAndInstructionsSeparateFromJournal() throws {
    let photo = Data([1, 2, 3, 4])
    let steps = ["Sit down.", "Reach for the handle."]
    let data = try encoded([
      row(extraID, "Wide Row", picture: photo, steps: steps), row(base.id, "Pulley Row"),
    ])
    let collection = try ExerciseCollection(data: data, base: [base])
    let saved = try encoded(collection.orderedIDs.map { try XCTUnwrap(collection.byID[$0]) })
    let restored = try ExerciseCollection(data: saved, base: [base])
    XCTAssertEqual(restored.orderedIDs, [extraID, base.id])
    XCTAssertEqual(restored.byID[extraID]?.picture, photo)
    XCTAssertEqual(restored.byID[extraID]?.steps, steps)
    XCTAssertNil(restored.byID[base.id]?.picture)
    XCTAssertEqual(restored.additions.map(\.id), [extraID])

    var unrelated = base
    unrelated.id = "unlisted"
    unrelated.name = "Other Row"
    let library = Journal().library([base, unrelated] + restored.additions)
    let all = restored.filterLibrary(library, onlyCollection: false)
    XCTAssertEqual(all.map(\.id), library.map(\.id))
    let imported = restored.filterLibrary(library, onlyCollection: true)
    XCTAssertEqual(imported.map(\.id), restored.orderedIDs)
    XCTAssertEqual(imported.last?.aliases, ["Low Row", "Pulley Row"])
    XCTAssertEqual(ExerciseSearch(items: all).results(for: "pulley").map(\.id), [base.id])
    XCTAssertEqual(restored.filterLibrary(imported, onlyCollection: true), imported)
    XCTAssertEqual(library.first, base)
  }

  func testExistingEditsAndHistoryFollowLinkedAndPersonalIDs() throws {
    var edited = base
    edited.name = "My Row"
    edited.restSeconds = 75
    var personal = base
    personal.id = "personal"
    personal.name = "Wide Row"
    let session = Session(blocks: [
      Block(exercise: base, sets: [Entry(kg: 10, reps: 8, done: true)])
    ])
    let journal = Journal(
      history: [session], overrides: [edited.id: edited, personal.id: personal])
    let data = try encoded([row(base.id, "Pulley Row"), row(extraID, "Wide Row")])
    let collection = try ExerciseCollection(data: data, base: [base], local: journal.overrides)
    XCTAssertEqual(collection.orderedIDs, [edited.id, personal.id])
    let results = collection.filterLibrary(
      journal.library([base] + collection.additions), onlyCollection: true)
    XCTAssertEqual(results.map(\.name), [edited.name, personal.name])
    XCTAssertEqual(results.first?.restSeconds, 75)
    XCTAssertEqual(ExerciseSearch(items: results, history: journal.history).recentIDs, [base.id])
    XCTAssertEqual(journal.history, [session])
    XCTAssertEqual(journal.library([base]).count, 2)
  }

  func testAmbiguousOrIncompatibleLocalNamesNeverTakeOverHistory() throws {
    let data = try encoded([row(extraID, "Cable Row")])
    var custom = base
    custom.id = "first"
    var second = custom
    second.id = "second"
    var timed = custom
    timed.metric = .time
    for local in [[custom, second], [timed], [base]] {
      let collection = try ExerciseCollection(
        data: data, base: [base],
        local: Dictionary(uniqueKeysWithValues: local.map { ($0.id, $0) }))
      XCTAssertEqual(collection.orderedIDs, [extraID])
    }
  }

  func testSavedEditCannotTakeOverAnotherBundledAnimation() throws {
    let secondID = "local-1F41E154-ABCA-4F91-87C3-7E878A573B6A"
    let data = try encoded([row(extraID, "First Row"), row(secondID, "Second Row")])
    var edit = base
    edit.id = secondID
    edit.name = "First Row"
    let collection = try ExerciseCollection(data: data, base: [base], local: [edit.id: edit])
    XCTAssertEqual(collection.orderedIDs, [extraID, secondID])
  }

  func testInvalidCollectionsFailBeforeAnyRowsAreApplied() throws {
    let first = row(base.id, "Cable Row")
    for rows: [Row] in [
      [], [first, row(extraID, "CABLE-ROW")], [first, row(base.id, "Another")],
      [row("local-../file", "Another")], [row("unknown", "Another")],
      [row(base.id, "Cable Row", metric: .time)], [row(extraID, "  ")],
      [row(extraID, "New Row", picture: Data(repeating: 0, count: 256 * 1024 + 1))],
      [row(extraID, "New Row", steps: ["  "])],
      [row(extraID, "New Row", steps: Array(repeating: "Step", count: 31))],
    ] {
      let data = try encoded(rows)
      XCTAssertThrowsError(try ExerciseCollection(data: data, base: [base]))
    }
    let newer = try encoded([first], version: 2)
    XCTAssertThrowsError(try ExerciseCollection(data: newer, base: [base]))
    XCTAssertThrowsError(try ExerciseCollection(data: Data("{}".utf8), base: [base]))
  }
}
