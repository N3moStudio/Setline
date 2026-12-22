import XCTest

@testable import SetlineCore

final class ExerciseNotesTests: XCTestCase {
  private let item = Exercise(
    id: "push-up", name: "Push-Up", category: "Push", equipment: "Bodyweight", target: "Chest",
    metric: .reps, aliases: [])
  private func draft() -> Session {
    let sets = [Entry(reps: 9, done: true, rpe: 7.5)]
    return Session(
      start: Date(timeIntervalSince1970: 1_735_689_600),
      blocks: [Block(exercise: item, sets: sets), Block(exercise: item, sets: sets)])
  }

  func testDistinctBoxesAndPinnedSnapshot() throws {
    let session = draft()
    var log = Journal(current: session)
    let pinned = NoteLocation.pinned(exercise: item.id)
    let local = NoteLocation.workout(session: session.id, block: session.blocks[0].id)
    let extra = NoteLocation.workout(session: session.id, block: session.blocks[1].id)
    let a = log[pinned].add(.init("first"))
    let b = log[pinned].add(.init("second"))
    let c = log[local].add(.init("draft"))
    _ = log[local].add(.init("separate"))
    log[local].update(c, text: "one-off")
    XCTAssertEqual(log[extra].texts, [])
    XCTAssertEqual(log[pinned].texts, ["first", "second"])
    log[pinned].remove(a)
    log[pinned].update(a, text: "stale edit")
    XCTAssertEqual(log[pinned].texts, ["second"])
    let moved = try XCTUnwrap(log.moveNote(c, from: local, to: pinned))
    XCTAssertEqual(log[pinned].texts, ["second", "one-off"])
    XCTAssertEqual(log[local].texts, ["separate"])
    XCTAssertNotNil(log.moveNote(moved, from: pinned, to: local))
    XCTAssertNil(
      log.moveNote(b, from: pinned, to: .workout(session: UUID(), block: session.blocks[0].id)))
    XCTAssertEqual(log[pinned].texts, ["second"])
    _ = log[pinned].add(.init("permanent"))
    _ = log[local].add(.init("   "))
    XCTAssertTrue(log.finish(at: session.start.addingTimeInterval(480)))
    log[pinned].update(b, text: "new cue")
    let completed = try XCTUnwrap(log.history.first)
    XCTAssertEqual(completed.blocks.first?.pinnedAtFinish?.texts, ["second", "permanent"])
    XCTAssertEqual(completed.blocks.last?.pinnedAtFinish?.texts, ["second", "permanent"])
    XCTAssertEqual(completed.blocks.first?.note?.texts, ["separate", "one-off"])
    XCTAssertNil(completed.blocks.last?.note)
    XCTAssertNil(completed.repeated(at: .now).blocks.first?.note)
    XCTAssertEqual(log[pinned].texts, ["new cue", "permanent"])
    let report = log.report(for: log.history)
    for term in ["second", "permanent", "separate", "one-off"] {
      XCTAssertTrue(report.contains(term))
    }
    XCTAssertFalse(report.contains("new cue"))
  }

  func testNotesRoundTripAndOptOut() throws {
    let session = draft()
    let cues = NoteList(["first pin", "separate pin\nline", "=private"])
    let notes = NoteList(["warm today", "a, b", "quoted \"word\""])
    var log = Journal(current: session, notes: [item.id: cues])
    log[.workout(session: session.id, block: session.blocks[0].id)] = notes
    XCTAssertTrue(log.finish(at: session.start.addingTimeInterval(1500)))
    let copy = try JournalBackup.read(JournalBackup(log).encoded()).journal
    XCTAssertEqual(copy.notes, log.notes)
    XCTAssertEqual(copy.history, log.history)
    let pack = SetlinePack.export(log, exercises: [item], workouts: log.history, includeNotes: true)
    let restored = try SetlinePack.read(pack.encoded(), library: [item])
    XCTAssertEqual(restored, pack)
    let plan = try ImportPlan(restored, into: Journal(), catalog: [item])
    XCTAssertEqual(plan.pinnedCount, 3)
    let csv = try SetlinePack.read(Data(log.csv.utf8), library: [item])
    XCTAssertEqual(csv.workouts.first?.blocks.first?.note, notes)
    XCTAssertEqual(csv.workouts.first?.blocks.first?.pinnedAtFinish, cues)
    let library = try SetlinePack.read(Data(SetlineCSV.library(pack).utf8), library: [item])
    XCTAssertEqual(library.cues, log.notes)
    let hidden = SetlinePack.export(log, exercises: [item], workouts: log.history)
    let redacted = [
      String(decoding: try hidden.encoded(), as: UTF8.self), SetlineCSV.library(hidden),
      SetlineCSV.workouts(log.history, includeNotes: false),
      log.report(for: log.history, includeNotes: false),
    ]
    for text in redacted {
      for value in ["first pin", "separate pin", "private", "warm today", "a, b", "quoted"] {
        XCTAssertFalse(text.contains(value), "\(value) in \(text.prefix(140))")
      }
    }
  }

  func testLegacySingleNoteAndDuplicateText() throws {
    let old = Data(#"{"push-up":"one\nmultiline reminder"}"#.utf8)
    let decoded = try JSONDecoder().decode([String: NoteList].self, from: old)
    var list = try XCTUnwrap(decoded["push-up"])
    XCTAssertEqual(list.texts, ["one\nmultiline reminder"])
    XCTAssertEqual(
      try JSONDecoder().decode(String.self, from: JSONEncoder().encode(list)), list.texts.first)
    let second = list.add(.init(list.texts[0]))
    list.remove(second)
    XCTAssertEqual(list.texts, ["one\nmultiline reminder"])
  }

  func testSliderPrecision() {
    XCTAssertEqual(EffortScale.rounded(0), 1)
    XCTAssertEqual(EffortScale.rounded(10.4), 10)
    XCTAssertEqual(EffortScale.rounded(8.6), 8.5)
    XCTAssertEqual(EffortScale.rounded(8.8), 9)
    for tick in 2...20 {
      let value = Double(tick) / 2
      XCTAssertEqual(EffortScale.rounded(value), value)
      XCTAssertTrue(Entry(reps: 1, rpe: value).validEffort)
    }
  }
}
