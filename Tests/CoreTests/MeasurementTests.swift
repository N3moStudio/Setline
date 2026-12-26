import XCTest

@testable import SetlineCore

final class MeasurementTests: XCTestCase {
  private let date = Date(timeIntervalSince1970: 1_757_313_000)

  func testBatchUsesOneDateAndOnlyRecordsTypedFields() throws {
    let options = TrainingOptions()
    let photoID = UUID()
    let fields = [
      "Waist": "25.5", "Chest": "", "Hips": "  ", "Body Fat %": "18,5", "Lean Body Mass": "110",
      "Body Weight": "135", "Right Bicep": "12", "Right Forearm": "10.25",
    ]
    let results = try Measurement.batch(fields, when: date, settings: Settings(), photoID: photoID)
    XCTAssertEqual(
      results.map(\.kind),
      [
        "Body Weight", "Waist", "Body Fat %", "Lean Body Mass", "Right Bicep", "Right Forearm",
      ])
    XCTAssertTrue(results.allSatisfy { $0.when == date && $0.progressPhotoID == photoID })
    XCTAssertEqual(Set(results.map(\.id)).count, results.count)
    XCTAssertEqual(results[0].value, Unit.lb.kilos(135), accuracy: 0.001)
    XCTAssertEqual(results[1].value, 25.5 * 2.54, accuracy: 0.001)
    XCTAssertEqual(results[2].value, 18.5)
    XCTAssertEqual(results[3].value, Unit.lb.kilos(110), accuracy: 0.001)
    XCTAssertEqual(options.measurementUnit("Lean Body Mass", weight: .kg), "kg")
    XCTAssertEqual(options.displayed(results[3], weight: .lb), 110, accuracy: 0.001)
    XCTAssertEqual(options.displayed(results[5], weight: .kg), 10.25, accuracy: 0.001)
  }

  func testAllSeventeenFieldsAndLegacyKindsRemainSeparate() throws {
    let names = Set(Measurement.kinds)
    XCTAssertEqual(names.count, 17)
    var settings = Settings(unit: .kg)
    settings.options.inches = false
    let all = names.union(["Left Arm", "Right Arm", "Custom"])
    let rows = try Measurement.batch(
      Dictionary(uniqueKeysWithValues: all.map { ($0, "22") }), when: date, settings: settings)
    XCTAssertEqual(rows.count, 20)
    XCTAssertEqual(Set(rows.map(\.kind)), all)
    XCTAssertTrue(rows.allSatisfy { $0.value == 22 })
    let data = try JSONEncoder().encode(rows)
    XCTAssertEqual(try JSONDecoder().decode([SetlineCore.Measurement].self, from: data), rows)
  }

  func testBlankPhotoOnlyAndPartlyInvalidBatchesFailAsAWhole() {
    XCTAssertThrowsError(
      try Measurement.batch(["Waist": "  "], when: date, settings: Settings(), photoID: UUID())
    ) { XCTAssertEqual($0 as? SetlineCore.Measurement.InputError, .empty) }
    for invalid in ["-1", "0", "1.2.3", "1e3", "abc", "NaN", "100.1"] {
      XCTAssertThrowsError(
        try Measurement.batch(
          ["Waist": "25", "Body Fat %": invalid], when: date, settings: Settings())
      ) { XCTAssertEqual($0 as? SetlineCore.Measurement.InputError, .invalid("Body Fat %")) }
    }
  }

  func testRangeIsCalendarBasedAndNeverDropsHistory() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
    let recent = Measurement(when: date, kind: "Waist", value: 60)
    let rows =
      try [-13, -9, -4, -3, 0, 1].map { month in
        Measurement(
          when: try XCTUnwrap(calendar.date(byAdding: .month, value: month, to: date)),
          kind: "Body Weight", value: 100 + Double(month))
      } + [recent]
    func values(_ range: GraphRange) -> [Double] {
      Measurement.trend(
        rows.reversed(), kind: "Body Weight", range: range, now: date,
        calendar: calendar
      ).map(\.value)
    }
    XCTAssertEqual(values(.quarter), [97, 100])
    XCTAssertEqual(values(.year), [91, 96, 97, 100])
    XCTAssertEqual(values(.all), [87, 91, 96, 97, 100])
    XCTAssertEqual(rows.count, 7)
  }

  func testProgressPictureOnlyRelinksToExistingLocalData() throws {
    let photoID = UUID()
    let batch = try Measurement.batch(
      ["Body Weight": "145", "Chest": "38"],
      when: date, settings: Settings(), photoID: photoID)
    let local = Journal(measurements: batch, photos: [photoID.uuidString + ".jpg"])
    let data = try JournalBackup(local).encoded()
    XCTAssertFalse(String(decoding: data, as: UTF8.self).contains(photoID.uuidString))
    let backup = try JournalBackup.read(data)
    XCTAssertEqual(backup.restoring(over: local).measurements, local.measurements)
    let migrated = backup.restoring(over: Journal())
    XCTAssertTrue(migrated.photos.isEmpty)
    XCTAssertTrue(migrated.measurements.allSatisfy { $0.progressPhotoID == nil })
    XCTAssertFalse(Journal(measurements: batch).validForRestore)
    let invalid = Journal(measurements: [Measurement(kind: "Waist", value: -45)])
    XCTAssertThrowsError(try JournalBackup.read(JournalBackup(invalid).encoded()))
  }
}
