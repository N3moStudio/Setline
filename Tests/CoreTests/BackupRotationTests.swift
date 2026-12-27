import Foundation
import XCTest

@testable import SetlineCore

final class BackupRotationTests: XCTestCase {
  private let rotation = BackupRotation(id: UUID())
  private let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
    UUID().uuidString)

  override func setUpWithError() throws {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  }

  override func tearDownWithError() throws {
    try FileManager.default.removeItem(at: folder)
  }

  private func restore(_ url: URL) throws -> JournalBackup {
    try JournalBackup.read(Data(contentsOf: url))
  }

  func testRotatesOnlyWhenJournalChangesAndOmitsPhotoData() throws {
    var journal = Journal()
    journal.profileName = "Example athlete"
    journal.profilePhotoID = UUID()
    journal.exercisePhotos = ["squat": UUID()]
    journal.photos = ["never-copy"]
    journal.settings.options.reminders = true
    let start = Date(timeIntervalSinceReferenceDate: 100)
    let first = try rotation.save(journal, in: folder, at: start)
    journal.profilePhotoID = UUID()
    XCTAssertEqual(try rotation.save(journal, in: folder), first)
    XCTAssertFalse(FileManager.default.fileExists(atPath: rotation.previous(in: folder).path))
    let latest = rotation.latest(in: folder)
    let old = try restore(latest).journal
    XCTAssertNil(old.profilePhotoID)
    XCTAssertNil(old.exercisePhotos)
    XCTAssertTrue(old.photos.isEmpty)
    XCTAssertFalse(old.settings.options.reminders)
    XCTAssertFalse(latest.lastPathComponent.contains("Example athlete"))
    journal.profileName = "Edited"
    _ = try rotation.save(journal, in: folder)
    XCTAssertEqual(try restore(latest).journal.profileName, "Edited")
    XCTAssertEqual(try restore(rotation.previous(in: folder)).created, start)
    journal.profileName = "Latest"
    _ = try rotation.save(journal, in: folder)
    XCTAssertEqual(try restore(rotation.previous(in: folder)).journal.profileName, "Edited")
    XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path).count, 2)
  }

  func testNeverOverwritesUnrecognizedFilesOrRotatesInvalidJournals() throws {
    var log = Journal()
    _ = try rotation.save(log, in: folder)
    let current = rotation.latest(in: folder)
    let before = try Data(contentsOf: current)
    var invalid = log
    invalid.settings.options.weightStep = -1
    XCTAssertThrowsError(try rotation.save(invalid, in: folder))
    XCTAssertEqual(try Data(contentsOf: current), before)
    let previous = rotation.previous(in: folder)
    let unrelated = Data("unrelated".utf8)
    try unrelated.write(to: previous)
    log.profileName = "New"
    XCTAssertThrowsError(try rotation.save(log, in: folder))
    XCTAssertEqual(try Data(contentsOf: current), before)
    XCTAssertEqual(try Data(contentsOf: previous), unrelated)
    try unrelated.write(to: current)
    XCTAssertThrowsError(try rotation.save(log, in: folder))
    XCTAssertEqual(try Data(contentsOf: current), unrelated)
    let otherDevice = BackupRotation(id: UUID())
    _ = try otherDevice.save(log, in: folder)
    XCTAssertEqual(try Data(contentsOf: current), unrelated)
  }
}
