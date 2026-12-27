import XCTest

@testable import SetlineCore

final class BodyweightTests: XCTestCase {
  private let date = Date(timeIntervalSince1970: 1_674_000_000)
  private let calendar = Calendar(identifier: .gregorian)

  private func exercise(_ id: String, _ metric: Metric = .weightReps) -> Exercise {
    Exercise(
      id: id, name: "Renamed", category: "Pull", equipment: "Other", target: "Back",
      metric: metric, aliases: [])
  }

  private func weight(_ value: Double, after seconds: Double = 0) -> SetlineCore.Measurement {
    Measurement(when: date.addingTimeInterval(seconds), kind: "Body Weight", value: value)
  }

  func testBundledMovementsUseStableIDsAndPartialMovementsUseOnlyExternalLoad() throws {
    let resources = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources")
    let base = try JSONDecoder().decode(
      [Exercise].self, from: Data(contentsOf: resources.appendingPathComponent("catalog.json")))
    let data = try Data(contentsOf: resources.appendingPathComponent("Art/Exercises.json"))
    let library = try ExerciseCollection(data: data, base: base)
    let catalog = library.catalog(from: base)
    func names(_ resistance: Exercise.Resistance) -> Set<String> {
      Set(catalog.filter { $0.resistance == resistance }.compactMap { library.byID[$0.id]?.name })
    }
    XCTAssertEqual(
      names(.assisted),
      [
        "Pull Up (Assisted)", "Chin Up (Assisted)", "Chest Dip (Assisted)",
        "Triceps Dip (Assisted)",
      ])
    XCTAssertEqual(
      names(.weighted),
      [
        "Pull Up (Weighted)", "Chin Up (Weighted)", "Chest Dip (Weighted)",
        "Triceps Dip (Weighted)",
      ])
    XCTAssertTrue(
      names(.bodyweight).isSuperset(of: [
        "Handstand Push Up", "Pull Up", "Chin Up", "Chest Dip", "Triceps Dip", "Ring Dips",
      ]))
    XCTAssertTrue(
      names(.external).isSuperset(of: [
        "Push Up (Weighted)", "Sit Up (Weighted)", "Bench Dip", "Pull Up (Band)",
        "Seated Dip Machine",
      ]))
    var copy = exercise("local-" + UUID().uuidString)
    copy.name = "Pull Up (Weighted)"
    copy.artwork = "weighted-overhand-pull-up"
    XCTAssertEqual(copy.resistance, .external)
    XCTAssertEqual(exercise("machine-assisted-pull-up", .time).resistance, .external)
  }

  func testMoreAssistanceNeverEarnsAWeightRecord() throws {
    let pull = exercise("machine-assisted-pull-up")
    let working = [30.0, 60.0].map { Entry(kg: Unit.lb.kilos($0), reps: 8, done: true) }
    let warmup = Entry(kg: 5, reps: 100, done: true, warmup: true)
    let draft = Entry(kg: 10, reps: 20)
    let session = Session(
      start: date, end: date.addingTimeInterval(60),
      blocks: [Block(exercise: pull, sets: working + [warmup, draft])])
    var log = Journal(history: [session])
    XCTAssertEqual(session.load, 0)
    XCTAssertEqual(log.load(for: session), 0)
    log.measurements = [weight(Unit.lb.kilos(150))]
    // Each set lifted bodyweight minus assistance. (120 + 90) × 8 = 1680 lb.
    XCTAssertEqual(Unit.lb.display(log.load(for: session)), 1680, accuracy: 1e-8)
    XCTAssertTrue(log.bests(pull.id).isEmpty)
    XCTAssertEqual(log.weightStats(pull.id).estimated, 0)
    XCTAssertEqual(log.weightStats(pull.id).top, 0)
    XCTAssertTrue(log.series(target: pull.id, period: .week, calendar: calendar).isEmpty)
    let rank = try XCTUnwrap(log.exerciseRanks.first)
    XCTAssertEqual(rank.heaviest, 0)
    XCTAssertEqual(rank.mostReps, 8)
    let progress = ExerciseProgress(
      exercise: pull, history: log.history, measurements: log.measurements)
    let record = try XCTUnwrap(progress.records.first)
    XCTAssertEqual(record.values, [.reps: 8, .totalReps: 16])
    XCTAssertTrue(record.bestByReps.isEmpty)
    XCTAssertNil(record.bestVolumeSet)
    XCTAssertEqual(log.history, [session])
    log.measurements = [weight(Unit.lb.kilos(20))]
    XCTAssertEqual(log.load(for: session), 0)
  }

  func testRenamingAssistedMovementDoesNotSuggestMoreAssistance() {
    let id = UUID()
    let dip = exercise("local-4ec0e564-ab39-5c88-8789-3c9f1bca1854")
    let goal = RepRange(low: 8, high: 10)
    let set = Entry(kg: 20, reps: 10, done: true, repRange: goal)
    let old = Session(start: date, blocks: [Block(exercise: dip, sets: [set])], routineID: id)
    let block = Block(exercise: dip, sets: [set.next()])
    let now = Session(start: date.addingTimeInterval(3600), blocks: [block], routineID: id)
    XCTAssertNil(Journal(history: [old]).progression(for: block, in: now))
  }

  func testHistoricalVolumeUsesTheRightBodyweightForEachSession() throws {
    let weighted = exercise("weighted-underhand-chin-up")
    let highReps = Entry(kg: 10, reps: 10, done: true)
    let heavy = Entry(kg: 20, reps: 6, done: true)
    let a = Session(
      start: date, end: date.addingTimeInterval(60),
      blocks: [Block(exercise: weighted, sets: [highReps])])
    let b = Session(
      start: date.addingTimeInterval(3600), end: date.addingTimeInterval(3660),
      blocks: [Block(exercise: weighted, sets: [heavy])])
    var log = Journal(history: [b, a])
    XCTAssertEqual(log.load(for: a), 100)
    log.measurements = [
      weight(100, after: 3661), weight(73, after: 3660), weight(0), weight(70, after: 30),
      weight(65, after: -500),
      Measurement(when: date.addingTimeInterval(60), kind: "Waist", value: 55),
    ]
    log.settings.unit = .kg
    XCTAssertEqual(log.load(for: a), 800)
    XCTAssertEqual(log.load(for: b), 558)
    let progress = ExerciseProgress(
      exercise: weighted, history: log.history, measurements: log.measurements)
    let record = try XCTUnwrap(progress.records.first)
    XCTAssertEqual(record.values, [.setVolume: 800, .heaviest: 20])
    XCTAssertEqual(record.bestVolumeSet, highReps)
    XCTAssertEqual(record.bestByReps, [10: 10, 6: 20])
    XCTAssertEqual(progress.results.map { $0.value(.setVolume) }, [800, 558])
    XCTAssertEqual(log.weightStats(weighted.id).estimated, 0)
    XCTAssertEqual(log.weightStats(weighted.id).top, 20)
    XCTAssertEqual(
      log.graph(.load, range: .year, calendar: calendar, now: date.addingTimeInterval(3660)).last?
        .value, 1358)
    XCTAssertEqual(GraphValue.load.value(a, .kg, bodyweight: log.bodyweight(for: a)), 800)
    log.settings.setWeightUnit(.lb, for: weighted)
    let points = log.series(target: weighted.id, period: .year, calendar: calendar, measure: .load)
    XCTAssertEqual(try XCTUnwrap(points.first?.value), Unit.lb.display(1358), accuracy: 1e-8)
    let total = log.series(
      grouping: .muscle, target: "Back", period: .year, calendar: calendar, measure: .load)
    XCTAssertEqual(total.first?.value, 1358)
    XCTAssertEqual(log.history, [b, a])
  }

  func testBodyweightIsOnlyCountedOnceAndNeverBorrowedFromTheFuture() {
    let reps = Entry(reps: 5, done: true)
    let session = Session(
      start: date,
      blocks: [
        Block(exercise: exercise("overhand-bodyweight-pull-up", .reps), sets: [reps]),
        Block(exercise: exercise("standard-floor-push-up", .reps), sets: [reps]),
        Block(
          exercise: exercise("weighted-plate-sit-up"), sets: [Entry(kg: 10, reps: 5, done: true)]),
      ])
    let log = Journal(history: [session], measurements: [weight(80, after: 1)])
    XCTAssertNil(log.bodyweight(for: session))
    XCTAssertEqual(log.load(for: session), 50)
    var live = Journal(current: session, measurements: [weight(80)])
    XCTAssertEqual(live.load(for: session), 450)
    live.measurements = [weight(75), weight(73)]
    XCTAssertEqual(live.bodyweight(for: session), 75)
    XCTAssertEqual(BodyweightHistory(live.measurements).weight(for: session), 75)
  }
}
