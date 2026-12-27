import Foundation

/// The ordered exercise index bundled in Art/Exercises.json. A row can reference a
/// bundled movement, preserving its history, or define a new, stable movement.
/// The artwork is resolved by ID, separately from personal photos and backups.
struct ExerciseCollection {
  struct Row: Codable {
    let id: String
    let name: String
    let category: String
    let target: String
    let equipment: String
    let metric: Metric
    let picture: Data?
    let steps: [String]?
    var mistakes: [String]? = nil
  }
  struct Document: Codable {
    let version: Int
    let exercises: [Row]
  }
  enum Issue: LocalizedError {
    case invalid
    var errorDescription: String? {
      switch self {
      case .invalid: return "The exercise library is invalid."
      }
    }
  }
  static let byteLimit = 24 * 1024 * 1024
  let orderedIDs: [String]
  let byID: [String: Row]
  let additions: [Exercise]
  private let retiredIDs: Set<String>

  init(data: Data, base: [Exercise], local: [String: Exercise] = [:]) throws {
    guard data.count <= Self.byteLimit,
      let file = try? JSONDecoder().decode(Document.self, from: data),
      file.version == 1, (1...1000).contains(file.exercises.count)
    else { throw Issue.invalid }
    let builtins = Dictionary(uniqueKeysWithValues: base.map { ($0.id, $0) })
    // A saved edit to one bundled row must never claim another row by alias.
    let reserved = Set(file.exercises.map(\.id))
    var personal = [String: [Exercise]]()
    for item in local.values where builtins[item.id] == nil && !reserved.contains(item.id) {
      personal[item.name, default: []].append(item)
    }
    var names = Set<String>()
    var sourceIDs = Set<String>()
    var ordered = [String]()
    var rows = [String: Row]()
    var extra = [Exercise]()
    for row in file.exercises {
      guard sourceIDs.insert(row.id).inserted, !row.name.matchKey.isEmpty, row.name.count <= 150,
        names.insert(row.name.matchKey).inserted,
        Exercise.groups.contains(row.category), Exercise.muscles.contains(row.target),
        !row.equipment.matchKey.isEmpty, row.equipment.count <= 60,
        (row.picture?.count ?? 0) <= 256 * 1024,
        (row.mistakes?.count ?? 0) <= 3,
        row.mistakes?.allSatisfy({
          !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && $0.count <= 160
        }) ?? true,
        (row.steps?.count ?? 0) <= 30,
        row.steps?.allSatisfy({
          !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && $0.count <= 1000
        }) ?? true
      else { throw Issue.invalid }
      var key = row.id
      if let original = builtins[key] {
        guard original.metric == row.metric else { throw Issue.invalid }
      } else {
        // Restrict new identifiers to their own namespace. A file must never
        // introduce paths, borrow unrelated demo IDs, or rewrite journal data.
        guard key.hasPrefix("local-"), UUID(uuidString: String(key.dropFirst(6))) != nil else {
          throw Issue.invalid
        }
        if local[key] == nil, let existing = personal[row.name], existing.count == 1,
          let candidate = existing.first, candidate.equipment == row.equipment,
          candidate.metric == row.metric, candidate.target == row.target, rows[candidate.id] == nil
        {
          key = candidate.id
        }
        extra.append(
          Exercise(
            id: key, name: row.name, category: row.category, equipment: row.equipment,
            target: row.target, metric: row.metric, aliases: []))
      }
      guard rows[key] == nil else { throw Issue.invalid }
      rows[key] = row
      ordered.append(key)
    }
    orderedIDs = ordered
    byID = rows
    additions = extra
    retiredIDs = Set(builtins.keys).subtracting(ordered)
  }

  // Keep historical IDs in the journal. Even an old rest-time override should
  // never put a retired built-in back into the active exercise picker.
  func catalog(from base: [Exercise]) -> [Exercise] {
    filterLibrary(base + additions, onlyCollection: true).map { item in
      guard let row = byID[item.id], row.target != item.target else { return item }
      var movement = item
      movement.target = row.target
      movement.secondary = item.secondary?.filter { $0 != row.target }
      return movement
    }
  }

  func visibleLibrary(_ items: [Exercise]) -> [Exercise] {
    let personal = items.filter { byID[$0.id] == nil && !retiredIDs.contains($0.id) }
    return filterLibrary(items, onlyCollection: true) + personal
  }

  func filterLibrary(_ items: [Exercise], onlyCollection: Bool) -> [Exercise] {
    let ordered: [Exercise]
    if onlyCollection {
      let available = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
      ordered = orderedIDs.compactMap { available[$0] }
    } else {
      ordered = items
    }
    return ordered.map { item in
      guard let label = byID[item.id]?.name, !item.aliases.contains(label), label != item.name
      else { return item }
      var result = item
      result.aliases.append(label)
      return result
    }
  }
}

extension FormGuide {
  /// Never infer an exercise guide from an illustration. Several lifts can
  /// share the same pose, and a user may change their picture at any time.
  static func instructions(for exercise: Exercise, base: [Exercise], library: ExerciseCollection?)
    -> [String]
  {
    let row = library?.byID[exercise.id]
    if let original = base.first(where: { $0.id == exercise.id }) {
      guard original.name == exercise.name, original.equipment == exercise.equipment,
        original.metric == exercise.metric,
        original.target == exercise.target || row?.target == exercise.target
      else { return [] }
      if let specific = row?.steps, !specific.isEmpty { return specific }
      return steps(for: exercise)
    }
    guard let row, row.name == exercise.name || exercise.aliases.contains(row.name),
      row.equipment == exercise.equipment, row.metric == exercise.metric,
      row.target == exercise.target
    else { return [] }
    return row.steps ?? []
  }
}
