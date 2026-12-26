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
      return Block(exercise: item, sets: targets)
    }
    return Session(
      start: date, name: name, blocks: fresh, routineID: id, initialBlockIDs: fresh.map(\.id))
  }

  var valid: Bool {
    guard name.nonBlank != nil, !blocks.isEmpty, Set(blocks.map(\.id)).count == blocks.count else {
      return false
    }
    return blocks.allSatisfy { b in
      b.exercise.isPortable && !b.sets.isEmpty && b.note == nil && b.pinnedAtFinish == nil
        && Set(b.sets.map(\.id)).count == b.sets.count
        && b.sets.allSatisfy { !$0.done && $0.started == nil && $0.inRange }
    }
  }
}

extension Entry {
  var validEffort: Bool {
    guard let rpe else { return true }
    return (1...10).contains(rpe) && (rpe * 2).rounded() == rpe * 2
  }
  var inRange: Bool {
    validEffort && (0...9_999_999).contains(seconds) && (0...9_999_999).contains(reps)
      && (0...9_999_999).contains(kg) && (0...9_999_999).contains(meters)
  }
  func summary(_ unit: Unit) -> String {
    func value(_ number: Double) -> String {
      number.formatted(.number.precision(.fractionLength(0...2)))
    }
    var parts = [String]()
    if kg > 0 || zeroLoad == true { parts.append(value(unit.display(kg)) + " " + unit.rawValue) }
    if reps > 0 { parts.append("\(reps) reps") }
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
      !session.blocks.isEmpty,
      session.initialBlockIDs != session.blocks.map(\.id),
      session.blocks.map(\.exercise.id) != routine.blocks.map(\.exercise.id)
    else { return nil }
    let originals = routine.blocks
    routine.blocks = session.blocks.map { block in
      if let index = session.initialBlockIDs?.firstIndex(of: block.id),
        originals.indices.contains(index), originals[index].exercise.id == block.exercise.id,
        originals[index].exercise.metric == block.exercise.metric
      {
        return originals[index]
      }
      let targets = block.sets.map { $0.next() }
      return Block(
        exercise: overrides[block.exercise.id] ?? block.exercise,
        sets: targets.isEmpty ? [Entry()] : targets)
    }
    return routine.valid ? routine : nil
  }

  /// A different movement gets its own history, never the outgoing movement's numbers.
  func replacement(for old: Block, with exercise: Exercise, in session: Session) -> Block {
    let item = overrides[exercise.id] ?? exercise
    let blanks = old.sets.map { Entry(warmup: $0.warmup) }
    var next = Block(exercise: item, sets: blanks.isEmpty ? [Entry()] : blanks)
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
    restUntil = nil
    return true
  }

  func previous(for item: Exercise, before date: Date = .distantFuture) -> PreviousPerformance? {
    var result: PreviousPerformance?
    for session in history where session.start < date {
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
      let unit = workout.loggedUnit ?? settings.unit
      lines += ["## " + workout.name + " · " + workout.start.ISO8601Format()]
      if includeNotes, let note = workout.note?.nonBlank { lines += ["Workout note — " + note] }
      for block in workout.blocks {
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
        var value = prior[index].target(id: target.id)
        value.type = target.type
        result.blocks[i].sets[j] = value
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
    let targets = prior.dropFirst(offset).prefix(3).map { $0.next(keepingEffort: true) }
    return targets.isEmpty ? block : Block(exercise: exercise, sets: targets)
  }
  mutating func addSet(to id: UUID) {
    guard var active = current, let index = active.blocks.firstIndex(where: { $0.id == id }) else {
      return
    }
    let block = active.blocks[index]
    let number = workingOffset(of: block, in: active) + block.sets.filter { !$0.warmup }.count
    let prior = previous(for: block.exercise, before: active.start)?.sets ?? []
    var entry =
      settings.options.autofillPrevious && prior.indices.contains(number)
      ? prior[number].next(keepingEffort: true) : block.sets.last?.next() ?? Entry()
    if entry.warmup { entry.type = .normal }
    active.blocks[index].sets.append(entry)
    current = active
  }
}
