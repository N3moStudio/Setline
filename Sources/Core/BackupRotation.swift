import Foundation

/// Device-local random names prevent two iPhones sharing a folder from rotating
/// each other's journals. The folder grant and naming key never enter a backup.
struct BackupRotation {
  let id: UUID

  func latest(in folder: URL) -> URL {
    folder.appendingPathComponent("Setline-\(id.uuidString.prefix(12))-Latest.json")
  }

  func previous(in folder: URL) -> URL {
    folder.appendingPathComponent("Setline-\(id.uuidString.prefix(12))-Previous.json")
  }

  /// Caller coordinates exclusive access to both files. Don't touch either
  /// snapshot unless the proposed replacement round-trips as a restorable journal.
  func save(_ journal: Journal, in folder: URL, at date: Date = .now) throws -> Date {
    try save(journal, current: latest(in: folder), prior: previous(in: folder), at: date)
  }

  func save(_ journal: Journal, current: URL, prior: URL, at date: Date = .now) throws -> Date {
    guard current != prior else { throw CocoaError(.fileWriteInvalidFileName) }
    let backup = JournalBackup(journal, date: date)
    let data = try backup.encoded()
    guard try JournalBackup.read(data).journal == backup.journal else {
      throw CocoaError(.fileReadCorruptFile)
    }

    if let oldData = try existing(current) {
      let old = try JournalBackup.read(oldData)
      if old.journal == backup.journal { return old.created }
      if let older = try existing(prior) { _ = try JournalBackup.read(older) }
      try write(oldData, to: prior)
    }
    try write(data, to: current)
    return backup.created
  }

  private func existing(_ file: URL) throws -> Data? {
    do {
      let values = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
      guard values.isRegularFile == true, values.isSymbolicLink != true else {
        throw CocoaError(.fileReadNoPermission)
      }
      return try Data(contentsOf: file)
    } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
      return nil
    }
  }

  private func write(_ data: Data, to file: URL) throws {
    try data.write(to: file, options: .atomic)
    guard try Data(contentsOf: file) == data else { throw CocoaError(.fileWriteUnknown) }
  }
}
