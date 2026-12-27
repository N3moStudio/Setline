import Foundation
import Observation

/// This permission and the last successful save belong to this installation.
/// They are deliberately absent from the journal, exports, and restored data.
private struct BackupDestination: Codable {
  let id: UUID
  let name: String
  let bookmark: Data
  var saved: Date?

  init(folder: URL) throws {
    guard folder.startAccessingSecurityScopedResource() else {
      throw CocoaError(.fileWriteNoPermission)
    }
    defer { folder.stopAccessingSecurityScopedResource() }
    id = UUID()
    name = folder.lastPathComponent
    bookmark = try folder.bookmarkData(
      options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
  }

  func access<T>(_ operation: (URL, BackupRotation) throws -> T) throws -> T {
    var stale = false
    let folder = try URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &stale)
    guard !stale, folder.startAccessingSecurityScopedResource() else {
      throw CocoaError(.fileReadNoPermission)
    }
    defer { folder.stopAccessingSecurityScopedResource() }
    return try operation(folder, BackupRotation(id: id))
  }
}

/// Serialize File Provider calls away from the main actor. Coordinated reads
/// allow iCloud Drive to fetch a file that is no longer downloaded locally.
private actor BackupFiles {
  func write(_ log: Journal, to destination: BackupDestination) throws -> Date {
    try Task.checkCancellation()
    return try destination.access { folder, pair in
      var failure: NSError?
      var result: Result<Date, Error> = .failure(CocoaError(.fileWriteUnknown))
      NSFileCoordinator().coordinate(
        writingItemAt: pair.latest(in: folder), options: [],
        writingItemAt: pair.previous(in: folder), options: [], error: &failure
      ) { current, prior in
        result = Result {
          try Task.checkCancellation()
          return try pair.save(log, current: current, prior: prior)
        }
      }
      if let failure { throw failure }
      return try result.get()
    }
  }

  func read(_ destination: BackupDestination, previous: Bool) throws -> JournalBackup {
    try destination.access { folder, pair in
      try read(previous ? pair.previous(in: folder) : pair.latest(in: folder))
    }
  }

  func imported(_ url: URL) throws -> JournalBackup {
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    return try read(url)
  }

  private func read(_ url: URL) throws -> JournalBackup {
    var failure: NSError?
    var result: Result<JournalBackup, Error> = .failure(CocoaError(.fileReadUnknown))
    NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &failure) { file in
      result = Result { try JournalBackup.read(Data(contentsOf: file)) }
    }
    if let failure { throw failure }
    return try result.get()
  }
}

@MainActor @Observable
final class AutomaticBackup {
  private let file: URL
  private let files = BackupFiles()
  @ObservationIgnored private var pending: Task<Void, Never>?
  private var destination: BackupDestination?
  private(set) var issue: String?
  private(set) var saving = false
  var folder: String? { destination?.name }
  var saved: Date? { destination?.saved }

  init(directory: URL) {
    file = directory.appendingPathComponent("backup-destination.plist")
    if FileManager.default.fileExists(atPath: file.path) {
      do {
        destination = try PropertyListDecoder().decode(
          BackupDestination.self, from: Data(contentsOf: file))
      } catch {
        issue = "Choose your backup folder again."
      }
    }
  }

  private func remember(_ choice: BackupDestination) throws {
    try PropertyListEncoder().encode(choice).write(
      to: file, options: [.atomic, .completeFileProtection])
    var url = file
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try? url.setResourceValues(values)
    destination = choice
  }

  func enable(folder: URL, journal: Journal) {
    do {
      try remember(BackupDestination(folder: folder))
      schedule(journal, immediately: true)
    } catch {
      issue = "Couldn’t use this folder. Choose a private folder with write access."
    }
  }

  func disable() {
    do {
      if FileManager.default.fileExists(atPath: file.path) {
        try FileManager.default.removeItem(at: file)
      }
      pending?.cancel()
      pending = nil
      destination = nil
      saving = false
      issue = nil
    } catch {
      issue = "Couldn’t turn off backups. Unlock your iPhone and retry."
    }
  }

  /// Called after local persistence succeeds. Collapse typing and set changes
  /// into one backup and retry on launch if iOS suspended a scheduled write.
  func schedule(_ log: Journal, immediately: Bool = false) {
    guard let target = destination else { return }
    pending?.cancel()
    saving = false
    pending = Task {
      do {
        if !immediately { try await Task.sleep(for: .seconds(8)) }
        try Task.checkCancellation()
        saving = true
        let date = try await files.write(log, to: target)
        try Task.checkCancellation()
        if date != target.saved {
          var updated = target
          updated.saved = date
          try remember(updated)
        }
        issue = nil
      } catch {
        guard !Task.isCancelled else { return }
        issue = "Couldn’t update the backup. Check Files or choose a folder again."
      }
      saving = false
      pending = nil
    }
  }

  func snapshot(previous: Bool) async throws -> JournalBackup {
    guard let destination else { throw CocoaError(.fileReadNoSuchFile) }
    return try await files.read(destination, previous: previous)
  }

  func imported(_ url: URL) async throws -> JournalBackup {
    try await files.imported(url)
  }
}
