import AVKit
import CoreTransferable
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct FormClip: Identifiable {
  struct Credit: Decodable {
    let id, name, equipment, title, author, license: String
    let source, terms: URL
    let duration: Double
    let notice: String?
    let changes: String
  }

  let movie, poster: URL
  let duration: Double
  let credit: Credit?
  var id: URL { movie }
}

@Observable @MainActor
final class FormLibrary {
  private let directory: URL
  private let bundled: [String: FormClip]
  private var personal: [String: Recording]
  private struct Recording: Codable {
    let token: UUID
    let filename: String
    let duration: Double
  }

  init(directory: URL) {
    self.directory = directory
    personal =
      (try? JSONDecoder().decode(
        [String: Recording].self,
        from: Data(contentsOf: directory.appendingPathComponent("movies.json")))) ?? [:]
    var demos = [String: FormClip]()
    if let url = Bundle.main.url(
      forResource: "index", withExtension: "json", subdirectory: "Studio"),
      let credits = try? JSONDecoder().decode([FormClip.Credit].self, from: Data(contentsOf: url))
    {
      for credit in credits {
        let root = url.deletingLastPathComponent()
        demos[credit.id] = FormClip(
          movie: root.appendingPathComponent(credit.id + ".mp4"),
          poster: root.appendingPathComponent(credit.id + ".jpg"),
          duration: credit.duration, credit: credit)
      }
    }
    bundled = demos
  }

  func clip(for exercise: Exercise) -> FormClip? {
    if let local = personal[exercise.id] {
      let root = directory.appendingPathComponent(local.token.uuidString)
      return FormClip(
        movie: root.appendingPathComponent(local.filename),
        poster: root.appendingPathComponent("frame.jpg"), duration: local.duration, credit: nil)
    }
    // A copied illustration or a renamed movement must never inherit somebody else's demo.
    guard let clip = bundled[exercise.id], clip.credit?.name == exercise.name,
      clip.credit?.equipment == exercise.equipment
    else { return nil }
    return clip
  }

  func importMovie(_ item: PhotosPickerItem, for exerciseID: String) async throws {
    guard let file = try await item.loadTransferable(type: PickedMovie.self) else {
      throw CocoaError(.fileReadCorruptFile)
    }
    defer { try? FileManager.default.removeItem(at: file.url) }
    let (data, duration) = try await file.frame()
    try Task.checkCancellation()
    let entry = Recording(token: UUID(), filename: file.url.lastPathComponent, duration: duration)
    let root = directory.appendingPathComponent(entry.token.uuidString)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    do {
      try FileManager.default.moveItem(
        at: file.url, to: root.appendingPathComponent(entry.filename))
      try data.write(
        to: root.appendingPathComponent("frame.jpg"), options: [.atomic, .completeFileProtection])
      try replace(exerciseID, with: entry)
    } catch {
      try? FileManager.default.removeItem(at: root)
      throw error
    }
  }

  func remove(_ id: String) throws { try replace(id, with: nil) }

  // Publish the new pair only after both files are complete. Keep the previous pair on failure.
  private func replace(_ id: String, with entry: Recording?) throws {
    let old = personal[id]
    var updated = personal
    updated[id] = entry
    try JSONEncoder().encode(updated).write(
      to: directory.appendingPathComponent("movies.json"),
      options: [.atomic, .completeFileProtection])
    personal = updated
    if let old {
      try? FileManager.default.removeItem(
        at: directory.appendingPathComponent(old.token.uuidString))
    }
  }
}

private struct PickedMovie: Transferable {
  let url: URL
  static var transferRepresentation: some TransferRepresentation {
    FileRepresentation(importedContentType: .movie) { received in
      let url = URL.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        .appendingPathExtension(received.file.pathExtension)
      try FileManager.default.copyItem(at: received.file, to: url)
      return Self(url: url)
    }
  }

  func frame() async throws -> (Data, Double) {
    let asset = AVURLAsset(url: url)
    let duration = try await asset.load(.duration).seconds
    guard duration.isFinite, duration > 0, try await asset.load(.isPlayable) else {
      throw CocoaError(.fileReadCorruptFile)
    }
    let generator = AVAssetImageGenerator(asset: asset)
    generator.appliesPreferredTrackTransform = true
    generator.maximumSize = CGSize(width: 1280, height: 1280)
    let target = CMTime(seconds: duration * 0.35, preferredTimescale: 600)
    let frame = try await generator.image(at: target).image
    guard let data = UIImage(cgImage: frame).jpegData(compressionQuality: 0.9) else {
      throw CocoaError(.fileWriteUnknown)
    }
    return (data, duration)
  }
}

struct FormVideo: View {
  @Environment(Store.self) private var store
  @Environment(\.palette) private var palette
  @Environment(\.scenePhase) private var phase
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  let exercise: Exercise
  var active: Bool
  @State private var paused = false
  @State private var showing: FormClip?
  @State private var selection: PhotosPickerItem?
  @State private var loading = false
  @State private var failed = false
  @State private var removing = false

  var body: some View {
    let clip = store.forms.clip(for: exercise)
    VStack(alignment: .leading, spacing: 6) {
      if let clip, let frame = UIImage(contentsOfFile: clip.poster.path) {
        Button {
          showing = clip
        } label: {
          Image(uiImage: frame).resizable().scaledToFit()
            .frame(maxWidth: .infinity, maxHeight: 300)
            .background(.black)
            .overlay {
              if active && !reduceMotion && phase == .active && showing == nil {
                FormLoop(movie: clip.movie, paused: paused)
                  .allowsHitTesting(false).accessibilityHidden(true)
              }
            }
            .overlay(alignment: .bottomLeading) {
              HStack(spacing: 7) {
                Image(systemName: "play.fill")
                Text("Watch form").fontWeight(.semibold)
                Text(clock(Int(clip.duration.rounded()))).monospacedDigit()
              }.font(.subheadline).foregroundStyle(.white)
                .padding(.vertical, 8).padding(.horizontal, 12)
                .background(.black.opacity(0.74), in: Capsule()).padding(10)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18))
        }.buttonStyle(.plain).accessibilityLabel("Watch form for " + exercise.name)
          .accessibilityIdentifier("play-form")
          .overlay(alignment: .topTrailing) {
            if !reduceMotion {
              Button {
                paused.toggle()
              } label: {
                Image(systemName: paused ? "play.fill" : "pause.fill").font(.caption)
                  .foregroundStyle(.white).frame(width: 30, height: 30)
                  .background(.black.opacity(0.7), in: Circle()).frame(width: 48, height: 48)
                  .contentShape(Rectangle())
              }.buttonStyle(.plain).accessibilityLabel(paused ? "Resume preview" : "Pause preview")
            }
          }
      }
      HStack {
        if let credit = clip?.credit {
          Text(credit.author).font(.footnote).foregroundStyle(palette.muted)
          Spacer()
        }
        if loading {
          ProgressView("Preparing video…")
        } else {
          PhotosPicker(selection: $selection, matching: .videos) {
            Label(clip == nil ? "Add Form Video" : "Use My Video", systemImage: "video.badge.plus")
              .frame(minHeight: 44)
          }.accessibilityIdentifier("choose-form")
          if let clip, clip.credit == nil {
            Spacer()
            Button("Remove", role: .destructive) { removing = true }.frame(minHeight: 44)
          }
        }
      }.font(.subheadline)
      if let notice = clip?.credit?.notice {
        Text(notice).font(.caption).foregroundStyle(palette.muted)
      }
    }
    .fullScreenCover(item: $showing) { clip in
      FormPlayback(clip: clip, name: exercise.name)
    }
    .task(id: selection) {
      guard let selection else { return }
      loading = true
      defer {
        loading = false
        self.selection = nil
      }
      do { try await store.forms.importMovie(selection, for: exercise.id) } catch {
        if !Task.isCancelled { failed = true }
      }
    }
    .alert("Remove your video and thumbnail from Setline?", isPresented: $removing) {
      Button("Cancel", role: .cancel) {}
      Button("Remove Video", role: .destructive) {
        do { try store.forms.remove(exercise.id) } catch { failed = true }
      }
    }
    .alert("Couldn’t update the video", isPresented: $failed) {
      Button("OK") {}
    } message: {
      Text("Your previous selection is unchanged. Check storage and try again.")
    }
  }
}

/// The poster remains visible while AVFoundation prepares the first frame.
/// The inactive page and the fullscreen player never share a queue.
private struct FormLoop: UIViewRepresentable {
  let movie: URL
  let paused: Bool
  final class Surface: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    let player = AVQueuePlayer()
    var looper: AVPlayerLooper?
    var url: URL?
    func reset() {
      player.pause()
      looper?.disableLooping()
      looper = nil
      player.removeAllItems()
      url = nil
    }
  }
  func makeUIView(context: Context) -> Surface {
    let view = Surface()
    view.player.isMuted = true
    view.player.preventsDisplaySleepDuringVideoPlayback = false
    (view.layer as? AVPlayerLayer)?.player = view.player
    return view
  }
  func updateUIView(_ view: Surface, context: Context) {
    if view.url != movie {
      view.reset()
      view.url = movie
      view.looper = AVPlayerLooper(player: view.player, templateItem: AVPlayerItem(url: movie))
    }
    if paused { view.player.pause() } else { view.player.play() }
  }
  static func dismantleUIView(_ uiView: Surface, coordinator: ()) { uiView.reset() }
}

private struct FormPlayback: View {
  @Environment(\.dismiss) private var dismiss
  @Environment(\.scenePhase) private var phase
  let clip: FormClip
  let name: String
  @State private var player = AVQueuePlayer()
  @State private var looper: AVPlayerLooper?
  @State private var slow = false
  @State private var credits = false
  @State private var unavailable = false

  var body: some View {
    VStack(spacing: 12) {
      HStack {
        Button {
          dismiss()
        } label: {
          Image(systemName: "xmark").frame(width: 44, height: 44).background(
            .thinMaterial, in: Circle())
        }.accessibilityLabel("Close video").accessibilityIdentifier("close-form")
        Text(name).font(.headline).multilineTextAlignment(.center).frame(maxWidth: .infinity)
        if clip.credit != nil {
          Button {
            player.pause()
            credits = true
          } label: {
            Image(systemName: "info.circle").frame(width: 44, height: 44)
          }.accessibilityLabel("Video credits")
        }
      }.padding(.horizontal)
      if unavailable {
        ContentUnavailableView("Video unavailable", systemImage: "video.slash")
      } else {
        VideoPlayer(player: player).accessibilityLabel(name + " form video")
      }
      HStack(spacing: 8) {
        ForEach([false, true], id: \.self) { half in
          Button {
            slow = half
            player.defaultRate = half ? 0.5 : 1
            player.rate = player.defaultRate
          } label: {
            Text(half ? "0.5×" : "1×").font(.headline).monospacedDigit()
              .frame(width: 76, height: 44).foregroundStyle(
                slow == half ? Color.black : Color.white
              )
              .background(slow == half ? Color.white : Color.white.opacity(0.14), in: Capsule())
          }.accessibilityLabel(half ? "Half speed" : "Normal speed")
            .accessibilityAddTraits(slow == half ? .isSelected : [])
            .accessibilityIdentifier(half ? "form-slow" : "form-normal")
        }
      }.padding(.bottom, 8).disabled(looper == nil)
    }
    .foregroundStyle(.white).background(.black).preferredColorScheme(.dark)
    .task(id: clip.movie) {
      guard looper == nil else { return }
      let asset = AVURLAsset(url: clip.movie)
      guard let duration = try? await asset.load(.duration), duration.isNumeric,
        duration.seconds > 0
      else {
        unavailable = true
        return
      }
      guard !Task.isCancelled else { return }
      player.isMuted = true
      looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(asset: asset))
      if phase == .active { player.play() }
    }
    .onChange(of: phase) { _, value in if value != .active { player.pause() } }
    .onDisappear {
      player.pause()
      looper?.disableLooping()
      player.removeAllItems()
      looper = nil
    }
    .sheet(isPresented: $credits) {
      if let credit = clip.credit {
        NavigationStack {
          List {
            Section {
              Text(credit.title).font(.headline)
              Text(credit.author)
              Link("Original footage", destination: credit.source)
              Link(credit.license, destination: credit.terms)
            } footer: {
              Text(
                credit.changes + " The same terms apply to both."
              )
            }
            if let notice = credit.notice { Text(notice).font(.footnote) }
          }.navigationTitle("Video credits").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { credits = false } }
        }.presentationDetents([.medium, .large])
      }
    }
  }
}
