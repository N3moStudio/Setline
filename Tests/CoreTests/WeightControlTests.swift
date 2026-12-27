import XCTest

@testable import SetlineCore

final class WeightControlTests: XCTestCase {
  func testSteppingFromFractionalInputRetainsTheTypedDigits() throws {
    for (id, separator) in [("en_US", "."), ("fr_FR", ",")] {
      let locale = Locale(identifier: id)
      for unit in SetlineCore.Unit.allCases {
        var set = Entry(reps: 8, rpe: 7.5)
        for text in ["1", "12", "12" + separator, "12" + separator + "2", "12" + separator + "25"] {
          let edit = try XCTUnwrap(WeightDraft(text, locale: locale))
          set.setWeight(edit.value, in: unit)
          XCTAssertEqual(edit.text, text)
        }
        set.stepWeight(by: 2.5, in: unit)
        XCTAssertEqual(unit.display(set.kg), 14.75, accuracy: 1e-10)
        XCTAssertEqual(set.reps, 8)
        XCTAssertEqual(set.rpe, 7.5)
      }
    }
  }

  func testWeightDraftAcceptsPartialEditsButRejectsAmbiguousPastes() {
    let locale = Locale(identifier: "fr_FR")
    XCTAssertEqual(WeightDraft("", locale: locale)?.value, 0)
    XCTAssertEqual(WeightDraft(",", locale: locale)?.value, 0)
    XCTAssertEqual(WeightDraft(",25", locale: locale)?.value, 0.25)
    XCTAssertEqual(WeightDraft("12.00", locale: locale)?.text, "12.00")
    XCTAssertEqual(WeightDraft("١٢٫٢٥", locale: Locale(identifier: "ar_EG"))?.value, 12.25)
    for text in ["-1", "1,000", "1.2,5", "2..5", "3e4", "5 kg", "NaN", "9999999.01"] {
      XCTAssertNil(WeightDraft(text, locale: locale), text)
    }
  }

  func testPoundIncrementsReturnToTrueZero() {
    var set = Entry(reps: 8)
    set.setWeight(92.5, in: .lb)
    for _ in 0..<37 { set.stepWeight(by: -2.5, in: .lb) }
    XCTAssertEqual(set.kg, 0)
    XCTAssertFalse(set.valid(for: .weightReps))
    XCTAssertNil(set.zeroLoad)
  }

  func testLoadsTooSmallToDisplayCannotCompleteWeightedSets() {
    for unit in SetlineCore.Unit.allCases {
      var set = Entry(kg: 2, reps: 8)
      set.setWeight(0.001, in: unit)
      XCTAssertEqual(set.kg, 0)
      XCTAssertFalse(set.valid(for: .weightReps))
      set.setWeight(0.01, in: unit)
      XCTAssertTrue(set.valid(for: .weightReps))
    }
  }

  func testAllDisplayedStepSizesRespectBothUnits() {
    for unit in SetlineCore.Unit.allCases {
      for step in [0.25, 0.5, 1, 1.25, 2.5, 5, 10] {
        var set = Entry(reps: 8, rpe: 7.5, repRange: RepRange(low: 8, high: 12))
        set.setWeight(42.75, in: unit)
        let original = set
        for n in 1...100 {
          set.stepWeight(by: step, in: unit)
          XCTAssertEqual(set.kg, unit.kilos(42.75 + Double(n) * step), accuracy: 1e-10)
        }
        for _ in 1...100 { set.stepWeight(by: -step, in: unit) }
        XCTAssertEqual(original, set)
      }
    }
  }

  func testNoOpPreservesExplicitZeroAndChangesClearIt() {
    var set = Entry(reps: 6, zeroLoad: true)
    set.setWeight(0, in: .lb)
    set.stepWeight(by: -0.25, in: .lb)
    XCTAssertTrue(set.valid(for: .weightReps))
    set.stepWeight(by: 0.25, in: .lb)
    XCTAssertNil(set.zeroLoad)
    set.stepWeight(by: -1, in: .lb)
    XCTAssertEqual(set.kg, 0)
    XCTAssertFalse(set.valid(for: .weightReps))
  }

  func testInvalidEntriesLeavePriorLoadIntactAndSteppingStopsAtLimit() {
    var set = Entry(kg: 42.555)
    let original = set
    for value in [-1.0, .infinity, -.infinity, .nan, 10_000_000] {
      set.setWeight(value, in: .kg)
      XCTAssertEqual(set, original)
    }
    set.setWeight(9_999_998.75, in: .kg)
    set.stepWeight(by: 2.5, in: .kg)
    XCTAssertEqual(set.kg, 9_999_999)
    XCTAssertTrue(set.inRange)
  }
}
