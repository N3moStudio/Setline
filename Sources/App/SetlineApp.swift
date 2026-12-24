import SwiftUI

@main
struct SetlineApp: App {
  @State private var store = Store()
  private var defaults: UserDefaults {
    #if DEBUG
      if let key = ProcessInfo.processInfo.environment["SETLINE_TEST_JOURNAL"],
        UUID(uuidString: key) != nil
      {
        return UserDefaults(suiteName: "UITests-" + key) ?? .standard
      }
    #endif
    return .standard
  }
  var body: some Scene {
    WindowGroup {
      AppearanceHost().environment(store).defaultAppStorage(defaults)
    }
  }
}

enum AppTab { case home, routines, profile }
struct Root: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @Environment(\.accessibilityReduceMotion) var reduceMotion
  @State private var tab = AppTab.home
  @State private var resume = false
  @State private var discard = false

  var body: some View {
    let tabs = TabView(selection: $tab) {
      NavigationStack { WorkoutHome() }.tabItem { Label("Home", systemImage: "house.fill") }.tag(
        AppTab.home)
      NavigationStack { RoutineHome() }.tabItem { Label("Routines", systemImage: "dumbbell.fill") }
        .tag(AppTab.routines)
      NavigationStack { ProfileHome() }.tabItem { Label("Profile", systemImage: "person.fill") }
        .tag(AppTab.profile)
    }
    ZStack {
      if store.log.profileName == nil {
        ProfileEditor(onboarding: true).transition(.opacity)
      } else {
        #if compiler(>=6.2.1)
          if #available(iOS 26.1, *) {
            tabs.tabViewBottomAccessory(isEnabled: store.log.current != nil) { accessory }
          } else if #available(iOS 26, *) {
            tabs.tabViewBottomAccessory { accessory }
          } else {
            legacy(tabs)
          }
        #else
          legacy(tabs)
        #endif
      }
    }.animation(
      reduceMotion ? nil : .easeOut(duration: N3moPageMotion.otherSeconds),
      value: store.log.profileName == nil
    )
    .sheet(isPresented: $resume) { WorkoutSheet() }
    .confirmationDialog(
      "Discard this workout and all its sets?", isPresented: $discard, titleVisibility: .visible
    ) {
      Button("Discard Workout", role: .destructive) {
        store.log.current = nil
        store.log.restUntil = nil
      }
    }
    .task(id: store.log.alerts) { await Alerts.update(store.log.alerts) }
    .alert(
      "Setline",
      isPresented: Binding(get: { store.message != nil }, set: { if !$0 { store.message = nil } })
    ) {
      Button("OK") { store.message = nil }
    } message: {
      Text(store.message ?? "")
    }
  }
  private func legacy(_ tabs: some View) -> some View {
    tabs.overlay(alignment: .bottom) {
      if store.log.current != nil {
        accessory.background(.regularMaterial, in: Capsule()).padding(.horizontal, 12).padding(
          .bottom, 54)
      }
    }
  }
  @ViewBuilder private var accessory: some View {
    if let workout = store.log.current {
      HStack(spacing: 12) {
        Button {
          resume = true
        } label: {
          HStack {
            Image(systemName: "chevron.up.circle.fill").font(.title2)
            VStack(alignment: .leading, spacing: 2) {
              HStack(spacing: 6) {
                Circle().fill(.green).frame(width: 7, height: 7)
                Text(workout.name).font(.subheadline.bold()).lineLimit(1)
              }
              Text(workout.blocks.last?.exercise.name ?? "Add an exercise").lineLimit(1)
                .font(.caption).foregroundStyle(palette.muted)
            }
            Spacer(minLength: 2)
            TimelineView(.periodic(from: .now, by: 1)) { time in
              if let until = store.log.restUntil, until > time.date {
                Text("Rest " + clock(Int(ceil(until.timeIntervalSince(time.date)))))
                  .foregroundStyle(palette.accent)
              } else {
                Text(clock(max(0, Int(time.date.timeIntervalSince(workout.start)))))
              }
            }.font(.subheadline.monospacedDigit())
          }.contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("resume-workout")
        Button("Discard", systemImage: "trash", role: .destructive) { discard = true }.labelStyle(
          .iconOnly)
      }.padding(.horizontal, 16).frame(minHeight: 48)
    }
  }
}

@MainActor @Observable
final class Store {
  var message: String?
  var avatar: AvatarPhoto?
  private(set) var base = [Exercise]()
  let directory: URL
  let forms: FormLibrary
  private var canSave: Bool
  var log = Journal() {
    didSet {
      guard canSave else { return }
      do {
        try persist(log)
      } catch { message = "Could not save changes. " + error.localizedDescription }
    }
  }
  private func persist(_ value: Journal) throws {
    try JSONEncoder().encode(value).write(
      to: directory.appendingPathComponent("journal.json"),
      options: [.atomic, .completeFileProtection])
  }
  func restore(_ backup: JournalBackup) throws {
    guard canSave else { throw CocoaError(.fileWriteNoPermission) }
    var restored = backup.restoring(over: log)
    restored.installExamplesIfNeeded(base)
    try replaceJournal(restored)
  }
  func replaceJournal(_ restored: Journal) throws {
    guard canSave else { throw CocoaError(.fileWriteNoPermission) }
    try persist(restored)
    canSave = false
    log = restored
    canSave = true
  }
  init(preview: Bool = false) {
    var folder = "Setline"
    #if DEBUG
      if let name = ProcessInfo.processInfo.environment["SETLINE_TEST_JOURNAL"],
        let id = UUID(uuidString: name)
      {
        folder = "UITests-" + id.uuidString
      }
    #endif
    directory = URL.applicationSupportDirectory.appendingPathComponent(folder, isDirectory: true)
    forms = FormLibrary(
      directory: directory.appendingPathComponent("FormVideos", isDirectory: true))
    canSave = !preview
    do {
      guard let url = Bundle.main.url(forResource: "catalog", withExtension: "json") else {
        throw CocoaError(.fileNoSuchFile)
      }
      base = try JSONDecoder().decode([Exercise].self, from: Data(contentsOf: url))
      guard !preview else {
        log.installExamplesIfNeeded(base)
        log.profileName = "Alex"
        return
      }
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      let file = directory.appendingPathComponent("journal.json")
      if FileManager.default.fileExists(atPath: file.path) {
        log = try JSONDecoder().decode(Journal.self, from: Data(contentsOf: file))
      }
      log.installExamplesIfNeeded(base)
      avatar = AvatarPhoto.read(in: directory, id: log.profilePhotoID)
      #if DEBUG
        if folder.hasPrefix("UITests-"),
          ProcessInfo.processInfo.environment["SETLINE_ONBOARD"] == nil
        {
          log.profileName = "Alex"
          if ProcessInfo.processInfo.environment["SETLINE_TEST_PHOTO"] == "1",
            log.profilePhotoID == nil, avatar == nil,
            let sample = Bundle.main.url(
              forResource: "flat-barbell-bench-press", withExtension: "jpg", subdirectory: "Studio"),
            let jpeg = try? Data(contentsOf: sample)
          {
            avatar = AvatarPhoto(source: jpeg, crop: AvatarCrop(), portrait: jpeg)
          }
          if let csv = ProcessInfo.processInfo.environment["SETLINE_TEST_IMPORT"],
            log.history.isEmpty
          {
            let pack = try SetlinePack.read(Data(csv.utf8), library: base)
            let plan = try ImportPlan(pack, into: log, catalog: base)
            log = plan.applying(to: log)
          }
        }
      #endif
    } catch {
      canSave = false
      message =
        "Could not open your library. Saving has been disabled to protect existing data. "
        + error.localizedDescription
    }
  }
  private let thumbnails = NSCache<NSUUID, UIImage>()
  private func photoFile(_ id: UUID) -> URL { file("exercise-" + id.uuidString + ".jpg") }

  func exercisePhoto(_ exercise: Exercise) -> UIImage? {
    guard let id = log.exercisePhotos?[exercise.id] else { return nil }
    if let cached = thumbnails.object(forKey: id as NSUUID) { return cached }
    guard let image = UIImage(contentsOfFile: photoFile(id).path) else { return nil }
    thumbnails.countLimit = 24
    thumbnails.setObject(image, forKey: id as NSUUID)
    return image
  }

  // Commit the photo and exercise together. Closing the editor changes neither.
  func saveExercise(_ item: Exercise, photo: Data?, changed: Bool) throws {
    var updated = log
    updated.saveExercise(item)
    guard changed else { return try replaceJournal(updated) }
    let old = log.exercisePhotos?[item.id]
    let new = photo.map { _ in UUID() }
    var ids = updated.exercisePhotos ?? [:]
    ids[item.id] = new
    updated.exercisePhotos = ids.isEmpty ? nil : ids
    if let new, let photo {
      try photo.write(to: photoFile(new), options: [.atomic, .completeFileProtection])
    }
    do {
      try replaceJournal(updated)
    } catch {
      if let new { try? FileManager.default.removeItem(at: photoFile(new)) }
      throw error
    }
    if let old {
      try? FileManager.default.removeItem(at: photoFile(old))
      thumbnails.removeObject(forKey: old as NSUUID)
    }
  }
  var library: [Exercise] { log.library(base) }
  var unit: Unit { log.settings.unit }
  var calendar: Calendar {
    var cal = Calendar.current
    let first = log.settings.options.firstDay
    if (1...7).contains(first) { cal.firstWeekday = first }
    return cal
  }
  func exercise(_ item: Exercise) -> Exercise { log.overrides[item.id] ?? item }
  func file(_ name: String) -> URL { directory.appendingPathComponent(name) }
}

extension Color {
  static let sky = Color(red: 0.37, green: 0.71, blue: 0.88)
  static let tile = Color(red: 0.105, green: 0.105, blue: 0.115)
  static let raised = Color(red: 0.15, green: 0.15, blue: 0.165)
}
struct Counter: View {
  @Environment(\.palette) private var palette
  @Environment(\.dynamicTypeSize) var dynamic
  let title: String
  let value: String
  var color: Color? = nil
  var body: some View {
    VStack(alignment: .leading, spacing: 9) {
      Text(value).font(.title.bold()).monospacedDigit().lineLimit(
        dynamic.isAccessibilitySize ? nil : 1
      ).minimumScaleFactor(0.5)
      Text(title).font(.footnote).foregroundStyle(palette.muted).lineLimit(2).minimumScaleFactor(
        0.7)
    }.frame(minHeight: 84, alignment: .topLeading).card(color, padding: 14)
  }
}
struct SectionLink: View {
  @Environment(\.palette) private var palette
  var label: String
  var body: some View {
    HStack(spacing: 4) {
      Text(label).font(.headline)
      Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(
        palette.muted)
    }
  }
}
struct Close: View {
  @Environment(\.palette) private var palette
  @Environment(\.dismiss) var dismiss
  var body: some View {
    Button("Close", systemImage: "xmark") { dismiss() }.labelStyle(.iconOnly).foregroundStyle(
      palette.text)
  }
}
func display(_ v: Double) -> String { v.formatted(.number.precision(.fractionLength(0...2))) }
func clock(_ s: Int) -> String { String(format: "%d:%02d", s / 60, s % 60) }
#Preview { Root().environment(Store(preview: true)).preferredColorScheme(.dark) }
