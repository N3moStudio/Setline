import Foundation

/// Only the journal travels in a file. Photos and notification permissions
/// always belong to the device doing the restore.
struct JournalBackup: Codable {
  let version: Int
  let created: Date
  private(set) var journal: Journal
  init(_ log: Journal, date: Date = .now) {
    version = 1
    created = date
    journal = log
    journal.photos = []
    journal.settings.options.restAlert = false
    journal.settings.options.reminders = false
  }

  func encoded() throws -> Data { try JSONEncoder().encode(self) }

  static func read(_ data: Data) throws -> Self {
    let backup = try JSONDecoder().decode(Self.self, from: data)
    guard backup.version == 1, backup.journal.validForRestore else {
      throw CocoaError(.fileReadCorruptFile)
    }
    return backup
  }

  func restoring(over previous: Journal) -> Journal {
    var restored = journal
    restored.photos = previous.photos
    restored.settings.options.restAlert = previous.settings.options.restAlert
    restored.settings.options.reminders = previous.settings.options.reminders
    return restored
  }
}

extension Journal {
  fileprivate var validForRestore: Bool {
    func distinct<T: Hashable>(_ array: [T]) -> Bool { Set(array).count == array.count }
    func safeKey(_ key: String) -> Bool {
      !key.isEmpty && key.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" }
    }
    func validExercise(_ e: Exercise) -> Bool {
      safeKey(e.id) && (e.artwork.map(safeKey) ?? true) && !e.name.isEmpty
    }
    let options = settings.options
    let sessions = history + scheduled + [current].compactMap { $0 }
    guard photos.isEmpty, distinct(sessions.map(\.id)), distinct(measurements.map(\.id)),
      distinct(options.gyms.map(\.id)), distinct(settings.sections),
      Set(settings.sections) == Set(SectionKind.allCases),
      (15...900).contains(settings.rest), (15...900).contains(settings.warmup),
      (0...7).contains(options.firstDay), (1...60).contains(options.timeStep),
      (0.25...10).contains(options.weightStep), (0...60).contains(options.minutesBefore),
      overrides.allSatisfy({ $0.key == $0.value.id && validExercise($0.value) })
    else { return false }
    for gym in options.gyms {
      guard gym.id != Gym.standard(.lb).id, (0...1000).contains(gym.bar),
        (1...32).contains(gym.plates.count), distinct(gym.plates),
        gym.plates.allSatisfy({ (0.25...1000).contains($0) && ($0 * 4).rounded() == $0 * 4 })
      else { return false }
    }
    for session in sessions {
      guard distinct(session.blocks.map(\.id)) else { return false }
      for block in session.blocks {
        guard distinct(block.sets.map(\.id)), validExercise(block.exercise) else { return false }
        for entry in block.sets {
          guard (0...9_999_999).contains(entry.seconds), (0...9_999_999).contains(entry.reps),
            (0...9_999_999).contains(entry.kg), (0...9_999_999).contains(entry.meters),
            !entry.done || entry.valid(for: block.exercise.metric)
          else { return false }
        }
      }
    }
    return true
  }
}
