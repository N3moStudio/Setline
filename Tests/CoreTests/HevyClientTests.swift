import Foundation
import XCTest

@testable import SetlineCore

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

final class HevyClientTests: XCTestCase {
  private let testKey = "synthetic-test-only"
  private let row = Exercise(
    id: "row", name: "Dumbbell Row", category: "Pull", equipment: "Dumbbells", target: "Lats",
    metric: .weightReps, aliases: [])
  private let templates =
    #"{"page":1,"page_count":1,"exercise_templates":[{"id":"TEST-ROW","title":"Dumbbell Row","type":"weight_reps"}]}"#
  private let emptyHistory = #"{"page":1,"page_count":0,"workouts":[]}"#
  private let confirmation = #"{"workout":[{"id":"sample-confirmation"}]}"#

  private func workout(_ name: String) -> Session {
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    let set = Entry(kg: 18.5, reps: 10, done: true, rpe: 9.5, repsPerSide: true)
    let block = Block(
      exercise: row, sets: [set], note: NoteList(["First", "Second"]), pinnedAtFinish: "Private pin"
    )
    return Session(
      start: start, end: start.addingTimeInterval(600), name: name, blocks: [block],
      note: "Workout note")
  }

  private func reply(_ text: String, _ status: Int = 200) -> (Data, Int) {
    (Data(text.utf8), status)
  }

  func testPrivateWorkoutUploadUsesExactIDsAndOnlyConfirmedNewSessions() async throws {
    let prior = workout("Prior")
    let next = workout("Next")
    let pack = SetlinePack.export(Journal(), workouts: [prior, next], includeNotes: true)
    var paths: [String] = []
    let client = try HevyClient(apiKey: testKey) { [self] request in
      let url = try XCTUnwrap(request.url)
      XCTAssertEqual(url.host, "api.hevyapp.com")
      XCTAssertEqual(url.scheme, "https")
      XCTAssertEqual(request.value(forHTTPHeaderField: "api-key"), testKey)
      XCTAssertFalse(url.absoluteString.contains(testKey))
      paths.append(url.path)
      if request.httpMethod == "POST" {
        XCTAssertEqual(url.path, "/v1/workouts")
        let payload = try XCTUnwrap(request.httpBody)
        XCTAssertFalse(String(decoding: payload, as: UTF8.self).contains("Private pin"))
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: payload) as? [String: Any])
        let body = try XCTUnwrap(root["workout"] as? [String: Any])
        XCTAssertEqual(body["title"] as? String, "Next")
        XCTAssertEqual(body["description"] as? String, "Workout note")
        XCTAssertEqual(body["is_private"] as? Bool, true)
        XCTAssertEqual(body["start_time"] as? String, next.start.ISO8601Format())
        let ex = try XCTUnwrap((body["exercises"] as? [[String: Any]])?.first)
        XCTAssertEqual(ex["exercise_template_id"] as? String, "TEST-ROW")
        XCTAssertEqual(
          (ex["pinned_notes"] as? [[String: String]])?.map { $0["content"] }, ["First", "Second"])
        let set = try XCTUnwrap((ex["sets"] as? [[String: Any]])?.first)
        XCTAssertEqual(set["reps"] as? Int, 20)
        XCTAssertEqual(set["weight_kg"] as? Double, 18.5)
        XCTAssertEqual(set["rpe"] as? Double, 9.5)
        XCTAssertNil(set["rep_range"])
        return reply(confirmation, 201)
      }
      if url.path.hasSuffix("exercise_templates") { return reply(templates) }
      return reply(
        """
        {"page":1,"page_count":1,"workouts":[{"id":"prior","title":"Prior","start_time":"\(prior.start.ISO8601Format())","exercises":[]}]}
        """)
    }
    let result = try await client.upload(pack, library: [row])
    XCTAssertEqual(result.created, 1)
    XCTAssertEqual(result.skipped, 1)
    XCTAssertEqual(result.createdWorkoutIDs, [next.id])
    XCTAssertEqual(paths, ["/v1/workouts", "/v1/exercise_templates", "/v1/workouts"])
  }

  func testPaginatedHistoryPreservesNotesTimesSetsAndRepTotals() async throws {
    var pages = 0
    let client = try HevyClient(apiKey: testKey) { [self] request in
      XCTAssertEqual(request.httpMethod, "GET")
      let url = try XCTUnwrap(request.url)
      if url.path.hasSuffix("exercise_templates") {
        XCTAssertEqual(url.query, "page=1&pageSize=100")
        return reply(templates)
      }
      pages += 1
      XCTAssertEqual(url.query, "page=\(pages)&pageSize=10")
      return reply(
        """
        {"page":\(pages),"page_count":2,"workouts":[{
        "id":"\(UUID().uuidString)","title":"Pull \(pages)","description":"Test",
        "start_time":"2026-01-01T18:00:00.000Z","end_time":"2026-01-01T18:40:00Z",
        "exercises":[{"exercise_template_id":"TEST-ROW","notes":"joined text",
        "pinned_notes":[{"content":"Separate"},{"content":"Another"}],
        "sets":[{"type":"dropset","weight_kg":15.5,"reps":19,"rpe":8.5}]}]}]}
        """)
    }
    var unilateral = row
    unilateral.perSideOverride = true
    let pack = try await client.download(.workouts, library: [unilateral])
    XCTAssertEqual(pages, 2)
    XCTAssertTrue(pack.routines.isEmpty)
    XCTAssertEqual(pack.workouts.map(\.duration), [2400, 2400])
    let block = try XCTUnwrap(pack.workouts.first?.blocks.first)
    XCTAssertEqual(block.note?.texts, ["Separate", "Another"])
    XCTAssertEqual(block.sets.first?.totalReps, 19)
    XCTAssertEqual(block.sets.first?.type, .dropset)
    XCTAssertEqual(block.sets.first?.rpe, 8.5)
    let journal = try ImportPlan(pack, into: Journal(), catalog: [unilateral]).applying(
      to: Journal())
    XCTAssertEqual(try ImportPlan(pack, into: journal, catalog: [unilateral]).skipped, 2)
  }

  func testRoutineImportAndExportPreserveSupersetRangeAndManualRest() async throws {
    let plan =
      #"{"page":1,"page_count":1,"routines":[{"id":"a","title":"Strength","notes":"Easy","exercises":[{"exercise_template_id":"TEST-ROW","rest_seconds":90,"superset_id":0,"pinned_notes":[{"content":"Control"}],"sets":[{"type":"normal","rep_range":{"start":8,"end":12}}]},{"exercise_template_id":"TEST-ROW","superset_id":0,"sets":[{"type":"warmup","reps":10}]}]}]}"#
    var exercise = row
    exercise.restSeconds = 120
    let read = try HevyClient(apiKey: testKey) { [self] request in
      reply(request.url?.path == "/v1/routines" ? plan : templates)
    }
    var pack = try await read.download(.routines, library: [exercise])
    XCTAssertTrue(pack.workouts.isEmpty)
    XCTAssertEqual(pack.cues["row"]?.texts, ["Control"])
    XCTAssertEqual(pack.exercises.first?.restSeconds, 120)
    let blocks = try XCTUnwrap(pack.routines.first?.blocks)
    XCTAssertNotNil(blocks[0].supersetID)
    XCTAssertEqual(blocks[0].supersetID, blocks[1].supersetID)
    XCTAssertEqual(blocks[0].sets[0].repRange, RepRange(low: 8, high: 12))
    XCTAssertFalse(blocks[0].sets[0].done)
    pack.routines[0].blocks[0].sets[0].repsPerSide = true
    let write = try HevyClient(apiKey: testKey) { [self] request in
      if request.httpMethod == "POST" {
        XCTAssertEqual(request.url?.path, "/v1/routines")
        let payload = try XCTUnwrap(request.httpBody)
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: payload) as? [String: Any])
        let body = try XCTUnwrap(root["routine"] as? [String: Any])
        XCTAssertEqual(body["notes"] as? String, "Easy")
        let exercises = try XCTUnwrap(body["exercises"] as? [[String: Any]])
        XCTAssertEqual(exercises.first?["rest_seconds"] as? Int, 120)
        XCTAssertEqual(exercises[0]["superset_id"] as? Int, exercises[1]["superset_id"] as? Int)
        let set = try XCTUnwrap((exercises.first?["sets"] as? [[String: Any]])?.first)
        XCTAssertEqual(set["rep_range"] as? [String: Int], ["start": 16, "end": 24])
        XCTAssertNil(set["rpe"])
        return reply(#"{"routine":{"id":"created"}}"#, 201)
      }
      return reply(
        request.url?.path == "/v1/routines"
          ? #"{"page":1,"page_count":0,"routines":[]}"# : templates)
    }
    let result = try await write.upload(pack, library: [exercise])
    XCTAssertEqual(result.created, 1)
    XCTAssertTrue(result.createdWorkoutIDs.isEmpty)
  }

  func testPreflightStopsBeforeWritesOnAmbiguousOrMissingTemplatesAndInvalidRPE() async throws {
    for mode in ["ambiguous", "missing", "rpe"] {
      var second = workout("B")
      if mode == "missing" {
        second.blocks[0].exercise.name = "My Row"
        second.blocks[0].exercise.id = "other-row"
      }
      if mode == "rpe" { second.blocks[0].sets[0].rpe = 6.5 }
      let pack = SetlinePack.export(Journal(), workouts: [workout("A"), second])
      let client = try HevyClient(apiKey: testKey) { [self] request in
        XCTAssertEqual(request.httpMethod, "GET")
        if request.url?.path == "/v1/workouts" { return reply(emptyHistory) }
        if mode == "ambiguous" {
          return reply(
            #"{"page":1,"page_count":1,"exercise_templates":[{"id":"A","title":"Dumbbell Row","type":"weight_reps"},{"id":"B","title":"Dumbbell Row","type":"weight_reps"}]}"#
          )
        }
        return reply(templates)
      }
      do {
        _ = try await client.upload(pack, library: [row])
        XCTFail("Unexpected success")
      } catch { XCTAssertTrue(error.localizedDescription.contains(mode == "rpe" ? "RPE" : "Row")) }
    }
  }

  func testNoRetryOrCredentialDisclosureOnIncompleteWrite() async throws {
    let pack = SetlinePack.export(Journal(), workouts: [workout("A"), workout("B"), workout("C")])
    var writes = 0
    let client = try HevyClient(apiKey: testKey) { [self] request in
      if request.httpMethod == "POST" {
        writes += 1
        if writes == 1 { return reply(confirmation, 201) }
        throw TransferError("Debug: " + testKey)
      }
      return reply(request.url?.path == "/v1/workouts" ? emptyHistory : templates)
    }
    do {
      _ = try await client.upload(pack, library: [row])
      XCTFail("Unexpected success")
    } catch {
      XCTAssertTrue(error.localizedDescription.contains("1 of 3"))
      XCTAssertFalse(error.localizedDescription.contains(testKey))
    }
    XCTAssertEqual(writes, 2)
  }

  func testErrorsDoNotEchoBodyAndOversizeBatchStopsBeforeWrites() async throws {
    XCTAssertThrowsError(try HevyClient(apiKey: "  "))
    XCTAssertThrowsError(try HevyClient(apiKey: "test\nheader: abc"))
    for status in [302, 400, 401, 403, 429, 500, 200] {
      let client = try HevyClient(apiKey: testKey) { [self] _ in reply(testKey, status) }
      do {
        _ = try await client.download(.workouts, library: [row])
        XCTFail("Unexpected success")
      } catch { XCTAssertFalse(error.localizedDescription.contains(testKey)) }
    }
    let client = try HevyClient(apiKey: testKey) { [self] request in
      XCTAssertEqual(request.httpMethod, "GET")
      return reply(#"{"page":1,"page_count":0,"routines":[]}"#)
    }
    let plans = (0...40).map { Routine(name: "Plan \($0)", blocks: [Block(exercise: row)]) }
    do {
      _ = try await client.upload(.export(Journal(), routines: plans))
      XCTFail("Unexpected success")
    } catch { XCTAssertTrue(error.localizedDescription.contains("40")) }
  }

  func testBundledCatalogResolvesCanonicalTemplatesAndExampleRoutines() throws {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent()
    let base = try JSONDecoder().decode(
      [Exercise].self, from: Data(contentsOf: root.appendingPathComponent("Resources/catalog.json"))
    )
    let collection = try ExerciseCollection(
      data: Data(contentsOf: root.appendingPathComponent("Resources/Art/Exercises.json")),
      base: base)
    let library = collection.catalog(from: base)
    XCTAssertEqual(library.count, 451)
    let templates = try library.map { item -> HevyTemplate in
      let title = try XCTUnwrap(collection.byID[item.id]?.name)
      let metric: String
      switch item.metric {
      case .weightReps: metric = "weight_reps"
      case .reps: metric = "reps_only"
      case .time: metric = "duration"
      case .weightTime: metric = "weight_duration"
      case .distanceTime: metric = "distance_duration"
      case .weightDistance: metric = "short_distance_weight"
      }
      return HevyTemplate(
        id: "fixture-" + item.id, title: title, type: metric, equipment: nil,
        primary_muscle_group: nil, is_custom: false)
    }
    let mapper = try HevyMapping(templates: templates, library: library)
    let plans = Routine.examples(library)
    XCTAssertEqual(plans.count, 2)
    let pack = SetlinePack.export(Journal(), routines: plans)
    for transfer in HevyRecord.transfers(from: pack) {
      let data = try mapper.encode(transfer)
      let root = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
      let body = try XCTUnwrap(root["routine"] as? [String: Any])
      let exercises = try XCTUnwrap(body["exercises"] as? [[String: Any]])
      XCTAssertEqual(
        exercises.compactMap { $0["exercise_template_id"] as? String },
        transfer.blocks.map { "fixture-" + $0.exercise.id })
    }
    for item in library {
      let test = Routine(name: "One", blocks: [Block(exercise: item)])
      let transfer = try XCTUnwrap(
        HevyRecord.transfers(from: .export(Journal(), routines: [test])).first)
      XCTAssertNoThrow(try mapper.encode(transfer), item.name)
    }
  }
}
