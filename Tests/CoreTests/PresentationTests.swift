import XCTest

@testable import SetlineCore

final class PresentationTests: XCTestCase {
  func testReferenceColorsAndShape() throws {
    // Values transcribed from N3mo Studio's reference, in the documented role order.
    let expected: [(String, String, Double, String, String)] = [
      (
        "glacier", "system", 20, "255BA4 FFFFFF 3D6594 F2F6FB FFFFFF 17283B 53667D",
        "B5D9FF 10243D ACCCF0 111923 1B2633 EFF5FC A7BACF"
      ),
      (
        "afterhours", "dark", 28, "7142A9 FFFFFF 67528F F4F1FA FFFFFF 252037 665879",
        "D1B4FF 271440 BFB0E4 12101B 211D2F F4EFFF B8ACCB"
      ),
      (
        "porcelain", "light", 13, "323B3F FFFFFF 526777 F6F5F2 FFFFFF 202221 60635D",
        "DBE4E9 20272A B7C7D1 171715 242421 F3F3EB B9BCB0"
      ),
      (
        "ion", "dark", 20, "516700 FFFFFF 53603B F4F7EC FFFFFF 202719 58634C",
        "D7FF4F 182000 BECD98 10170D 20291C F4F8E9 B8C4A6"
      ),
      (
        "ember", "dark", 20, "A74416 FFFFFF 79523E FCF4EE FFFFFF 302019 735A4D",
        "FF9C68 321B0E DDB49D 21150F 33231B FFF2E9 D1B8AA"
      ),
      (
        "bloom", "light", 20, "902755 FFF9FB 75475E F6EEEB FFFAF7 30212B 6C5261",
        "ECA8CC 35152A D7AFC4 21191E 31252C FFF2F8 CDB1BF"
      ),
      (
        "blueprint", "light", 20, "2151C7 FFFFFF 415C8C EDF2FF FFFFFF 132747 526582",
        "A8C4FF 10275C B2C4E6 111B30 202F4A F0F5FF B6C5DF"
      ),
      (
        "titanium", "dark", 20, "475465 FFFFFF 536174 F1F3F6 FFFFFF 222830 5D6877",
        "D4DCE8 202731 BBC8DA 15171B 242830 F2F5FA B6C0CE"
      ),
      (
        "sand", "light", 13, "804A29 FFFFFF 775334 F3EDE1 FFFCF6 362B22 705E4C",
        "EBC3A0 382110 D6C1A7 1D1914 302820 FCF4E6 CBBBA7"
      ),
    ]
    XCTAssertEqual(expected.count, N3moTheme.allCases.count)
    let order: [N3moTheme.Ink] = [.accent, .onAccent, .secondary, .canvas, .surface, .text, .muted]
    for (id, mode, radius, day, night) in expected {
      let theme = try XCTUnwrap(N3moTheme(rawValue: id))
      XCTAssertEqual(theme.appearance, mode)
      XCTAssertEqual(theme.cornerRadius, radius)
      for (isDark, colors) in [(false, day), (true, night)] {
        XCTAssertEqual(
          order.map { String(format: "%06X", theme.hex($0, dark: isDark)) }.joined(separator: " "),
          colors, id)
      }
    }
  }

  func testAllSizePositionsAndAccessibility() {
    XCTAssertEqual(N3moSize.read(500), .ultraCompact)
    XCTAssertEqual(N3moSize.defaultSize, .ultraCompact)
    XCTAssertEqual(
      N3moSize.allCases.map(\.title),
      ["Ultra compact", "Extra compact", "Compact", "Small", "Standard", "Large", "Largest"])
    XCTAssertEqual(N3moSize.allCases.map(\.rawValue), Array(-2...4))
    XCTAssertEqual(N3moSize.allCases.map(\.extraTextSpacing), [0, 2, 4, 2, 0, 0, 0])
    XCTAssertEqual(
      N3moSize.allCases.map { $0.metric(regular: 16, compact: 14, accessibility: false) },
      [12, 13, 14, 16, 16, 16, 16])
    for (step, size) in N3moSize.allCases.enumerated() {
      for i in 0...6 {
        XCTAssertEqual(size.category(i, accessibility: false), max(0, min(6, i + step - 5)))
        XCTAssertEqual(size.category(i, accessibility: true), i)
      }
      XCTAssertEqual(size.category(8, accessibility: true), 8)
      XCTAssertEqual(size.metric(regular: 16, compact: 14, accessibility: true), 16)
      XCTAssertEqual(size.adjusted(by: 1), N3moSize(rawValue: size.rawValue + 1))
      XCTAssertEqual(size.adjusted(by: -1), N3moSize(rawValue: size.rawValue - 1))
      XCTAssertNil(size.adjusted(by: 2))
    }
  }

  func testPushPositionsAndQueuedTaps() {
    XCTAssertEqual(N3moPageMotion.seconds, 0.34)
    XCTAssertEqual(N3moPageMotion.otherSeconds, 0.18)
    for width: CGFloat in [320, 390, 440, 768] {
      for index in 0..<4 {
        XCTAssertEqual(N3moPageMotion.offset(index: index, current: index, width: width), 0)
        for step in [-1, 1] {
          let next = index + step
          XCTAssertEqual(
            N3moPageMotion.offset(index: next, current: index, width: width), width * CGFloat(step))
          XCTAssertNil(N3moPageMotion.destination(from: index, by: step, count: 4, moving: true))
          XCTAssertEqual(
            N3moPageMotion.destination(from: index, by: step, count: 4, moving: false),
            (0..<4).contains(next) ? next : nil)
        }
      }
    }
    XCTAssertNil(N3moPageMotion.destination(from: 1, by: 2, count: 4, moving: false))
  }
}

extension PresentationTests {
  func testBackSwipeRequiresAnIntentionalHorizontalGesture() {
    func accepts(_ x: CGFloat, _ y: CGFloat, projected: CGFloat = 0) -> Bool {
      N3moPageMotion.completesBack(
        CGSize(width: x, height: y), predicted: CGSize(width: projected, height: 0), width: 390)
    }
    XCTAssertTrue(accepts(155, 18))
    XCTAssertTrue(accepts(53, -4, projected: 240))
    XCTAssertFalse(accepts(-165, 0))
    XCTAssertFalse(accepts(28, 5, projected: 255))
    XCTAssertFalse(accepts(52, 2))
    XCTAssertFalse(accepts(124, 289, projected: 330))
    XCTAssertFalse(accepts(110, 105))
    XCTAssertEqual(N3moPageMotion.backDistance(CGSize(width: 440, height: 2), width: 390), 390)
    XCTAssertNil(N3moPageMotion.destination(from: 0, by: -1, count: 4, moving: false))
  }

  func testPortraitCoversTheCircleAndScalesToSavedPixels() throws {
    for size in [
      CGSize(width: 400, height: 300), CGSize(width: 360, height: 800),
      CGSize(width: 550, height: 550),
    ] {
      for zoom: CGFloat in [-3, 1, 1.3, 3, 7] {
        for shift: CGFloat in [-100, -0.21, 0, 0.5, 100] {
          let edit = AvatarCrop().adjusted(
            for: size, zoom: zoom, pan: CGSize(width: shift, height: -shift))
          XCTAssertTrue(AvatarCrop.range.contains(edit.zoom))
          let preview = edit.rect(for: size, side: 280)
          let saved = edit.rect(for: size, side: 512)
          XCTAssertLessThanOrEqual(saved.minX, 0.001)
          XCTAssertLessThanOrEqual(saved.minY, 0.001)
          XCTAssertGreaterThanOrEqual(saved.maxX, 511.999)
          XCTAssertGreaterThanOrEqual(saved.maxY, 511.999)
          XCTAssertEqual(preview.width / preview.height, size.width / size.height, accuracy: 0.001)
          XCTAssertEqual(saved.midX, preview.midX * 512 / 280, accuracy: 0.001)
          XCTAssertEqual(saved.midY, preview.midY * 512 / 280, accuracy: 0.001)
          let roundTrip = try PropertyListDecoder().decode(
            AvatarCrop.self, from: PropertyListEncoder().encode(edit))
          XCTAssertEqual(roundTrip, edit)
        }
      }
    }
  }

  func testPanZoomAndDeviceLocalPhotoReference() throws {
    let size = CGSize(width: 400, height: 400)
    let moved = AvatarCrop().adjusted(for: size, zoom: 2, pan: CGSize(width: 0.2, height: -0.1))
    let rect = moved.rect(for: size, side: 300)
    XCTAssertEqual(rect.midX, 210, accuracy: 0.01)
    XCTAssertEqual(rect.midY, 120, accuracy: 0.01)
    XCTAssertEqual(moved.adjusted(for: size, zoom: 1), AvatarCrop())
    var log = Journal()
    log.profilePhotoID = UUID()
    let recovered = try JSONDecoder().decode(Journal.self, from: JSONEncoder().encode(log))
    XCTAssertEqual(recovered.profilePhotoID, log.profilePhotoID)
    let backup = try JournalBackup.read(JournalBackup(log).encoded())
    XCTAssertNil(backup.journal.profilePhotoID)
    XCTAssertEqual(backup.restoring(over: log).profilePhotoID, log.profilePhotoID)
    XCTAssertNil(backup.restoring(over: Journal()).profilePhotoID)
  }
}
