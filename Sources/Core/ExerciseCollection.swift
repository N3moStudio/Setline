import Foundation

/// A local overlay for a personal exercise library. An entry can reference a
/// bundled movement, preserving its history, or define a new, stable movement.
/// The recorded display order and pictures live outside of workout exports.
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
  }
  struct Document: Codable {
    let version: Int
    let exercises: [Row]
  }
  enum Issue: LocalizedError {
    case invalid
    case invalidPicture(String)
    var errorDescription: String? {
      switch self {
      case .invalid: return "Choose a Setline exercise collection with unique exercises."
      case .invalidPicture(let name): return "The picture for \(name) could not be read."
      }
    }
  }
  static let byteLimit = 24 * 1024 * 1024
  let orderedIDs: [String]
  let byID: [String: Row]
  let additions: [Exercise]

  init(data: Data, base: [Exercise], local: [String: Exercise] = [:]) throws {
    guard data.count <= Self.byteLimit,
      let file = try? JSONDecoder().decode(Document.self, from: data),
      file.version == 1, (1...1000).contains(file.exercises.count)
    else { throw Issue.invalid }
    let builtins = Dictionary(uniqueKeysWithValues: base.map { ($0.id, $0) })
    var personal = [String: [Exercise]]()
    for item in local.values where builtins[item.id] == nil {
      for label in Set(([item.name] + item.aliases).map(\.matchKey)) {
        personal[label, default: []].append(item)
      }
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
        if local[key] == nil, let existing = personal[row.name.matchKey], existing.count == 1,
          let candidate = existing.first, candidate.equipment == row.equipment,
          candidate.metric == row.metric, rows[candidate.id] == nil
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
