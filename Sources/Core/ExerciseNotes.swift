import Foundation

/// A field survives focus changes, edits and the removal of its neighbors.
/// IDs are local to an open journal. Portable files contain only the text.
struct NoteList: Codable, Equatable, ExpressibleByStringLiteral {
  struct Item: Identifiable {
    let id: UUID
    var text: String
    init(id: UUID = UUID(), _ text: String) {
      self.id = id
      self.text = text
    }
  }
  private(set) var items: [Item]
  init(_ texts: [String] = []) { items = texts.map { Item($0) } }
  init(stringLiteral value: String) { self.init([value]) }
  var texts: [String] { items.map(\.text) }
  var nonBlank: Self? {
    var result = self
    result.items = items.compactMap { item in
      guard let text = item.text.nonBlank else { return nil }
      return Item(id: item.id, text)
    }
    return result.items.isEmpty ? nil : result
  }
  static func == (lhs: Self, rhs: Self) -> Bool { lhs.texts == rhs.texts }
  mutating func update(_ id: UUID, text: String) {
    guard let i = items.firstIndex(where: { $0.id == id }) else { return }
    items[i].text = text
  }
  mutating func add(_ item: Item = Item("")) -> UUID {
    let value = items.contains { $0.id == item.id } ? Item(item.text) : item
    items.append(value)
    return value.id
  }
  @discardableResult mutating func remove(_ id: UUID) -> Item? {
    guard let i = items.firstIndex(where: { $0.id == id }) else { return nil }
    return items.remove(at: i)
  }
  init(from decoder: Decoder) throws {
    let source = try decoder.singleValueContainer()
    if let text = try? source.decode(String.self) {
      self.init([text])
    } else {
      self.init(try source.decode([String].self))
    }
  }
  func encode(to encoder: Encoder) throws {
    var output = encoder.singleValueContainer()
    if items.count == 1 { try output.encode(items[0].text) } else { try output.encode(texts) }
  }
}

enum NoteKind: String, CaseIterable, Identifiable {
  case pinned, workout
  var id: String { rawValue }
  var title: String { self == .pinned ? "Pinned Exercise Note" : "Workout Note" }
  var symbol: String { self == .pinned ? "pin" : "doc" }
}

/// Workout notes are scoped by both workout and block, even when an exercise
/// appears twice. Pinned notes are shared by exercise across workouts.
enum NoteLocation: Hashable {
  case pinned(exercise: String)
  case workout(session: UUID, block: UUID)
  var kind: NoteKind {
    switch self {
    case .pinned: return .pinned
    case .workout: return .workout
    }
  }
}

extension Journal {
  subscript(_ location: NoteLocation) -> NoteList {
    get {
      switch location {
      case .pinned(let key): return notes[key] ?? NoteList()
      case .workout(let session, let block):
        let workout = current?.id == session ? current : history.first { $0.id == session }
        return workout?.blocks.first { $0.id == block }?.note ?? NoteList()
      }
    }
    set {
      let list = newValue.items.isEmpty ? nil : newValue
      switch location {
      case .pinned(let key): notes[key] = list
      case .workout(let session, let block):
        if current?.id == session, let i = current?.blocks.firstIndex(where: { $0.id == block }) {
          current?.blocks[i].note = list
        } else if let i = history.firstIndex(where: { $0.id == session }),
          let j = history[i].blocks.firstIndex(where: { $0.id == block })
        {
          history[i].blocks[j].note = list
        }
      }
    }
  }

  @discardableResult
  mutating func moveNote(_ id: UUID, from source: NoteLocation, to destination: NoteLocation)
    -> UUID?
  {
    guard source != destination else { return id }
    let exercise: String
    let session: UUID
    let block: UUID
    switch (source, destination) {
    case let (.pinned(key), .workout(s, b)), let (.workout(s, b), .pinned(key)):
      exercise = key
      session = s
      block = b
    default: return nil
    }
    guard current?.id == session,
      current?.blocks.first(where: { $0.id == block })?.exercise.id == exercise,
      let item = self[source].remove(id)
    else { return nil }
    return self[destination].add(item)
  }
}
