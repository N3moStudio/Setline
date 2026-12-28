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
    for index in journal.measurements.indices {
      journal.measurements[index].progressPhotoID = nil
    }
    journal.exercisePhotos = nil
    journal.profilePhotoID = nil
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
    let localLinks = Dictionary(
      previous.measurements.compactMap { entry in
        entry.progressPhotoID.map { (entry.id, $0) }
      }, uniquingKeysWith: { first, _ in first })
    for index in restored.measurements.indices {
      let id = restored.measurements[index].id
      restored.measurements[index].progressPhotoID = localLinks[id]
    }
    restored.exercisePhotos = previous.exercisePhotos
    restored.profilePhotoID = previous.profilePhotoID
    restored.settings.options.restAlert = previous.settings.options.restAlert
    restored.settings.options.reminders = previous.settings.options.reminders
    return restored
  }
}

extension Journal {
  var validForRestore: Bool {
    func distinct<T: Hashable>(_ array: [T]) -> Bool { Set(array).count == array.count }
    let options = settings.options
    let sessions = history + scheduled + [current].compactMap { $0 }
    guard distinct(routines.map(\.id)), routines.allSatisfy(\.valid), photos.isEmpty,
      exercisePhotos == nil, profilePhotoID == nil,
      distinct(sessions.map(\.id)), distinct(measurements.map(\.id)),
      measurements.allSatisfy({
        $0.progressPhotoID == nil && $0.value > 0 && $0.value.isFinite
          && ($0.kind != "Body Fat %" || $0.value <= 100)
      }),
      options.warmUpPlan?.valid != false,
      distinct(options.gyms.map(\.id)), distinct(settings.sections),
      Set(settings.sections) == Set(SectionKind.allCases),
      (0...7).contains(options.firstDay), (1...60).contains(options.timeStep),
      (0.25...10).contains(options.weightStep), (0...60).contains(options.minutesBefore),
      overrides.allSatisfy({ $0.key == $0.value.id && $0.value.isPortable })
    else { return false }
    for gym in options.gyms {
      guard gym.id != Gym.standard(.lb).id, (0...1000).contains(gym.bar),
        (1...32).contains(gym.plates.count), distinct(gym.plates),
        gym.plates.allSatisfy({ (0.25...1000).contains($0) && ($0 * 4).rounded() == $0 * 4 })
      else { return false }
    }
    for session in sessions {
      guard (session.pausedSeconds ?? 0) >= 0,
        (session.pausedSeconds ?? 0) < 253_402_300_800,
        session.pausedAt.map({ $0 >= session.start }) ?? true,
        session.id == current?.id || (session.pausedAt == nil && session.pausedSeconds == nil),
        distinct(session.blocks.map(\.id))
      else { return false }
      for block in session.blocks {
        guard distinct(block.sets.map(\.id)), block.exercise.isPortable,
          block.loggedWeightUnit == nil || block.exercise.metric.weight
        else { return false }
        for entry in block.sets {
          guard entry.inRange, !entry.countsPerSide || block.exercise.metric.repsRequired,
            entry.repRange == nil || block.exercise.metric.repsRequired,
            !entry.done || entry.valid(for: block.exercise.metric)
          else { return false }
        }
      }
    }
    return true
  }
}
