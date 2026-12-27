import XCTest

@testable import SetlineCore

final class RoutineFolderTests: XCTestCase {
  private let exercise = Exercise(
    id: "bench", name: "Bench", category: "Push", equipment: "Barbell",
    target: "Chest", metric: .weightReps, aliases: [])

  private var routines: [Routine] {
    ["Push", "Pull", "Legs"].map {
      Routine(name: $0, blocks: [Block(exercise: exercise, sets: [Entry(kg: 60, reps: 10)])])
    }
  }

  func testMoveRenameAndUngroupDoNotBreakRoutineIdentityOrHistory() throws {
    let plans = routines
    var log = Journal(savedRoutines: plans)
    XCTAssertTrue(log.start(plans[0]))
    let current = try XCTUnwrap(log.current)
    let history = [plans[1].session(at: .distantPast, overrides: [:])]
    log.history = history
    XCTAssertTrue(log.createFolder(" PPL ", moving: plans[0].id))
    XCTAssertTrue(log.createFolder("Home"))
    XCTAssertTrue(log.moveRoutine(plans[1].id, to: "ppl"))
    XCTAssertTrue(log.moveRoutine(plans[2].id, to: "Home"))
    XCTAssertEqual(log.routineGroups.map(\.name), ["PPL", "Home", nil])
    XCTAssertEqual(
      log.routineGroups.map { $0.routines.map(\.name) }, [["Push", "Pull"], ["Legs"], []])
    XCTAssertTrue(log.renameFolder("PPL", to: "Gym"))
    XCTAssertTrue(log.moveRoutine(plans[2].id, to: nil))
    XCTAssertEqual(log.routines.map(\.folder), ["Gym", "Gym", nil])
    XCTAssertTrue(log.renameFolder("Gym", to: nil))
    XCTAssertEqual(log.folderNames, ["Home"])
    XCTAssertTrue(log.renameFolder("Home", to: nil))
    XCTAssertNil(log.routineFolderNames)
    XCTAssertEqual(log.routines, plans)
    XCTAssertEqual(log.current, current)
    XCTAssertNil(log.pendingRoutineUpdate)
    XCTAssertEqual(log.history, history)
  }

  func testFolderValidationRejectsInvalidMovesAndRenameConflictsAtomically() throws {
    let plans = routines
    var log = Journal(savedRoutines: plans)
    XCTAssertTrue(log.createFolder("A", moving: plans[0].id))
    XCTAssertTrue(log.createFolder("B", moving: plans[1].id))
    let before = log
    XCTAssertFalse(log.createFolder("  a "))
    XCTAssertFalse(log.createFolder("", moving: plans[2].id))
    XCTAssertFalse(log.createFolder("Stale", moving: UUID()))
    XCTAssertFalse(log.createFolder("New\nline"))
    XCTAssertFalse(log.createFolder(String(repeating: "x", count: 81)))
    XCTAssertFalse(log.renameFolder("A", to: "b"))
    XCTAssertFalse(log.renameFolder("B", to: " "))
    XCTAssertFalse(log.moveRoutine(plans[2].id, to: "Missing"))
    XCTAssertFalse(log.moveRoutine(UUID(), to: nil))
    XCTAssertEqual(log, before)
    log.routineFolderNames = ["A", "a"]
    XCTAssertThrowsError(try JournalBackup.read(JournalBackup(log).encoded()))
  }

  func testFoldersRoundTripThroughBackupsAndSingleExportsKeepFolderNamesPrivate() throws {
    let plans = routines
    let legacy = Journal(savedRoutines: plans)
    let original = try JSONEncoder().encode(legacy)
    XCTAssertFalse(String(decoding: original, as: UTF8.self).contains("folder"))
    var log = try JSONDecoder().decode(Journal.self, from: original)
    XCTAssertEqual(log.routineGroups.count, 1)
    XCTAssertTrue(log.createFolder("Personal", moving: plans[0].id))
    XCTAssertTrue(log.createFolder("Empty"))
    let restored = try JournalBackup.read(JournalBackup(log).encoded()).restoring(over: legacy)
    XCTAssertEqual(restored.routines, log.routines)
    XCTAssertEqual(restored.folderNames, ["Personal", "Empty"])
    let single = SetlinePack.export(log, routines: [log.routines[0]])
    XCTAssertNil(single.routines.first?.folder)
    let exported = SetlinePack.export(log, routines: log.routines)
    let pack = try SetlinePack.read(exported.encoded(), library: [exercise])
    let shared = Journal(savedRoutines: pack.routines)
    XCTAssertEqual(shared.folderNames, ["Personal"])
    XCTAssertEqual(shared.routineGroups.first?.routines.map(\.name), ["Push"])
  }
}
