import XCTest

@testable import SetlineCore

final class ImportExamplesTests: XCTestCase {
  private static let catalog: [Exercise] = {
    let resources = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources")
    do {
      let base = try JSONDecoder().decode(
        [Exercise].self, from: Data(contentsOf: resources.appendingPathComponent("catalog.json")))
      return try ExerciseCollection(
        data: Data(contentsOf: resources.appendingPathComponent("Art/Exercises.json")), base: base
      ).catalog(from: base)
    } catch {
      XCTFail(error.localizedDescription)
      return []
    }
  }()

  private func read(_ example: ImportExample, into journal: Journal = Journal()) throws
    -> SetlinePack
  {
    try SetlinePack.read(example.data, library: journal.library(Self.catalog))
  }

  func testEveryDownloadImportsOnceAndRoundTrips() throws {
    XCTAssertEqual(Self.catalog.count, 451)
    XCTAssertEqual(Set(ImportExample.allCases.map(\.filename)).count, 5)
    var log = Journal()
    for file in [ImportExample.exercises, .routines, .history] {
      let pack = try read(file, into: log)
      let reencoded = try SetlinePack.read(pack.encoded(), library: log.library(Self.catalog))
      XCTAssertEqual(reencoded, pack)
      let plan = try ImportPlan(pack, into: log, catalog: Self.catalog)
      XCTAssertGreaterThan(plan.changes, 0)
      log = plan.applying(to: log)
      XCTAssertTrue(log.validForRestore)
      let again = try ImportPlan(read(file, into: log), into: log, catalog: Self.catalog)
      XCTAssertEqual(again.changes, 0, file.filename)
      XCTAssertEqual(again.applying(to: log), log)
    }
    XCTAssertEqual(log.history.count, 1)
    XCTAssertEqual(log.routines.count, 1)
    XCTAssertEqual(log.library(Self.catalog).count, 453)
    let backup = JournalBackup(log)
    XCTAssertEqual(try JournalBackup.read(backup.encoded()).journal, backup.journal)
  }

  func testPlansHaveWorkingTargetsAndDoNotCreateHistory() throws {
    let pack = try read(.routines)
    let plan = try ImportPlan(pack, into: Journal(), catalog: Self.catalog)
    var log = plan.applying(to: Journal())
    let routine = try XCTUnwrap(log.routines.first)
    XCTAssertEqual(routine.instructions, "Start with a warm-up set.")
    XCTAssertEqual(routine.setCount, 5)
    XCTAssertTrue(log.history.isEmpty)
    XCTAssertTrue(log.start(routine))
    let workout = try XCTUnwrap(log.current)
    XCTAssertEqual(workout.completed, 0)
    let press = try XCTUnwrap(workout.blocks.first)
    XCTAssertEqual(press.sets.first?.type, .warmup)
    XCTAssertEqual(press.commonRepRange, RepRange(low: 8, high: 12))
    XCTAssertEqual(press.sets[1].reps, 8)
    XCTAssertEqual(press.sets[1].kg, 95 * 0.45359237, accuracy: 0.000001)
    XCTAssertEqual(log.rest(for: press.exercise), 120)
    XCTAssertEqual(log.notes[press.exercise.id]?.texts, ["Use rack 2."])
    let row = try XCTUnwrap(workout.blocks.last)
    XCTAssertEqual(log.rest(for: row.exercise), 0)
    XCTAssertEqual(row.sets.first?.totalReps, 20)
  }

  func testRoutineKeepsExistingPinsAndManualTimer() throws {
    let press = try XCTUnwrap(Self.catalog.first { $0.id == "flat-barbell-bench-press" })
    var log = Journal()
    log.setRest(65, for: press)
    log.notes[press.id] = "Existing reminder"
    let plan = try ImportPlan(read(.routines, into: log), into: log, catalog: Self.catalog)
    let result = plan.applying(to: log)
    XCTAssertEqual(result.rest(for: press), 65)
    XCTAssertEqual(result.notes, log.notes)
    XCTAssertEqual(result.routines.first?.blocks.first?.exercise.restSeconds, 65)
  }

  func testHistoryPreservesAllNoteTypesDateAndSetValues() throws {
    let plan = try ImportPlan(read(.history), into: Journal(), catalog: Self.catalog)
    let log = plan.applying(to: Journal())
    XCTAssertTrue(log.routines.isEmpty)
    let session = try XCTUnwrap(log.history.first)
    XCTAssertEqual(session.start, try HistoryDate.local("2026-03-14", time: "18:30"))
    XCTAssertEqual(session.end, session.start.addingTimeInterval(42 * 60))
    XCTAssertEqual(session.completed, 5)
    XCTAssertEqual(session.note, "Evening session.")
    let press = try XCTUnwrap(session.blocks.first)
    XCTAssertEqual(
      press.note?.texts, ["Used the second bench today.", "Set 3 · Paused the final rep."])
    XCTAssertEqual(press.pinnedAtFinish?.texts, ["Use rack 2."])
    XCTAssertEqual(press.sets.last?.rpe, 8.5)
    XCTAssertEqual(press.sets.last?.kg, Unit.lb.kilos(100))
    XCTAssertEqual(session.blocks[1].sets.first?.totalReps, 20)
    XCTAssertEqual(session.blocks[2].sets.first?.seconds, 45)
  }

  func testCustomExerciseCanBeReferencedByAPlan() throws {
    let pack = try read(.exercises)
    let item = try XCTUnwrap(pack.exercises.first)
    XCTAssertEqual(item.restSeconds, 75)
    XCTAssertTrue(item.usesPerSideReps)
    XCTAssertEqual(pack.cues[item.id]?.texts, ["Blue band, low anchor"])
    XCTAssertEqual(item.secondary, ["Lats", "Biceps"])
    let updated = try ImportPlan(pack, into: Journal(), catalog: Self.catalog).applying(
      to: Journal())
    let source = """
      {"routines":[{"name":"Home","unit":"kg","exercises":[
        {"name":"Paused Band Row","sets":[{"weight":2.5,"reps":10,"repsPerSide":true}]},
        {"name":"Wall Plank Hold","sets":[{"seconds":30}]}
      ]}]}
      """
    XCTAssertThrowsError(try SetlinePack.read(Data(source.utf8), library: Self.catalog))
    let imported = try SetlinePack.read(Data(source.utf8), library: updated.library(Self.catalog))
    XCTAssertEqual(imported.routines.first?.blocks.first?.exercise.id, item.id)
    XCTAssertEqual(imported.routines.first?.blocks.first?.sets.first?.kg, 2.5)
    XCTAssertEqual(imported.routines.first?.blocks.last?.sets.first?.seconds, 30)
  }

  func testRejectsInvalidOrMixedAIPlansInsteadOfDroppingData() throws {
    let example = ImportExample.routines.text
    for (from, to) in [
      (#""unit": "lb","#, ""), ("120", "3601"),
      (#""low": 8"#, #""low": 14"#),
      (#""reps": 10"#, #""reps": -10"#),
      (#""type": "warmup""#, #""type": "other""#),
      (#""routines": ["#, #""workouts": [], "routines": ["#),
      ("Flat Barbell Bench Press", "Forearm Front Plank"),
      ("Flat Barbell Bench Press", "unlisted movement"),
    ] {
      let source = example.replacingOccurrences(of: from, with: to)
      XCTAssertNotEqual(source, example)
      XCTAssertThrowsError(try SetlinePack.read(Data(source.utf8), library: Self.catalog), to)
    }
  }
}

extension ImportExamplesTests {
  func testMultiSessionExampleFeedsCalendarChartsPreviousAndAutoFillAfterRestore() throws {
    let plans = try ImportPlan(read(.routines), into: Journal(), catalog: Self.catalog)
    let before = plans.applying(to: Journal())
    XCTAssertTrue(before.history.isEmpty)
    let data = try read(.progress, into: before)
    let plan = try ImportPlan(data, into: before, catalog: Self.catalog)
    let saved = plan.applying(to: before)
    var log = try JournalBackup.read(JournalBackup(saved).encoded()).journal
    let cal = Calendar(identifier: .gregorian)
    let now = try HistoryDate.local("2026-03-11")
    let press = try XCTUnwrap(Self.catalog.first { $0.id == "flat-barbell-bench-press" })
    XCTAssertEqual(log.history.count, 2)
    XCTAssertEqual(log.monthStats(now, calendar: cal, now: now).workouts, 2)
    XCTAssertEqual(
      log.completedSessions(in: .month, containing: now, calendar: cal, now: now).count, 2)
    XCTAssertEqual(log.weekStats(now: now, calendar: cal).streak, 2)
    XCTAssertEqual(
      log.graph(.sets, range: .all, calendar: cal, now: now).map(\.value).reduce(0, +), 8)
    XCTAssertEqual(
      log.graph(.duration, range: .all, calendar: cal, now: now).map(\.value).reduce(0, +), 1.25,
      accuracy: 0.001)
    XCTAssertEqual(
      log.graph(.reps, range: .all, calendar: cal, now: now).map(\.value).reduce(0, +), 38)
    XCTAssertEqual(log.exerciseRanks.first(where: { $0.id == press.id })?.count, 2)
    XCTAssertEqual(
      log.muscleSets(since: .distantPast).first(where: { $0.key == press.target })?.value, 4)
    let progress = ExerciseProgress(exercise: press, history: log.history)
    XCTAssertEqual(progress.series(for: .all, now: now).map { $0.value(.heaviest) }, [42.5, 45])
    XCTAssertEqual(progress.results.map { $0.value(.volume) }, [575, 610])
    XCTAssertTrue(
      ExerciseSearch(items: Self.catalog, history: log.history).recentIDs.contains(press.id))
    XCTAssertEqual(log.notes[press.id]?.texts, ["Use rack 2.", "Pause briefly."])
    log.current = Session(start: now)
    let previous = try XCTUnwrap(log.previousColumn(for: press, in: try XCTUnwrap(log.current)))
    XCTAssertEqual(previous.sets.map(\.reps), [8, 6])
    let prefill = log.newBlock(press).sets
    XCTAssertEqual(prefill.map(\.kg), [42.5, 45])
    XCTAssertEqual(prefill.map(\.rpe), [7.5, 8])
    XCTAssertFalse(prefill.contains(where: \.done))
    let again = try ImportPlan(read(.progress, into: log), into: log, catalog: Self.catalog)
    XCTAssertEqual(again.workouts.count, 0)
    XCTAssertEqual(again.applying(to: log).history.count, 2)
  }
}

extension ImportExamplesTests {
  private func stage(_ contents: [(String, Data)], limit: Int = ImportFiles.byteLimit) throws
    -> ImportFiles
  {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let urls = try contents.map { name, bytes in
      let url = dir.appendingPathComponent(name)
      try bytes.write(to: url)
      return url
    }
    return try ImportFiles(urls: urls, limit: limit)
  }

  func testSingleLocalCopyUsesContentsNotExtension() throws {
    let source = ImportExample.history
    let batch = try stage([("provider.download", source.data)])
    let result = try batch.combined(library: Self.catalog)
    XCTAssertEqual(result.workouts.first?.name, "Upper A")
    XCTAssertEqual(result.workouts.first?.completed, 5)
    XCTAssertThrowsError(try ImportFiles(urls: []))
  }

  func testMixedFilesAndReimportPreserveStatsAndManualTimers() throws {
    let files = try stage(
      [ImportExample.progress, .routines, .history, .exercises].map { ($0.filename, $0.data) })
    let pack = try files.combined(library: Self.catalog)
    var log = Journal()
    let press = try XCTUnwrap(Self.catalog.first { $0.id == "flat-barbell-bench-press" })
    log.setRest(65, for: press)
    let plan = try ImportPlan(pack, into: log, catalog: Self.catalog)
    XCTAssertEqual(plan.workouts.count, 3)
    XCTAssertEqual(plan.routines.count, 1)
    XCTAssertEqual(plan.exercises.count, 2)
    XCTAssertTrue(log.history.isEmpty)
    let saved = plan.applying(to: log)
    XCTAssertTrue(saved.validForRestore)
    XCTAssertEqual(saved.rest(for: press), 65)
    XCTAssertEqual(saved.previous(for: press)?.sets.last?.rpe, 8.5)
    XCTAssertEqual(
      saved.monthStats(
        try HistoryDate.local("2026-03-15"), calendar: .current,
        now: try HistoryDate.local("2026-03-16")
      ).workouts, 3)
    let again = try ImportPlan(
      files.combined(library: saved.library(Self.catalog)), into: saved, catalog: Self.catalog)
    XCTAssertEqual(again.changes, 0)
  }

  func testLibraryResolvesCustomAliasesInEitherFileOrder() throws {
    let routine = (
      "plan.json",
      Data(
        #"{"routines":[{"name":"Pull","unit":"kg","exercises":[{"name":"Paused Band Row","sets":[{"reps":10,"weight":5}]}]}]}"#
          .utf8)
    )
    let library = ("library.csv", ImportExample.exercises.data)
    for order in [[routine, library], [library, routine]] {
      let pack = try stage(order).combined(library: Self.catalog)
      XCTAssertEqual(pack.exercises.count, 2)
      XCTAssertEqual(
        pack.routines.first?.blocks.first?.exercise.name, "Single-Arm Band Row With Pause")
    }
  }

  func testOneBadFileRejectsBatchAndNamesOffender() throws {
    let good = ("workouts.json", ImportExample.history.data)
    for data in [Data(), Data("bad".utf8), Data([0xff, 0xfe])] {
      XCTAssertThrowsError(try stage([good, ("broken.csv", data)]).combined(library: Self.catalog))
      {
        XCTAssertTrue($0.localizedDescription.contains("broken.csv"))
      }
    }
    XCTAssertThrowsError(try stage([good, ("extra.csv", Data("x".utf8))], limit: good.1.count))
    XCTAssertThrowsError(
      try ImportFiles(urls: [
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
      ]))
  }

  func testOverlappingExportsAndConflictingVersions() throws {
    let pack = try read(.history)
    let file = try pack.encoded()
    let twice = try stage([("one.json", file), ("copy.json", file)]).combined(library: Self.catalog)
    XCTAssertEqual(twice.workouts.count, 1)
    var other = pack
    other.workouts[0].name = "Different"
    XCTAssertThrowsError(
      try stage([("one.json", file), ("edit.json", try other.encoded())]).combined(
        library: Self.catalog))
  }

  func testSeparateStrongUnits() throws {
    func csv(_ day: String) -> Data {
      Data(
        "Date,Workout Name,Exercise Name,Set Order,Weight,Reps,Distance,Seconds\n2025-01-\(day) 10:00:00,Push,Bench Press,1,100,8,0,0"
          .utf8)
    }
    let batch = try stage([("kg.csv", csv("11")), ("lb.csv", csv("12"))])
    XCTAssertEqual(batch.strongIndices, [0, 1])
    XCTAssertThrowsError(try batch.combined(library: Self.catalog, units: [0: .kg]))
    let result = try batch.combined(library: Self.catalog, units: [0: .kg, 1: .lb])
    XCTAssertEqual(result.workouts.map { $0.blocks[0].sets[0].kg }, [100, Unit.lb.kilos(100)])
  }
}
