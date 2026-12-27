import Foundation

extension String {
  var nonBlank: String? {
    let clean = trimmingCharacters(in: .whitespacesAndNewlines)
    return clean.isEmpty ? nil : clean
  }
  var matchKey: String { Exercise.tokens(self).joined(separator: " ") }
}

/// A routine contains targets, never dates, completed sets or journal notes.
struct Routine: Identifiable, Codable, Equatable {
  var id = UUID()
  var name = ""
  var blocks = [Block]()
  var instructions: String?
  var folder: String?
  var setCount: Int { blocks.reduce(0) { $0 + $1.sets.count } }

  static func from(_ workout: Session) -> Self {
    Self(name: workout.name, blocks: workout.repeated(at: .now).blocks)
  }

  static func examples(_ catalog: [Exercise]) -> [Self] {
    let byID = Dictionary(uniqueKeysWithValues: catalog.map { ($0.id, $0) })
    func make(_ name: String, _ items: [(String, Int, Int)]) -> Self {
      let blocks = items.compactMap { key, count, reps -> Block? in
        guard let exercise = byID[key] else { return nil }
        return Block(exercise: exercise, sets: (0..<count).map { _ in Entry(reps: reps) })
      }
      return Self(name: name, blocks: blocks)
    }
    return [
      make(
        "Upper Day",
        [
          ("flat-barbell-bench-press", 3, 8), ("chest-supported-dumbbell-row", 3, 10),
          ("standing-dumbbell-shoulder-press", 3, 8), ("wide-grip-cable-lat-pulldown", 3, 10),
          ("standing-dumbbell-biceps-curl", 2, 12), ("rope-cable-triceps-pushdown", 2, 12),
        ]),
      make(
        "Full Body A",
        [
          ("dumbbell-goblet-squat", 3, 10), ("incline-dumbbell-bench-press", 3, 8),
          ("barbell-romanian-deadlift", 3, 8), ("close-grip-seated-cable-row", 3, 10),
          ("alternating-bodyweight-dead-bug", 2, 10),
        ]),
    ].filter { !$0.blocks.isEmpty }
  }

  func session(at date: Date, overrides: [String: Exercise]) -> Session {
    let fresh = blocks.map { block -> Block in
      let item = overrides[block.exercise.id] ?? block.exercise
      let targets = block.sets.map { entry in
        item.metric == block.exercise.metric ? entry.next() : Entry(warmup: entry.warmup)
      }
      return Block(exercise: item, sets: targets, supersetID: block.supersetID)
    }
    var session = Session(
      start: date, name: name, blocks: fresh, routineID: id, initialBlockIDs: fresh.map(\.id),
      initialLinkLayout: fresh.linkLayout)
    session.rememberRoutineSets()
    return session
  }

  var valid: Bool {
    if let folder, RoutineFolder.clean(folder) != folder { return false }
    guard name.nonBlank != nil, !blocks.isEmpty, Set(blocks.map(\.id)).count == blocks.count else {
      return false
    }
    return blocks.allSatisfy { b in
      b.exercise.isPortable && !b.sets.isEmpty && b.note == nil && b.pinnedAtFinish == nil
        && b.loggedWeightUnit == nil
        && Set(b.sets.map(\.id)).count == b.sets.count
        && b.sets.allSatisfy {
          !$0.done && $0.started == nil && $0.inRange
            && ($0.repRange == nil || b.exercise.metric.repsRequired)
        }
    }
  }
}

/// Folder assignments stay separate from workout identity and exercise targets.
/// Older backups omit both folder names and membership. The optional list also
/// lets new folders stay visible before a routine has been moved into them.
struct RoutineFolder: Identifiable {
  let name: String?
  let routines: [Routine]
  var id: String? { name?.lowercased() }

  static func clean(_ value: String) -> String? {
    guard let name = value.nonBlank, name.count <= 80,
      name.rangeOfCharacter(from: .controlCharacters) == nil,
      !name.contains(where: { $0.isNewline })
    else { return nil }
    return name
  }

  static func valid(_ names: [String]) -> Bool {
    var keys = Set<String>()
    return names.allSatisfy { clean($0) == $0 && keys.insert($0.lowercased()).inserted }
  }
}

extension Journal {
  /// A routine pack can carry memberships without containing a folder list.
  var folderNames: [String] {
    var seen = Set<String>()
    return ((routineFolderNames ?? []) + routines.compactMap(\.folder))
      .filter { seen.insert($0.lowercased()).inserted }
  }

  var routineGroups: [RoutineFolder] {
    let groups = Dictionary(grouping: routines) { $0.folder?.lowercased() }
    let folders = folderNames.map {
      RoutineFolder(name: $0, routines: groups[$0.lowercased()] ?? [])
    }
    return folders + [RoutineFolder(name: nil, routines: groups[nil] ?? [])]
  }

  func availableFolderName(_ raw: String, replacing old: String? = nil) -> String? {
    guard let name = RoutineFolder.clean(raw),
      !folderNames.contains(where: {
        $0.lowercased() == name.lowercased() && $0.lowercased() != old?.lowercased()
      })
    else { return nil }
    return name
  }

  @discardableResult
  mutating func createFolder(_ raw: String, moving id: UUID? = nil) -> Bool {
    guard let name = availableFolderName(raw) else { return false }
    if let id, !routines.contains(where: { $0.id == id }) { return false }
    routineFolderNames = folderNames + [name]
    if let id { return moveRoutine(id, to: name) }
    return true
  }

  @discardableResult
  mutating func moveRoutine(_ id: UUID, to name: String?) -> Bool {
    var items = routines
    let names = folderNames
    guard let index = items.firstIndex(where: { $0.id == id }) else { return false }
    let destination = names.first { $0.lowercased() == name?.lowercased() }
    guard name == nil || destination != nil else { return false }
    items[index].folder = destination
    routineFolderNames = names.isEmpty ? nil : names
    routines = items
    return true
  }

  /// Removing a folder only removes the grouping. Routine IDs, order, dates,
  /// active sessions and links to historical workouts all remain intact.
  @discardableResult
  mutating func renameFolder(_ old: String, to raw: String?) -> Bool {
    var names = folderNames
    guard let index = names.firstIndex(where: { $0.lowercased() == old.lowercased() })
    else { return false }
    let replacement: String?
    if let raw {
      guard let name = availableFolderName(raw, replacing: old) else { return false }
      names[index] = name
      replacement = name
    } else {
      names.remove(at: index)
      replacement = nil
    }
    var items = routines
    for i in items.indices where items[i].folder?.lowercased() == old.lowercased() {
      items[i].folder = replacement
    }
    routineFolderNames = names.isEmpty ? nil : names
    routines = items
    return true
  }
}

extension Entry {
  var validEffort: Bool {
    guard let rpe else { return true }
    return (1...10).contains(rpe) && (rpe * 2).rounded() == rpe * 2
  }
  var inRange: Bool {
    validEffort && (repRange?.isValid ?? true) && (0...9_999_999).contains(seconds)
      && (0...9_999_999).contains(reps)
      && (0...9_999_999).contains(kg) && (0...9_999_999).contains(meters)
  }
  func summary(_ unit: Unit) -> String {
    func value(_ number: Double) -> String {
      number.formatted(.number.precision(.fractionLength(0...2)))
    }
    var parts = [String]()
    if kg > 0 || zeroLoad == true { parts.append(value(unit.display(kg)) + " " + unit.rawValue) }
    if !done, let repRange {
      parts.append(repRange.label + " reps")
    } else if reps > 0 {
      parts.append(reps == 1 ? "1 rep" : "\(reps) reps")
    }
    if meters > 0 { parts.append(value(meters) + " m") }
    if seconds > 0 { parts.append(String(format: "%d:%02d", seconds / 60, seconds % 60)) }
    let effort = rpe.map { " @ " + value($0) + " RPE" } ?? ""
    return (type == .normal ? "" : type.title + " · ") + parts.joined(separator: " × ") + effort
  }
}

extension Exercise {
  var isPortable: Bool {
    func safeKey(_ key: String) -> Bool {
      !key.isEmpty && key.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" }
    }
    return (0...3600).contains(restSeconds ?? 0) && safeKey(id) && (artwork.map(safeKey) ?? true)
      && name.nonBlank != nil && Self.groups.contains(category) && equipment.nonBlank != nil
      && target.nonBlank != nil
  }
}

struct PreviousPerformance {
  let date: Date
  let sets: [Entry]
}

extension Journal {
  /// Reuse untouched targets, including distinct targets for repeated exercises.
  /// A heavier set, a new RPE or skipping an exercise isn't a change to the plan.
  var pendingRoutineUpdate: Routine? {
    guard let session = current, let id = session.routineID,
      var routine = routines.first(where: { $0.id == id }),
      !session.blocks.isEmpty, let initial = session.initialBlockIDs
    else { return nil }
    var originals = routine.blocks
    let listChanged =
      initial != session.blocks.map(\.id)
      && session.blocks.map(\.exercise.id) != originals.map(\.exercise.id)
    let linksChanged =
      session.blocks.map(\.exercise.id) == originals.map(\.exercise.id)
      && session.blocks.linkLayout != session.initialLinkLayout
      && session.blocks.linkLayout != originals.linkLayout
    func originalIndex(_ block: Block) -> Int? {
      guard let index = initial.firstIndex(of: block.id), originals.indices.contains(index),
        originals[index].exercise.id == block.exercise.id,
        originals[index].exercise.metric == block.exercise.metric
      else { return nil }
      return index
    }
    var setsChanged = false
    for block in session.blocks {
      // An older repeat, a partial workout or a plan edited separately may
      // have a different set count. Don't infer a deletion from that mismatch.
      guard let ids = session.initialSetIDs?[block.id], ids.count != block.sets.count,
        let index = originalIndex(block), originals[index].sets.count == ids.count
      else { continue }
      let targets = originals[index].sets
      originals[index].sets = block.sets.map { entry in
        // Deleting a middle row must keep the later row's own target.
        if let position = ids.firstIndex(of: entry.id) { return targets[position] }
        return entry.next()
      }
      setsChanged = true
    }
    guard listChanged || linksChanged || setsChanged else { return nil }
    if listChanged || linksChanged {
      routine.blocks = session.blocks.map { block in
        if let index = originalIndex(block) {
          var plan = originals[index]
          plan.supersetID = block.supersetID
          return plan
        }
        return Block(
          exercise: overrides[block.exercise.id] ?? block.exercise,
          sets: block.sets.map { $0.next() }, supersetID: block.supersetID)
      }
    } else {
      routine.blocks = originals
    }
    routine.blocks.removeAll { $0.sets.isEmpty }
    routine.blocks.clearOrphanedLinks()
    return routine.valid ? routine : nil
  }

  /// A different movement gets its own history, never the outgoing movement's numbers.
  func replacement(for old: Block, with exercise: Exercise, in session: Session) -> Block {
    let item = overrides[exercise.id] ?? exercise
    let blanks = old.sets.map { Entry(warmup: $0.warmup) }
    var next = Block(
      exercise: item, sets: blanks.isEmpty ? [Entry()] : blanks, supersetID: old.supersetID)
    guard let index = session.blocks.firstIndex(where: { $0.id == old.id }) else { return next }
    var plan = session
    plan.blocks[index] = next
    next = fillingTargets(in: plan).blocks[index]
    return next
  }
  mutating func replaceExercise(_ id: UUID, with exercise: Exercise) {
    guard var session = current, let i = session.blocks.firstIndex(where: { $0.id == id }),
      session.blocks[i].exercise.id != exercise.id
    else { return }
    let next = replacement(for: session.blocks[i], with: exercise, in: session)
    session.blocks[i] = next
    current = session
  }

  mutating func installExamplesIfNeeded(_ catalog: [Exercise]) {
    if savedRoutines == nil { routines = Routine.examples(catalog) }
  }

  @discardableResult
  mutating func start(_ routine: Routine, at date: Date = .now) -> Bool {
    guard current == nil, routine.valid else { return false }
    current = fillingTargets(in: routine.session(at: date, overrides: overrides))
    skipRest()
    return true
  }

  /// Only the comparison changes. Editable values still follow the autofill setting.
  /// Quick workouts have no routine, so they compare across all workouts.
  func previousColumn(for item: Exercise, in session: Session) -> PreviousPerformance? {
    let routineID = settings.options.compareSameRoutine ? session.routineID : nil
    return previous(for: item, before: session.start, routineID: routineID)
  }

  func previous(for item: Exercise, before date: Date = .distantFuture, routineID: UUID? = nil)
    -> PreviousPerformance?
  {
    var result: PreviousPerformance?
    for session in history where session.start < date {
      if let routineID, session.routineID != routineID { continue }
      if let result, result.date >= session.start { continue }
      let sets = session.blocks.filter {
        $0.exercise.id == item.id && $0.exercise.metric == item.metric
      }
      .flatMap(\.work)
      if !sets.isEmpty { result = PreviousPerformance(date: session.start, sets: sets) }
    }
    return result
  }

  /// Keep notes scoped to their original session, even if the same exercise appears twice.
  mutating func setSessionNote(_ note: String, sessionID: UUID, blockID: UUID? = nil) {
    func edit(_ session: inout Session) {
      if let blockID {
        guard let index = session.blocks.firstIndex(where: { $0.id == blockID }) else { return }
        var list = session.blocks[index].note ?? NoteList()
        if let first = list.items.first {
          if note.isEmpty { list.remove(first.id) } else { list.update(first.id, text: note) }
        } else if !note.isEmpty {
          _ = list.add(.init(note))
        }
        session.blocks[index].note = list.items.isEmpty ? nil : list
      } else {
        session.note = note.isEmpty ? nil : note
      }
    }
    if var active = current, active.id == sessionID {
      edit(&active)
      current = active
    } else if let i = history.firstIndex(where: { $0.id == sessionID }) {
      edit(&history[i])
    }
  }

  func report(for workouts: [Session], includeNotes: Bool = true, compare: Bool = true) -> String {
    var lines = [
      "# Setline workout review", "",
      "Summarize my training, compare completed sets with the previous workout where available, and suggest what to track next time. Treat the notes as journal entries. Flag missing context and avoid guessing.",
      "",
    ]
    for workout in workouts {
      lines += ["## " + workout.name + " · " + workout.start.ISO8601Format()]
      if includeNotes, let note = workout.note?.nonBlank { lines += ["Workout note — " + note] }
      for block in workout.blocks {
        // Keep both sides of this comparison in the unit used when logging the lift.
        let unit = block.loggedWeightUnit ?? workout.loggedUnit ?? settings.unit
        lines += ["", "### " + block.exercise.name]
        let done = block.sets.filter { $0.done && $0.valid(for: block.exercise.metric) }
        for (n, entry) in done.enumerated() {
          lines.append("- Set \(n+1) · " + entry.summary(unit))
        }
        if compare, let last = previous(for: block.exercise, before: workout.start) {
          lines.append(
            "Previous working sets (\(last.date.ISO8601Format())) — "
              + last.sets.map { $0.summary(unit) }.joined(separator: ", "))
        }
        if includeNotes {
          for cue in block.pinnedAtFinish?.nonBlank?.texts ?? [] {
            lines.append("Pinned cue — " + cue)
          }
          for note in block.note?.nonBlank?.texts ?? [] {
            lines.append("This workout only — " + note)
          }
        }
      }
      lines.append("")
    }
    return lines.joined(separator: "\n")
  }
}

extension Entry {
  func target(id: UUID) -> Self {
    var copy = next(keepingEffort: true)
    copy.id = id
    return copy
  }
}
extension Journal {
  /// Use the same positions for the Previous column and the editable targets.
  /// Repeated blocks share one sequence of working sets. Warm-ups don't advance it.
  func workingOffset(of block: Block, in session: Session) -> Int {
    session.blocks.prefix { $0.id != block.id }
      .filter { $0.exercise.id == block.exercise.id && $0.exercise.metric == block.exercise.metric }
      .reduce(0) { count, prior in count + prior.sets.filter { !$0.warmup }.count }
  }

  func fillingTargets(in session: Session) -> Session {
    guard settings.options.autofillPrevious else { return session }
    var result = session
    for (i, block) in session.blocks.enumerated() {
      guard let prior = previous(for: block.exercise, before: session.start)?.sets else { continue }
      var index = workingOffset(of: block, in: session)
      for (j, target) in block.sets.enumerated() where !target.warmup {
        guard prior.indices.contains(index) else { break }
        defer { index += 1 }
        guard !target.done, target.started == nil else { continue }
        result.blocks[i].sets[j] = prior[index].recalled(id: target.id, for: target)
      }
    }
    return result
  }

  func newBlock(_ exercise: Exercise) -> Block {
    let block = Block(exercise: exercise)
    guard settings.options.autofillPrevious,
      let prior = previous(for: exercise, before: current?.start ?? .now)?.sets
    else { return block }
    let offset = current.map { workingOffset(of: block, in: $0) } ?? 0
    let targets = prior.dropFirst(offset).prefix(3).map { $0.recalled(id: UUID()) }
    return targets.isEmpty ? block : Block(exercise: exercise, sets: targets)
  }
  mutating func addSet(to id: UUID) {
    guard var active = current, let index = active.blocks.firstIndex(where: { $0.id == id }) else {
      return
    }
    let block = active.blocks[index]
    // A workout restored from an older version may predate the set snapshot.
    active.rememberRoutineSets()
    let number = workingOffset(of: block, in: active) + block.sets.filter { !$0.warmup }.count
    let prior = previous(for: block.exercise, before: active.start)?.sets ?? []
    var entry =
      settings.options.autofillPrevious && prior.indices.contains(number)
      ? prior[number].next(keepingEffort: true) : block.sets.last?.next() ?? Entry()
    entry.repRange = block.sets.last?.repRange
    if entry.warmup { entry.type = .normal }
    active.blocks[index].sets.append(entry)
    current = active
  }
  mutating func removeSet(_ setID: UUID, from blockID: UUID) {
    guard var active = current, let index = active.blocks.firstIndex(where: { $0.id == blockID }),
      let row = active.blocks[index].sets.firstIndex(where: { $0.id == setID })
    else { return }
    active.rememberRoutineSets()
    active.blocks[index].sets.remove(at: row)
    current = active
  }
}

extension Block {
  var commonRepRange: RepRange? {
    let planned = sets.filter { !$0.warmup }
    guard let first = planned.first?.repRange, first.isValid,
      planned.allSatisfy({ $0.repRange == first })
    else { return nil }
    return first
  }
}

enum ProgressionCue: Equatable {
  case increaseLoad, reduceLoad, increaseReps, reduceReps
  var increase: Bool { self == .increaseLoad || self == .increaseReps }
  var title: String {
    switch self {
    case .increaseLoad: "Try more weight"
    case .reduceLoad: "Try less weight"
    case .increaseReps: "Try more reps"
    case .reduceReps: "Try fewer reps"
    }
  }
}

extension Journal {
  /// Only compare complete, matching work from this same routine. This is
  /// advisory. Never rewrite logged performance, equipment loads or targets.
  func progression(for block: Block, in session: Session) -> ProgressionCue? {
    let item = block.exercise
    guard let routineID = session.routineID, let goal = block.commonRepRange,
      item.metric.repsRequired, item.resistance != .assisted,
      !item.name.localizedCaseInsensitiveContains("assisted"),
      !item.equipment.localizedCaseInsensitiveContains("assisted"),
      session.blocks.filter({ $0.exercise.id == item.id }).count == 1,
      let prior = history.filter({ $0.routineID == routineID && $0.start < session.start })
        .max(by: { $0.start < $1.start })
    else { return nil }
    let records = prior.blocks.filter { $0.exercise.id == item.id }
    let planned = block.sets.filter { !$0.warmup }
    guard records.count == 1, let old = records.first,
      old.exercise.metric == item.metric, old.exercise.equipment == item.equipment,
      old.work.count == planned.count, old.work.count == old.sets.filter({ !$0.warmup }).count,
      old.work.allSatisfy({ $0.type == .normal && $0.repRange == goal }),
      planned.allSatisfy({ $0.type == .normal && !$0.done }),
      !item.metric.weight || old.work.allSatisfy({ $0.kg > 0 })
    else { return nil }
    if old.work.allSatisfy({ $0.reps >= goal.high && ($0.rpe ?? 0) < 10 }) {
      return item.metric.weight ? .increaseLoad : .increaseReps
    }
    if old.work.allSatisfy({ $0.reps < goal.low }) {
      return item.metric.weight ? .reduceLoad : .reduceReps
    }
    return nil
  }
}
