import XCTest

@testable import SetlineCore

final class ExerciseProgressTests: XCTestCase {
  let bench = Exercise(
    id: "press", name: "Flat Barbell Bench Press", category: "Push", equipment: "Barbell",
    target: "Chest", metric: .weightReps, aliases: [], secondary: ["Triceps"])
  let row = Exercise(
    id: "row", name: "Cable Row", category: "Pull", equipment: "Cable", target: "Back",
    metric: .weightReps, aliases: [], secondary: ["Biceps"])
  let a = Date(timeIntervalSince1970: 1_736_899_200)  // January 2025
  let b = Date(timeIntervalSince1970: 1_772_323_200)  // March 2026
  let set1 = Entry(kg: 50, reps: 12, done: true)
  let set2 = Entry(kg: 70, reps: 6, done: true)
  let warmup = Entry(kg: 100, reps: 20, done: true, warmup: true)

  func testCombinedFiltersAndClearingOneDimension() {
    var f = ExerciseFilters(equipment: ["Barbell", "Cable"], muscles: ["Triceps", "Back"])
    XCTAssertTrue(f.matches(bench))
    XCTAssertTrue(f.matches(row))
    f.equipment.remove("Barbell")
    XCTAssertFalse(f.matches(bench))
    f.equipment.removeAll()
    f.muscles.remove("Back")
    XCTAssertTrue(f.matches(bench))
    XCTAssertFalse(f.matches(row))
    f.muscles.removeAll()
    XCTAssertTrue(f.matches(row))
  }

  func testRecentChoicesRespectFiltersAndCompletedWorkoutsOnly() {
    let one = Block(exercise: row, sets: [set1])
    let two = Block(exercise: bench, sets: [set2])
    let early = Session(start: a, blocks: [one, two])
    let late = Session(start: b, blocks: [two, two])
    let search = ExerciseSearch(items: [row, bench], history: [early, late])
    XCTAssertEqual(search.recentIDs, [bench.id, row.id])
    let list = ExerciseFilters.sections([row, bench], recentIDs: search.recentIDs, limit: 1)
    XCTAssertEqual(list.recent, [bench])
    XCTAssertEqual(list.results, [row, bench])
    let filtered = ExerciseFilters.sections([row], recentIDs: search.recentIDs, limit: 1)
    XCTAssertEqual(filtered.recent, [row])
    XCTAssertEqual(filtered.results, [row])
    XCTAssertTrue(
      ExerciseSearch(items: [bench], history: [Session(blocks: [Block(exercise: bench)])]).recentIDs
        .isEmpty)
  }

  func testLibraryShowsFifteenRecentExercisesAboveTheFullNaturalOrder() {
    let rows = (1...16).map { number in
      var item = row
      item.id = "row-\(number)"
      item.name = "Cable Row \(number)"
      return item
    }
    let early = Session(start: a, blocks: rows.reversed().map { Block(exercise: $0, sets: [set1]) })
    let late = Session(start: b, blocks: [Block(exercise: bench, sets: [set2])])
    let journal = Journal(history: [early, late])
    let library = journal.library([bench] + rows.reversed())
    let search = ExerciseSearch(items: library, history: journal.history)
    let list = ExerciseFilters.sections(search.results(for: ""), recentIDs: search.recentIDs)
    XCTAssertEqual(list.recent, [bench] + rows.reversed().prefix(14))
    XCTAssertEqual(list.results, rows + [bench])

    let filters = ExerciseFilters(equipment: ["Cable"], muscles: ["Biceps"])
    let filtered = ExerciseFilters.sections(
      library.filter(filters.matches), recentIDs: search.recentIDs)
    XCTAssertEqual(filtered.recent, Array(rows.reversed().prefix(15)))
    XCTAssertEqual(filtered.results, rows)
  }

  func testLibraryWithoutHistoryUsesStableOrderForMatchingNames() {
    var duplicate = row
    duplicate.id = "custom-row"
    let library = Journal().library([bench, row, duplicate])
    let list = ExerciseFilters.sections(library, recentIDs: [])
    XCTAssertTrue(list.recent.isEmpty)
    XCTAssertEqual(list.results, [duplicate, row, bench])
  }

  func testRecentAndAllUseCurrentNameAndArtworkFromSavedExercise() {
    let logged = Session(start: a, blocks: [Block(exercise: row, sets: [set1])])
    var journal = Journal(history: [logged])
    var edited = row
    edited.name = "Seated Cable Row"
    edited.artwork = "seated-cable-row"
    journal.saveExercise(edited)
    let search = ExerciseSearch(items: journal.library([row, bench]), history: journal.history)
    let list = ExerciseFilters.sections(search.items, recentIDs: search.recentIDs)
    XCTAssertEqual(list.recent, [edited])
    XCTAssertEqual(list.results, [bench, edited])
  }

  func testPickerListsEachExerciseOnceAcrossSections() {
    let list = ExerciseFilters.sections(
      [row, bench], recentIDs: [bench.id, bench.id, "missing"], forPicker: true)
    XCTAssertEqual(list.recent, [bench])
    XCTAssertEqual(list.results, [row])
  }

  func testBySessionAndYearExcludesOtherExercisesIncompleteSetsAndWarmups() throws {
    let early = Session(start: a, blocks: [Block(exercise: bench, sets: [set1])])
    let late = Session(
      start: b,
      blocks: [
        Block(exercise: bench, sets: [warmup, set2, Entry(kg: 200, reps: 30)]),
        Block(exercise: row, sets: [set1]),
        Block(exercise: bench, sets: [Entry(kg: 45, reps: 10, done: true)]),
      ])
    let progress = ExerciseProgress(exercise: bench, history: [early, late])
    XCTAssertEqual(progress.sessions.map(\.id), [late.id, early.id])
    XCTAssertEqual(progress.series(for: .quarter, now: b).map(\.id), [late.id])
    XCTAssertEqual(progress.series(for: .year, now: b).count, 1)
    XCTAssertEqual(progress.series(for: .all, now: b).count, 2)
    let records = progress.records
    XCTAssertEqual(records.map(\.year), [nil, 2026, 2025])
    let all = try XCTUnwrap(records.first)
    XCTAssertEqual(all.values[.heaviest], 70)
    XCTAssertEqual(all.values[.setVolume], 600)
    XCTAssertEqual(all.bestVolumeSet, set1)
    XCTAssertEqual(all.values[.volume], 870)
    XCTAssertEqual(all.values[.totalReps], 16)
    XCTAssertEqual(all.values[.max], 84)
    XCTAssertEqual(all.bestByReps, [6: 70, 12: 50, 10: 45])
    XCTAssertEqual(records.last?.values[.heaviest], 50)
    XCTAssertEqual(records[1].values[.volume], 870)
  }

  func testTimeDistanceAndTrackingChanges() {
    var run = row
    run.metric = .distanceTime
    let race = Entry(seconds: 300, meters: 1000, done: true)
    let late = Session(start: b, blocks: [Block(exercise: run, sets: [race, race])])
    let early = Session(start: a, blocks: [Block(exercise: row, sets: [set1])])
    let progress = ExerciseProgress(exercise: run, history: [late, early])
    XCTAssertEqual(progress.sessions.count, 2)
    XCTAssertEqual(progress.results.count, 1)
    XCTAssertEqual(progress.records.first?.values[.distance], 1000)
    XCTAssertEqual(progress.records.first?.values[.totalTime], 600)
    XCTAssertNil(progress.records.first?.values[.max])
    XCTAssertEqual(ExerciseMeasure.choices(for: .reps), [.reps, .totalReps])
    XCTAssertEqual(ExerciseMeasure.heaviest.displayValue(10, unit: .lb), 22.046, accuracy: 0.001)
    XCTAssertTrue(ExerciseProgress(exercise: bench, history: []).records.isEmpty)
  }
}
