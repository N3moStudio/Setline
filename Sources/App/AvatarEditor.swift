import ImageIO
import SwiftUI

/// Only the prepared portrait is shown in Profile. Keep the source for later adjustments.
struct AvatarPhoto: Codable {
  let source: Data
  let crop: AvatarCrop
  let portrait: Data

  static func read(in directory: URL, id: UUID?) -> Self? {
    if let id {
      let url = directory.appendingPathComponent(filename(id))
      guard let data = try? Data(contentsOf: url) else { return nil }
      return try? PropertyListDecoder().decode(Self.self, from: data)
    }
    guard let jpeg = try? Data(contentsOf: directory.appendingPathComponent("avatar.jpg"))
    else { return nil }
    return Self(source: jpeg, crop: AvatarCrop(), portrait: jpeg)
  }

  static func filename(_ id: UUID) -> String { "portrait-\(id.uuidString).plist" }

  // Decode at a bounded size and apply EXIF orientation before calculating a crop.
  static func prepare(_ data: Data) async -> Data? {
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: 2048,
    ]
    guard let source = CGImageSourceCreateWithData(data as CFData, nil),
      let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    else { return nil }
    return UIImage(cgImage: image).jpegData(compressionQuality: 0.94)
  }
}

extension Store {
  func saveProfile(_ journal: Journal, photo: AvatarPhoto?, changed: Bool) throws {
    guard changed else { return try replaceJournal(journal) }
    let previous = log.profilePhotoID.map { file(AvatarPhoto.filename($0)) } ?? file("avatar.jpg")
    var next = journal
    next.profilePhotoID = photo.map { _ in UUID() }
    let target = next.profilePhotoID.map { file(AvatarPhoto.filename($0)) }
    if let photo, let target {
      let encoder = PropertyListEncoder()
      encoder.outputFormat = .binary
      try encoder.encode(photo).write(to: target, options: [.atomic, .completeFileProtection])
    }
    do {
      try replaceJournal(next)
    } catch {
      if let target { try? FileManager.default.removeItem(at: target) }
      throw error
    }
    avatar = photo
    try? FileManager.default.removeItem(at: previous)
  }
}

struct AvatarDraft: Identifiable {
  let id = UUID()
  let data: Data
  let image: UIImage
  let crop: AvatarCrop

  init?(_ data: Data, crop: AvatarCrop = AvatarCrop()) {
    guard let image = UIImage(data: data), image.size.width > 0, image.size.height > 0
    else { return nil }
    self.data = data
    self.image = image
    self.crop = crop.adjusted(for: image.size, zoom: crop.zoom)
  }
}

struct AvatarEditor: View {
  @Environment(\.dismiss) private var dismiss
  @Environment(\.palette) private var palette
  let draft: AvatarDraft
  let apply: (AvatarPhoto) -> Void
  @State private var crop: AvatarCrop
  @GestureState private var live: AvatarCrop?
  @State private var failed = false

  init(draft: AvatarDraft, apply: @escaping (AvatarPhoto) -> Void) {
    self.draft = draft
    self.apply = apply
    _crop = State(initialValue: draft.crop)
  }

  private var size: CGSize { draft.image.size }

  var body: some View {
    NavigationStack {
      VStack(spacing: 16) {
        GeometryReader { proxy in
          let side = max(1, min(proxy.size.width, proxy.size.height, 440))
          let rect = (live ?? crop).rect(for: size, side: side)
          ZStack {
            Image(uiImage: draft.image).resizable()
              .frame(width: rect.width, height: rect.height)
              .position(x: rect.midX, y: rect.midY)
          }
          .frame(width: side, height: side)
          .clipShape(Circle())
          .overlay(Circle().strokeBorder(palette.text.opacity(0.32), lineWidth: 1))
          .contentShape(Circle())
          .gesture(adjustment(side: side))
          .accessibilityElement(children: .ignore)
          .accessibilityLabel("Photo position")
          .accessibilityIdentifier("avatar-preview")
          .accessibilityAction(named: "Move left") { nudge(-0.08, 0) }
          .accessibilityAction(named: "Move right") { nudge(0.08, 0) }
          .accessibilityAction(named: "Move up") { nudge(0, -0.08) }
          .accessibilityAction(named: "Move down") { nudge(0, 0.08) }
          .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        Text("Pinch to zoom and drag to reposition.").font(.subheadline)
          .foregroundStyle(palette.muted).multilineTextAlignment(.center)
        HStack(spacing: 14) {
          Image(systemName: "minus.magnifyingglass").accessibilityHidden(true)
          Slider(
            value: Binding(
              get: { (live ?? crop).zoom },
              set: { crop = crop.adjusted(for: size, zoom: $0) }),
            in: AvatarCrop.range
          ).accessibilityLabel("Photo zoom").accessibilityIdentifier("avatar-zoom")
          Image(systemName: "plus.magnifyingglass").accessibilityHidden(true)
        }.frame(maxWidth: 400)
        Button("Reset") { crop = AvatarCrop() }.frame(minHeight: 44)
          .disabled(crop == AvatarCrop()).accessibilityIdentifier("avatar-reset")
      }
      .padding(22).pageSurface().navigationTitle("Adjust Photo")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
        ToolbarItem(placement: .confirmationAction) {
          Button("Done", action: finish).accessibilityIdentifier("avatar-done")
        }
      }
      .alert("Couldn’t prepare this photo", isPresented: $failed) { Button("OK") {} }
    }
  }

  private func nudge(_ x: CGFloat, _ y: CGFloat) {
    crop = crop.adjusted(for: size, zoom: crop.zoom, pan: CGSize(width: x, height: y))
  }

  private func adjustment(side: CGFloat) -> some Gesture {
    MagnifyGesture().simultaneously(with: DragGesture(coordinateSpace: .global))
      .updating($live) { value, state, _ in
        state = adjusted(value.first?.magnification, value.second?.translation, side)
      }
      .onEnded { value in
        crop = adjusted(value.first?.magnification, value.second?.translation, side)
      }
  }

  private func adjusted(_ scale: CGFloat?, _ shift: CGSize?, _ side: CGFloat) -> AvatarCrop {
    let pan = shift ?? .zero
    return crop.adjusted(
      for: size, zoom: crop.zoom * (scale ?? 1),
      pan: CGSize(width: pan.width / side, height: pan.height / side))
  }

  private func finish() {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let renderer = UIGraphicsImageRenderer(size: CGSize(width: 512, height: 512), format: format)
    let portrait = renderer.image { _ in draft.image.draw(in: crop.rect(for: size, side: 512)) }
    guard let data = portrait.jpegData(compressionQuality: 0.92) else {
      failed = true
      return
    }
    apply(AvatarPhoto(source: draft.data, crop: crop, portrait: data))
    dismiss()
  }
}
