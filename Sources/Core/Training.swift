import Foundation

enum EffortScale {
  static func rounded(_ value: Double) -> Double {
    min(10, max(1, (value * 2).rounded() / 2))
  }
}

enum SetType: String, Codable, CaseIterable {
  case normal, warmup, dropset, failure
  var title: String {
    switch self {
    case .normal: "Working set"
    case .warmup: "Warm-up"
    case .dropset: "Drop set"
    case .failure: "Failure"
    }
  }
}

/// A planned range is separate from the actual repetitions logged for a set.
struct RepRange: Codable, Equatable {
  var low: Int
  var high: Int
  var isValid: Bool { low > 0 && high > low && high <= 9_999_999 }
  var label: String { "\(low)–\(high)" }
}

/// Keep intermediate input such as "12." intact until the user leaves the field.
/// Only the numeric value is written to a workout or routine.
struct WeightDraft {
  let text: String
  let value: Double

  init?(_ text: String, locale: Locale) {
    let separator = locale.decimalSeparator ?? "."
    var digits = ""
    var fraction: Int?
    for character in text {
      if character == "." || String(character) == separator {
        guard fraction == nil else { return nil }
        fraction = 0
        digits.append(".")
      } else {
        guard character.isNumber, let digit = character.wholeNumberValue, digit < 10 else {
          return nil
        }
        if let count = fraction {
          guard count < 2 else { return nil }
          fraction = count + 1
        }
        digits += String(digit)
      }
    }
    guard let amount = Double("0" + digits), amount <= 9_999_999 else { return nil }
    self.text = text
    value = amount
  }
}

struct Entry: Identifiable, Codable, Equatable {
  var id = UUID()
  var kg = 0.0
  var reps = 0
  var seconds = 0
  var meters = 0.0
  var done = false
  var warmup = false
  var started: Date?
  var rpe: Double?
  var special: SetType?
  var zeroLoad: Bool?
  var repRange: RepRange?
  // Snapshot how the athlete counted this set. A missing flag means the original
  // recorded number, even if the movement now defaults to reps per side.
  var repsPerSide: Bool?
  var countsPerSide: Bool { repsPerSide == true }
  var totalReps: Int { countsPerSide ? reps * 2 : reps }

  func nextForLogging(_ exercise: Exercise, keepingEffort: Bool = false, sameBlock: Bool = false)
    -> Self
  {
    var copy = next(keepingEffort: keepingEffort)
    // A legacy/imported number might be a combined total or a single side.
    // Never silently split it, or copy it into a field that will double it.
    if countsPerSide != exercise.usesPerSideReps && (!sameBlock || repsPerSide == nil) {
      copy.repsPerSide = exercise.usesPerSideReps
      copy.reps = 0
      copy.repRange = nil
      copy.rpe = nil
    }
    return copy
  }
  var plannedReps: String { repRange?.label ?? (reps > 0 ? String(reps) : "—") }
  func recalled(id: UUID, for plan: Entry? = nil) -> Self {
    var value = target(id: id)
    if let plan, plan.countsPerSide != countsPerSide {
      value.repsPerSide = plan.repsPerSide
      value.reps = plan.reps
      value.rpe = plan.rpe
    }
    value.repRange = plan?.repRange
    if let plan { value.type = plan.type }
    return value
  }
  var type: SetType {
    get { warmup ? .warmup : special ?? .normal }
    set {
      warmup = newValue == .warmup
      special = newValue == .dropset || newValue == .failure ? newValue : nil
    }
  }

  func elapsed(at date: Date) -> Int {
    guard let started else { return 0 }
    return Int(min(9_999_999, max(0, date.timeIntervalSince(started))))
  }
  mutating func stop(at date: Date, cap: Bool) {
    guard started != nil else { return }
    let duration = elapsed(at: date)
    seconds = cap && seconds > 0 ? min(seconds, duration) : duration
    started = nil
  }

  func valid(for metric: Metric) -> Bool {
    started == nil && kg.isFinite && meters.isFinite && kg >= 0 && reps >= 0 && seconds >= 0
      && meters >= 0
      && (!countsPerSide || metric.repsRequired)
      && (!metric.repsRequired || reps > 0)
      && (!metric.timeRequired || seconds > 0)
      && (!metric.distance || meters > 0)
      && (!metric.weight || kg > 0 || zeroLoad == true)
      && validEffort
  }
  func next(keepingEffort: Bool = false) -> Self {
    var copy = self
    copy.id = UUID()
    copy.done = false
    copy.started = nil
    if !keepingEffort { copy.rpe = nil }
    return copy
  }

  mutating func setWeight(_ value: Double, in unit: Unit) {
    guard (0...9_999_999).contains(value), value != unit.display(kg) else { return }
    // A weight that rounds to zero in the field must not complete a weighted set.
    let load = (value * 100).rounded() == 0 ? 0 : value
    guard load != unit.display(kg) else { return }
    kg = unit.kilos(load)
    zeroLoad = nil
  }

  mutating func stepWeight(by delta: Double, in unit: Unit) {
    guard delta.isFinite, delta != 0 else { return }
    // Work at the precision of the displayed load. Repeated lb ↔ kg conversions
    // can otherwise leave an invisible positive load after the last decrement.
    let hundredths = (unit.display(kg) * 100).rounded() + (delta * 100).rounded()
    setWeight(min(9_999_999, max(0, hundredths / 100)), in: unit)
  }

  var estimatedMax: Double {
    reps <= 1 ? kg : kg * (1 + Double(reps) / 30)
  }
}

struct Block: Identifiable, Codable, Equatable {
  var id = UUID()
  var exercise: Exercise
  var sets = [Entry()]
  var note: NoteList?
  var pinnedAtFinish: NoteList?
  var supersetID: UUID?
  // Set only on completed exercise blocks. Actual loads always stay in kg.
  var loggedWeightUnit: Unit?
  var hasPerSideReps: Bool { sets.contains(where: \.countsPerSide) }
  var mixedRepCounts: Bool { hasPerSideReps && sets.contains { !$0.countsPerSide } }
  var repColumn: String {
    if mixedRepCounts { return "Reps" }
    if hasPerSideReps { return "Reps/side" }
    return exercise.usesPerSideReps ? "Total reps" : "Reps"
  }
  func repLabel(_ entry: Entry, planned: Bool = false) -> String {
    let count = planned ? entry.plannedReps : String(entry.reps)
    guard mixedRepCounts else { return count }
    return count + (entry.countsPerSide ? "/side" : " total")
  }
  var completedSets: [Entry] { sets.filter { $0.done && $0.valid(for: exercise.metric) } }
  var hasLoggedData: Bool {
    note?.nonBlank != nil || sets.contains { $0.done || $0.started != nil }
  }
  var work: [Entry] { completedSets.filter { !$0.warmup } }
}
struct Session: Identifiable, Codable, Equatable {
  var id = UUID()
  var start = Date()
  var end: Date?
  var pausedAt: Date?
  var pausedSeconds: TimeInterval?
  var name = "Quick Workout"
  var blocks = [Block]()
  var loggedUnit: Unit?
  var note: String?
  var routineID: UUID?
  // Active block IDs in their starting order, before any edits or reordering.
  var initialBlockIDs: [UUID]?
  var initialLinkLayout: [Int?]?
  // The IDs of the live rows before editing, keyed by the live exercise block.
  // These stay stable through autofill, tapping Previous and reordering blocks.
  var initialSetIDs: [UUID: [UUID]]?
  var displayName: String { name.nonBlank ?? "Quick Workout" }
  var completed: Int { blocks.reduce(0) { $0 + $1.completedSets.count } }
  var unfinished: Int { blocks.reduce(0) { $0 + $1.sets.count } - completed }

  mutating func rememberRoutineSets() {
    guard routineID != nil, initialSetIDs == nil else { return }
    initialSetIDs = blocks.reduce(into: [:]) { $0[$1.id] = $1.sets.map(\.id) }
  }

  func repeated(at date: Date, keepingEffort: Bool = false) -> Self {
    var copy = Session(start: date, name: name, routineID: routineID)
    copy.blocks = blocks.map {
      Block(
        exercise: $0.exercise,
        sets: $0.sets.map { $0.next(keepingEffort: keepingEffort && $0.done && !$0.warmup) },
        supersetID: $0.supersetID)
    }
    if routineID != nil {
      copy.initialBlockIDs = copy.blocks.map(\.id)
      copy.initialLinkLayout = copy.blocks.linkLayout
      copy.rememberRoutineSets()
    }
    return copy
  }
}
struct Measurement: Identifiable, Codable, Equatable {
  var id = UUID()
  var when = Date()
  var kind: String
  var value: Double
  // One picture can accompany all the values logged in one visit.
  var progressPhotoID: UUID?
  static let kinds = [
    "Body Weight", "Waist", "Body Fat %", "Lean Body Mass", "Neck", "Shoulder", "Chest",
    "Left Bicep", "Right Bicep", "Left Forearm", "Right Forearm", "Abdomen", "Hips",
    "Left Thigh", "Right Thigh", "Left Calf", "Right Calf",
  ]
  static func orderedKinds(_ names: Set<String>) -> [String] {
    // Keep older entries such as Left Arm distinct from new bicep measurements.
    kinds.filter(names.contains) + names.subtracting(kinds).sorted()
  }

  enum InputError: LocalizedError, Equatable {
    case empty
    case invalid(String)
    var errorDescription: String? {
      switch self {
      case .empty: "Enter at least one measurement."
      case .invalid("Body Fat %"): "Enter body fat as a percentage above 0 and up to 100."
      case .invalid(let kind): "Enter a positive number for \(kind)."
      }
    }
  }

  static func batch(
    _ fields: [String: String], when: Date, settings: Settings, photoID: UUID? = nil
  ) throws -> [Measurement] {
    var result = [Measurement]()
    for kind in orderedKinds(Set(fields.keys)) {
      guard let text = fields[kind]?.nonBlank else { continue }
      let decimal = text.replacingOccurrences(of: ",", with: ".")
        .replacingOccurrences(of: "٫", with: ".")
      guard decimal.allSatisfy({ $0.isNumber || $0 == "." }),
        let number = Double(decimal), number.isFinite, number > 0,
        kind != "Body Fat %" || number <= 100
      else { throw InputError.invalid(kind) }
      let value = settings.options.storedValue(number, kind: kind, weight: settings.unit)
      guard value.isFinite, value > 0 else { throw InputError.invalid(kind) }
      result.append(Measurement(when: when, kind: kind, value: value, progressPhotoID: photoID))
    }
    guard !result.isEmpty else { throw InputError.empty }
    return result
  }

  static func trend(
    _ entries: [Measurement], kind: String, range: GraphRange, now: Date = .now, calendar: Calendar
  ) -> [Measurement] {
    let start =
      range == .all
      ? Date.distantPast
      : calendar.date(
        byAdding: .month, value: range == .quarter ? -3 : -12, to: calendar.startOfDay(for: now)
      ) ?? .distantPast
    return entries.filter { $0.kind == kind && $0.when >= start && $0.when <= now }
      .sorted { $0.when < $1.when }
  }
}

struct Journal: Codable, Equatable {
  var history = [Session]()
  var current: Session?
  var settings = Settings()
  var measurements = [Measurement]()
  var overrides = [String: Exercise]()
  var notes = [String: NoteList]()
  var photos = [String]()
  var exercisePhotos: [String: UUID]?
  var restUntil: Date?
  var restStartedAt: Date?
  var scheduled = [Session]()
  // Absent in journals written before routines shipped. An empty array means
  // the user intentionally removed all routines.
  var savedRoutines: [Routine]?
  var profileName: String?
  var profilePhotoID: UUID?
  var routines: [Routine] {
    get { savedRoutines ?? [] }
    set { savedRoutines = newValue }
  }
  func library(_ bundled: [Exercise]) -> [Exercise] {
    let base = bundled.filter { overrides[$0.id] == nil }
    return (base + Array(overrides.values)).sorted {
      let order = $0.name.localizedStandardCompare($1.name)
      return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
    }
  }
  mutating func saveExercise(_ exercise: Exercise) {
    overrides[exercise.id] = exercise
  }
  mutating func mark(_ block: UUID, _ id: UUID, now: Date = .now) {
    guard var session = current, session.pausedAt == nil,
      let i = session.blocks.firstIndex(where: { $0.id == block }),
      let j = session.blocks[i].sets.firstIndex(where: { $0.id == id })
    else { return }
    let entry = session.blocks[i].sets[j]
    guard entry.valid(for: session.blocks[i].exercise.metric) || entry.done else { return }
    session.blocks[i].sets[j].done.toggle()
    current = session
    let seconds = rest(for: session.blocks[i].exercise)
    restUntil =
      !entry.done && settings.timer && settings.startRest && seconds > 0
      ? now.addingTimeInterval(Double(seconds)) : nil
    restStartedAt = restUntil == nil ? nil : now
  }
  mutating func adjustRest(by seconds: Int, now: Date = .now) {
    guard let end = restUntil, seconds != 0 else { return }
    let next = max(now, end).addingTimeInterval(Double(seconds))
    guard next > now else {
      skipRest()
      return
    }
    if restStartedAt == nil || end <= now { restStartedAt = now }
    restUntil = next
  }
  mutating func skipRest() {
    restStartedAt = nil
    restUntil = nil
  }
  func rest(for exercise: Exercise) -> Int {
    (overrides[exercise.id] ?? exercise).restSeconds ?? 0
  }
  mutating func setRest(_ seconds: Int, for exercise: Exercise) {
    guard (0...3600).contains(seconds) else { return }
    var item = overrides[exercise.id] ?? exercise
    item.restSeconds = seconds
    saveExercise(item)
    if seconds > 0 {
      settings.timer = true
      settings.startRest = true
    }
  }
  mutating func deleteWorkout(id: UUID) {
    guard let index = history.firstIndex(where: { $0.id == id }) else { return }
    history.remove(at: index)
  }
  @discardableResult mutating func finish(at end: Date = .now, updatingRoutine: Bool = false)
    -> Bool
  {
    guard var session = current else { return false }
    session.blocks = session.blocks.compactMap { item in
      var block = item
      block.sets = item.completedSets
      block.loggedWeightUnit = settings.preferredWeightUnit(for: item.exercise)
      block.pinnedAtFinish = notes[item.exercise.id]?.nonBlank
      block.note = item.note?.nonBlank
      return block.sets.isEmpty ? nil : block
    }
    guard !session.blocks.isEmpty else { return false }
    session.blocks.clearOrphanedLinks()
    // Build the routine from the unfiltered plan. History gets only completed sets.
    if updatingRoutine {
      guard let update = pendingRoutineUpdate,
        let index = routines.firstIndex(where: { $0.id == update.id })
      else { return false }
      routines[index] = update
    }
    session.initialBlockIDs = nil
    session.initialLinkLayout = nil
    session.initialSetIDs = nil
    if session.name.nonBlank == nil, let id = session.routineID,
      let routine = routines.first(where: { $0.id == id })
    {
      session.name = routine.name
    }
    session.name = session.displayName
    session.finalizeTime(at: end)
    session.note = session.note?.nonBlank
    session.loggedUnit = settings.unit
    history.insert(session, at: 0)
    current = nil
    skipRest()
    return true
  }
  func weekStats(now: Date = .now, calendar: Calendar = .current) -> (count: Int, streak: Int) {
    guard let today = calendar.dateInterval(of: .weekOfYear, for: now)?.start else { return (0, 0) }
    let weeks = history.compactMap { calendar.dateInterval(of: .weekOfYear, for: $0.start)?.start }
    let seen = Set(weeks)
    var currentWeek = today
    if !seen.contains(today), let last = calendar.date(byAdding: .weekOfYear, value: -1, to: today)
    {
      currentWeek = last
    }
    var streak = 0
    while seen.contains(currentWeek) {
      streak += 1
      guard let older = calendar.date(byAdding: .weekOfYear, value: -1, to: currentWeek) else {
        break
      }
      currentWeek = older
    }
    return (weeks.filter { $0 == today }.count, streak)
  }
  func hasPerSideReps(_ id: String) -> Bool {
    history.contains { session in
      session.blocks.contains { $0.exercise.id == id && $0.work.contains(where: \.countsPerSide) }
    }
  }
  func bests(_ id: String) -> [Int: Double] {
    let perSide = hasPerSideReps(id)
    var best = [Int: Double]()
    for item in history.flatMap(\.blocks)
    where item.exercise.id == id && item.exercise.metric == .weightReps
      && item.exercise.tracksWeightRecords
    {
      for s in item.work where s.kg > 0 && (!perSide || s.countsPerSide) {
        best[s.reps] = max(best[s.reps, default: 0], s.kg)
      }
    }
    return best
  }
  func weightStats(_ id: String) -> (estimated: Double, top: Double, count: Int) {
    let sessions = history.filter { $0.blocks.contains { $0.exercise.id == id } }
    let entries = sessions.flatMap(\.blocks).filter {
      $0.exercise.id == id && $0.exercise.metric == .weightReps && $0.exercise.tracksWeightRecords
    }
    let lifts = entries.filter { $0.exercise.estimatesMax }.flatMap(\.work)
    let perSide = lifts.contains(where: \.countsPerSide)
    let estimates = lifts.filter { !perSide || $0.countsPerSide }.map(\.estimatedMax)
    return (estimates.max() ?? 0, entries.flatMap(\.work).map(\.kg).max() ?? 0, sessions.count)
  }
  var csv: String { SetlineCSV.workouts(history, includeNotes: true) }
}

struct PlateLoad {
  var plates = [Double: Int]()
  var unloaded = 0.0
  static func calculate(total: Double, bar: Double, unit: Unit, available: [Double]? = nil) -> Self?
  {
    guard bar >= 0, total >= bar - 0.00001, total <= 10000 else { return nil }
    let sizes = (available ?? Gym.standard(unit).plates)
      .filter { $0 >= 0.25 && $0 <= 1000 && ($0 * 4).rounded() == $0 * 4 }
      .map { Int($0 * 4) }.sorted(by: >)
    let target = max(0, Int(((total - bar) * 2 + 0.00001).rounded(.down)))
    // Work in quarter units on one side. Taking the largest plate first can miss
    // an exact load when the gym only has a subset of the standard sizes.
    var count = Array(repeating: target + 1, count: target + 1)
    var pick = Array(repeating: 0, count: target + 1)
    count[0] = 0
    for size in sizes where size <= target {
      for n in size...target where count[n - size] + 1 < count[n] {
        count[n] = count[n - size] + 1
        pick[n] = size
      }
    }
    var n = target
    while n > 0 && pick[n] == 0 { n -= 1 }
    var result = Self()
    result.unloaded = max(0, total - bar - Double(n) / 2)
    while n > 0 {
      result.plates[Double(pick[n]) / 4, default: 0] += 1
      n -= pick[n]
    }
    return result
  }
}

struct TrainingReminder: Equatable, Identifiable {
  var id: String
  var fire: Date
  var rest: Bool
  var workoutID: UUID?

  // Keep a slot for the running timer even with a full workout calendar.
  static func upcoming(_ reminders: [Self], after date: Date) -> [Self] {
    let future = reminders.filter { $0.fire > date }.sorted { a, b in
      if a.rest != b.rest { return a.rest }
      return a.fire < b.fire
    }
    return Array(future.prefix(60))
  }
}
extension Journal {
  var alerts: [TrainingReminder] {
    var result = [TrainingReminder]()
    if settings.options.restAlert && settings.timer, let restUntil {
      result.append(.init(id: "rest", fire: restUntil, rest: true, workoutID: current?.id))
    }
    if settings.options.reminders {
      let lead = TimeInterval(settings.options.minutesBefore) * 60
      result += scheduled.map {
        .init(id: $0.id.uuidString, fire: $0.start.addingTimeInterval(-lead), rest: false)
      }
    }
    return result
  }
}

extension Array where Element == Block {
  /// Superset membership is scoped to one routine or session. A lone exercise
  /// has no partner, even when it came from a partially completed superset.
  mutating func clearOrphanedLinks() {
    let counts = Dictionary(grouping: compactMap(\.supersetID), by: { $0 })
    for i in indices {
      if let key = self[i].supersetID, counts[key]?.count == 1 { self[i].supersetID = nil }
    }
  }

  mutating func link(_ first: UUID, with second: UUID) {
    guard first != second, let i = firstIndex(where: { $0.id == first }),
      let j = firstIndex(where: { $0.id == second })
    else { return }
    let left = self[i].supersetID
    let right = self[j].supersetID
    let key = left ?? right ?? UUID()
    if let right, right != key {
      for k in indices where self[k].supersetID == right { self[k].supersetID = key }
    }
    self[i].supersetID = key
    self[j].supersetID = key
  }

  mutating func unlink(_ id: UUID) {
    guard let i = firstIndex(where: { $0.id == id }) else { return }
    self[i].supersetID = nil
    clearOrphanedLinks()
  }

  var linkLayout: [Int?] {
    var number = [UUID: Int]()
    return map { block in
      guard let key = block.supersetID else { return nil }
      if number[key] == nil { number[key] = number.count + 1 }
      return number[key]
    }
  }

  func groupLabel(for block: Block) -> String? {
    guard let key = block.supersetID,
      let index = firstIndex(where: { $0.id == block.id }),
      let group = linkLayout[index]
    else { return nil }
    let members = filter { $0.supersetID == key }
    guard members.count > 1, let position = members.firstIndex(where: { $0.id == block.id }) else {
      return nil
    }
    return "Superset \(group) · \(position+1) of \(members.count)"
  }
}

extension Session {
  /// In a superset the next set is the earliest unfinished round, in workout order.
  var nextBlock: Block? {
    // A group keeps the position of its first exercise even if the last
    // outstanding set is separated from it by an unrelated exercise.
    var pending = [UUID: (round: Int, block: Block)]()
    for block in blocks {
      guard let group = block.supersetID, let round = block.sets.firstIndex(where: { !$0.done })
      else { continue }
      if round < (pending[group]?.round ?? Int.max) { pending[group] = (round, block) }
    }
    for block in blocks {
      if let group = block.supersetID {
        if let next = pending[group] { return next.block }
      } else if block.sets.contains(where: { !$0.done }) {
        return block
      }
    }
    return nil
  }

  func nextSupersetBlock(after id: UUID) -> UUID? {
    guard let index = blocks.firstIndex(where: { $0.id == id }),
      let group = blocks[index].supersetID
    else { return nil }
    return (blocks.suffix(from: index + 1) + blocks.prefix(index)).first {
      $0.supersetID == group && $0.sets.contains { !$0.done }
    }?.id
  }
}
