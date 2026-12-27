import AVKit
import CoreTransferable
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct FormClip: Identifiable {
  struct Credit: Decodable {
    let id, name, equipment: String
    let metric: Metric
    let duration: Double
    let rate: Int32
    let frames: Int
  }

  let movie, poster: URL
  let duration: Double
  let credit: Credit?
  var id: URL { movie }
}

@Observable @MainActor
final class FormLibrary {
  private let directory: URL
  private var bundled: [String: FormClip]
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

  // A previously created exercise can be linked to an identical library row
  // under a journal-specific ID. Keep using the original resource URLs.
  func link(_ collection: ExerciseCollection) {
    for (id, row) in collection.byID where row.id != id {
      bundled[id] = bundled[row.id]
    }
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
      clip.credit?.equipment == exercise.equipment, clip.credit?.metric == exercise.metric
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
            .background(clip.credit == nil ? Color.black : Color(white: 0.966))
            .overlay {
              if active && !reduceMotion && phase == .active && showing == nil {
                FormLoop(movie: clip.movie, paused: paused)
                  .allowsHitTesting(false).accessibilityHidden(true)
              }
            }
            .overlay(alignment: .bottomLeading) {
              Image(systemName: "arrow.up.left.and.arrow.down.right").font(.caption.bold())
                .foregroundStyle(.white).frame(width: 30, height: 30)
                .background(.black.opacity(0.68), in: Circle()).padding(9)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18))
        }.buttonStyle(.plain).accessibilityLabel("Watch form for " + store.libraryName(exercise))
          .accessibilityHint("Opens full screen with playback speed and frame controls.")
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
      if clip?.credit == nil {
        HStack {
          if loading {
            ProgressView("Preparing video…")
          } else {
            PhotosPicker(selection: $selection, matching: .videos) {
              Label(
                clip == nil ? "Add Form Video" : "Use My Video", systemImage: "video.badge.plus"
              )
              .frame(minHeight: 44)
            }.accessibilityIdentifier("choose-form")
            if let clip, clip.credit == nil {
              Spacer()
              Button("Remove", role: .destructive) { removing = true }.frame(minHeight: 44)
            }
          }
        }.font(.subheadline)
      }
    }
    .fullScreenCover(item: $showing) { clip in
      FormPlayback(clip: clip, name: store.libraryName(exercise))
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

/// A plain player layer keeps the system transport from covering the illustration
/// or changing playback speed independently of the controls below it.
private struct FormCanvas: UIViewRepresentable {
  let player: AVQueuePlayer

  final class Surface: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
  }

  func makeUIView(context: Context) -> Surface {
    let surface = Surface()
    (surface.layer as? AVPlayerLayer)?.player = player
    return surface
  }

  func updateUIView(_ uiView: Surface, context: Context) {}

  static func dismantleUIView(_ uiView: Surface, coordinator: ()) {
    (uiView.layer as? AVPlayerLayer)?.player = nil
  }
}

@MainActor @Observable
private final class FormTransport {
  let player = AVQueuePlayer()
  private(set) var ready = false
  private(set) var unavailable = false
  private(set) var playing = false
  private(set) var slow = false
  private(set) var position = 0.0
  private(set) var lastPosition = 1.0
  @ObservationIgnored private var scale: CMTimeScale = 600
  @ObservationIgnored private var looper: AVPlayerLooper?
  @ObservationIgnored private var observations = [NSKeyValueObservation]()
  @ObservationIgnored private var timeObserver: Any?
  @ObservationIgnored private var seekTask: Task<Void, Never>?

  func load(_ clip: FormClip) async {
    let asset = AVURLAsset(url: clip.movie)
    do {
      let duration = try await asset.load(.duration)
      guard duration.isNumeric, duration.seconds > 0, try await asset.load(.isPlayable) else {
        throw CocoaError(.fileReadCorruptFile)
      }
      try Task.checkCancellation()
      // The last frame begins one tick before the loop boundary. Personal
      // clips can have variable frame rates, so seek by media time instead.
      scale = clip.credit?.rate ?? 600
      let count = clip.credit.map { Double($0.frames) } ?? ceil(duration.seconds * Double(scale))
      lastPosition = max(0, count - 1)
      player.isMuted = true
      let loop = AVPlayerLooper(player: player, templateItem: AVPlayerItem(asset: asset))
      looper = loop
      observations = [
        loop.observe(\.status, options: [.initial, .new]) { [weak self] _, _ in
          Task { @MainActor in self?.checkStatus() }
        },
        player.observe(\.status, options: [.initial, .new]) { [weak self] _, _ in
          Task { @MainActor in self?.checkStatus() }
        },
      ]
      timeObserver = player.addPeriodicTimeObserver(
        forInterval: CMTime(value: 1, timescale: 24), queue: .main
      ) { [weak self] time in
        MainActor.assumeIsolated {
          guard let self, self.playing, self.seekTask == nil, time.isNumeric else { return }
          self.position = min(self.lastPosition, max(0, time.seconds * Double(self.scale)))
        }
      }
    } catch {
      if !Task.isCancelled { unavailable = true }
    }
  }

  private func checkStatus() {
    guard let looper else { return }
    if looper.status == .failed || player.status == .failed {
      stop()
      unavailable = true
    } else if !ready, looper.status == .ready, player.status == .readyToPlay {
      ready = true
    }
  }

  func play() {
    guard ready else { return }
    playing = true
    if seekTask == nil { player.play() }
  }

  func pause() {
    playing = false
    player.pause()
  }

  func speed(half: Bool) {
    slow = half
    player.defaultRate = half ? 0.5 : 1
    if playing && seekTask == nil { player.play() }
  }

  func seek(_ newValue: Double) {
    guard ready, newValue.isFinite else { return }
    pause()
    position = min(lastPosition, max(0, newValue.rounded()))
    // Keep one precise seek in flight. A faster drag replaces only the next
    // destination, leaving the decoder time to actually display frames.
    guard seekTask == nil else { return }
    seekTask = Task { [weak self] in
      guard let self else { return }
      while !Task.isCancelled {
        let target = position
        let time = CMTime(value: CMTimeValue(target), timescale: scale)
        let finished = await player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
        guard !Task.isCancelled else { return }
        if position == target {
          if !finished, player.currentTime().isNumeric {
            position = min(lastPosition, max(0, player.currentTime().seconds * Double(scale)))
          }
          break
        }
      }
      guard !Task.isCancelled else { return }
      seekTask = nil
      if playing { player.play() }
    }
  }

  func stop() {
    pause()
    observations.removeAll()
    if let timeObserver { player.removeTimeObserver(timeObserver) }
    timeObserver = nil
    seekTask?.cancel()
    seekTask = nil
    player.currentItem?.cancelPendingSeeks()
    looper?.disableLooping()
    looper = nil
    player.removeAllItems()
    ready = false
    position = 0
  }
}

@MainActor
private struct FormPlayback: View {
  @Environment(\.dismiss) private var dismiss
  @Environment(\.scenePhase) private var phase
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  let clip: FormClip
  let name: String
  @State private var transport = FormTransport()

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
        Color.clear.frame(width: 44, height: 44).accessibilityHidden(true)
      }.padding(.horizontal)
      if transport.unavailable {
        ContentUnavailableView("Video unavailable", systemImage: "video.slash")
      } else {
        FormCanvas(player: transport.player)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .accessibilityHidden(true)
          .overlay {
            if !transport.ready { ProgressView().accessibilityLabel("Loading video") }
          }
        controls
          .padding(.horizontal, 20).padding(.bottom, 8)
          .disabled(!transport.ready || phase != .active)
      }
    }
    .foregroundStyle(.white).background(.black).preferredColorScheme(.dark)
    .task(id: clip.movie) { await transport.load(clip) }
    .onChange(of: transport.ready) { _, ready in
      if ready && phase == .active && !reduceMotion { transport.play() }
    }
    .onChange(of: phase) { _, value in if value != .active { transport.pause() } }
    .onChange(of: reduceMotion) { _, value in if value { transport.pause() } }
    .onDisappear { transport.stop() }
  }

  private var controls: some View {
    VStack(spacing: 8) {
      FormScrubber(transport: transport, clip: clip)
      HStack(spacing: 8) {
        Button {
          if transport.playing { transport.pause() } else { transport.play() }
        } label: {
          Image(systemName: transport.playing ? "pause.fill" : "play.fill")
            .font(.title3).frame(width: 44, height: 44)
        }
        .accessibilityLabel(transport.playing ? "Pause" : "Play")
        .accessibilityIdentifier("form-toggle")
        Spacer(minLength: 4)
        ForEach([false, true], id: \.self) { half in
          Button {
            transport.speed(half: half)
          } label: {
            Text(half ? "0.5×" : "1×").font(.headline).monospacedDigit()
              .frame(minWidth: 70, minHeight: 44).foregroundStyle(
                transport.slow == half ? Color.black : Color.white
              )
              .background(
                transport.slow == half ? Color.white : Color.white.opacity(0.14), in: Capsule())
          }.accessibilityLabel(half ? "Half speed" : "Normal speed")
            .accessibilityAddTraits(transport.slow == half ? .isSelected : [])
            .accessibilityIdentifier(half ? "form-slow" : "form-normal")
        }
      }
    }
  }
}

// Keep playback ticks local to the slider. Rounding occurs in seek(_:) so
// dragging through a long clip never produces thousands of discrete ticks.
private struct FormScrubber: View {
  let transport: FormTransport
  let clip: FormClip

  var body: some View {
    Slider(
      value: Binding(get: { transport.position }, set: { transport.seek($0) }),
      in: 0...max(1, transport.lastPosition),
      onEditingChanged: { editing in if editing { transport.pause() } }
    )
    .tint(.white)
    .disabled(transport.lastPosition == 0)
    .accessibilityLabel("Playback position")
    .accessibilityValue(positionLabel)
    .accessibilityIdentifier("form-scrubber")
    .accessibilityAdjustableAction { change in
      let increment = clip.credit == nil ? 600.0 : 1.0
      switch change {
      case .increment: transport.seek(transport.position.rounded(.down) + increment)
      case .decrement: transport.seek(transport.position.rounded(.down) - increment)
      @unknown default: break
      }
    }
  }

  private var positionLabel: String {
    if let credit = clip.credit {
      return "Frame \(Int(transport.position) + 1) of \(credit.frames)"
    }
    return clock(Int(transport.position / 600)) + " of " + clock(Int(clip.duration.rounded(.up)))
  }
}
