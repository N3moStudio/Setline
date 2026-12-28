import XCTest

@testable import SetlineCore

final class RoutineListTests: XCTestCase {
  private let exercise = Exercise(
    id: "bench", name: "Bench", category: "Push", equipment: "Barbell",
    target: "Chest", metric: .weightReps, aliases: [])

  private var routines: [Routine] {
    ["Push", "Pull", "Legs"].map {
      Routine(name: $0, blocks: [Block(exercise: exercise, sets: [Entry(kg: 60, reps: 10)])])
    }
  }

  // Recreate the extra keys saved by builds 21 and 22 without keeping folder logic in the app.
  private func legacy(_ data: Data) throws -> Data {
    var root = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    var body = root["journal"] as? [String: Any] ?? root
    let key = body["routines"] == nil ? "savedRoutines" : "routines"
    var rows = try XCTUnwrap(body[key] as? [[String: Any]])
    if key == "savedRoutines" { body["routineFolderNames"] = ["Gym", "Empty"] }
    if rows.count == 3 {
      rows[0]["folder"] = "Gym"
      rows[2]["folder"] = "Gym"
    }
    body[key] = rows
    if root["journal"] != nil {
      root["journal"] = body
    } else {
      root = body
    }
    return try JSONSerialization.data(withJSONObject: root)
  }

  func testExistingRoutinesKeepTheirOrderAndWorkoutLinks() throws {
    let plans = routines
    var journal = Journal(savedRoutines: plans)
    XCTAssertTrue(journal.start(plans[1]))
    journal.history = [plans[0].session(at: .distantPast, overrides: [:])]
    journal.settings.options.showPlates = true
    let data = try legacy(JSONEncoder().encode(journal))
    let loaded = try JSONDecoder().decode(Journal.self, from: data)
    XCTAssertEqual(loaded.routines, plans)
    XCTAssertEqual(loaded.current, journal.current)
    XCTAssertEqual(loaded.history, journal.history)
    XCTAssertNil(loaded.pendingRoutineUpdate)
    XCTAssertEqual(loaded, journal)
  }

  func testGroupedBackupRestoresAllRoutinesAndKeepsAnEmptyListEmpty() throws {
    for plans in [routines, []] {
      let journal = Journal(savedRoutines: plans)
      let data = try legacy(JournalBackup(journal).encoded())
      let restored = try JournalBackup.read(data).restoring(over: Journal())
      XCTAssertEqual(restored.savedRoutines, plans)
      let saved = try JournalBackup(restored).encoded()
      XCTAssertFalse(String(decoding: saved, as: UTF8.self).contains("routineFolderNames"))
      XCTAssertEqual(try JournalBackup.read(saved).journal, JournalBackup(journal).journal)
    }
  }

  func testOlderRoutinePackImportsWithoutSharingOldFolderNames() throws {
    let plans = routines
    let data = try legacy(SetlinePack.export(Journal(), routines: plans).encoded())
    let pack = try SetlinePack.read(data, library: [exercise])
    XCTAssertEqual(pack.routines, plans)
    for selection in [plans, [plans[0]]] {
      let shared = try SetlinePack.export(Journal(), routines: selection).encoded()
      XCTAssertFalse(String(decoding: shared, as: UTF8.self).contains("folder"))
      XCTAssertEqual(try SetlinePack.read(shared, library: [exercise]).routines, selection)
    }
  }
}
