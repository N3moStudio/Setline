import SwiftUI
import UserNotifications

@main
struct SetlineApp: App {
  @UIApplicationDelegateAdaptor(Alerts.self) private var alerts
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
      AppearanceHost().environment(store).environmentObject(alerts).defaultAppStorage(defaults)
    }
  }
}

@MainActor
final class Alerts: NSObject, UIApplicationDelegate, ObservableObject,
  UNUserNotificationCenterDelegate
{
  @Published var requestedWorkout: UUID?
  private var pendingUpdate: Task<Void, Never>?
  private var generation = 0

  func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    WorkoutActivityActions.alerts = self
    return true
  }

  // UIKit may restore a window snapshot from inside the completion handler.
  // Complete on the main queue even when there is no workout to resume.
  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping @Sendable (UNNotificationPresentationOptions)
      -> Void
  ) {
    let ours = notification.request.identifier.hasPrefix("setline.")
    DispatchQueue.main.async { completionHandler(ours ? [.banner, .sound] : []) }
  }

  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping @Sendable () -> Void
  ) {
    let request = response.notification.request
    let resume =
      response.actionIdentifier == UNNotificationDefaultActionIdentifier
      && request.identifier == "setline.rest"
    let id = (request.content.userInfo["workoutID"] as? String).flatMap(UUID.init(uuidString:))
    DispatchQueue.main.async {
      if resume, let id { self.requestedWorkout = id }
      completionHandler()
    }
  }

  static func requestPermission() async -> Bool {
    (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]))
      == true
  }

  static func isAuthorized() async -> Bool {
    let status = await UNUserNotificationCenter.current().notificationSettings()
    return [.authorized, .provisional, .ephemeral].contains(status.authorizationStatus)
  }

  // Wait for any in-flight add() before reading pending requests. A rapid
  // sequence of +15s, Skip, or Finish must leave only the last choice active.
  func refresh(_ reminders: [TrainingReminder]) {
    #if DEBUG
      let environment = ProcessInfo.processInfo.environment
      if environment["SETLINE_TEST_JOURNAL"] != nil
        || environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
      {
        return
      }
    #endif
    generation &+= 1
    let previous = pendingUpdate
    previous?.cancel()
    pendingUpdate = Task {
      await previous?.value
      guard !Task.isCancelled else { return }
      await Self.update(reminders)
    }
  }

  // SwiftUI may submit a newer refresh while an intent waits in the background.
  func flush() async {
    while let task = pendingUpdate {
      let submitted = generation
      await task.value
      if submitted == generation { break }
    }
  }

  private static func update(_ reminders: [TrainingReminder]) async {
    let center = UNUserNotificationCenter.current()
    let authorized = reminders.isEmpty ? false : await isAuthorized()
    let requests = await center.pendingNotificationRequests()
    guard !Task.isCancelled else { return }
    let pending = Dictionary(
      uniqueKeysWithValues: requests.filter { $0.identifier.hasPrefix("setline.") }
        .map { ($0.identifier, $0.content.userInfo) })
    let upcoming = authorized ? TrainingReminder.upcoming(reminders, after: .now) : []
    let obsolete = Set(pending.keys).subtracting(upcoming.map { "setline." + $0.id })
    if !obsolete.isEmpty {
      center.removePendingNotificationRequests(withIdentifiers: Array(obsolete))
    }
    for reminder in upcoming {
      guard !Task.isCancelled else { return }
      let identifier = "setline." + reminder.id
      let fire = reminder.fire.timeIntervalSince1970
      if let existing = pending[identifier],
        existing["fire"] as? Double == fire,
        existing["workoutID"] as? String == reminder.workoutID?.uuidString
      {
        continue
      }
      let content = UNMutableNotificationContent()
      content.title = reminder.rest ? "Rest complete" : "Scheduled workout"
      content.body = reminder.rest ? "Ready for your next set?" : "Open Setline for your workout."
      content.sound = .default
      content.userInfo = ["fire": fire]
      if let id = reminder.workoutID { content.userInfo["workoutID"] = id.uuidString }
      let interval = reminder.fire.timeIntervalSinceNow
      guard interval > 0 else { continue }
      let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
      try? await center.add(
        UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }
  }
}

enum AppTab { case home, routines, profile }
struct Root: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @EnvironmentObject private var alerts: Alerts
  @Environment(\.scenePhase) private var phase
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
    .discardWorkoutAlert(isPresented: $discard)
    .onChange(of: store.log.alerts, initial: true) { _, reminders in
      alerts.refresh(reminders)
    }
    .onChange(of: phase) { _, phase in
      if phase == .active { alerts.refresh(store.log.alerts) }
    }
    .onChange(of: alerts.requestedWorkout, initial: true) { _, id in
      guard let id else { return }
      alerts.requestedWorkout = nil
      openWorkout(id)
    }
    .onOpenURL { url in
      let path = Array(url.pathComponents.dropFirst())
      guard url.scheme == "setline", url.host == "workout",
        path.count == 1 || (path.count == 2 && path.last == "add"),
        let id = UUID(uuidString: path[0]), store.log.current?.id == id
      else { return }
      if path.count == 2 { store.addFromActivity = id }
      openWorkout(id)
    }
    .alert(
      "Setline",
      isPresented: Binding(get: { store.message != nil }, set: { if !$0 { store.message = nil } })
    ) {
      Button("OK") { store.message = nil }
    } message: {
      Text(store.message ?? "")
    }
  }
  private func openWorkout(_ id: UUID) {
    guard store.log.current?.id == id, !resume else { return }
    // Another tab may already be showing this workout or an editor.
    let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    guard
      !windows.contains(where: { $0.keyWindow?.rootViewController?.presentedViewController != nil })
    else { return }
    resume = true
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
                Text(workout.displayName).font(.subheadline.bold()).lineLimit(1)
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
                Text(
                  workout.pausedAt == nil
                    ? clock(Int(workout.activeSeconds(at: time.date))) : "Paused")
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
  var addFromActivity: UUID?
  var message: String?
  var avatar: AvatarPhoto?
  private(set) var base = [Exercise]()
  private(set) var collection: ExerciseCollection?
  private(set) var catalog = [Exercise]()
  let directory: URL
  let health: HealthSharing
  let automaticBackup: AutomaticBackup
  let forms: FormLibrary
  private(set) var canSave: Bool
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
    automaticBackup.schedule(value)
  }
  func restore(_ backup: JournalBackup) throws {
    guard canSave else { throw CocoaError(.fileWriteNoPermission) }
    var restored = backup.restoring(over: log)
    restored.installExamplesIfNeeded(catalog)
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
    health = HealthSharing(directory: directory)
    automaticBackup = AutomaticBackup(directory: directory)
    forms = FormLibrary(
      directory: directory.appendingPathComponent("FormVideos", isDirectory: true))
    canSave = !preview
    do {
      guard let url = Bundle.main.url(forResource: "catalog", withExtension: "json") else {
        throw CocoaError(.fileNoSuchFile)
      }
      base = try JSONDecoder().decode([Exercise].self, from: Data(contentsOf: url))
      catalog = base
      guard !preview else {
        if let manifest = Bundle.main.url(
          forResource: "Exercises", withExtension: "json", subdirectory: "Art")
        {
          collection = try ExerciseCollection(data: Data(contentsOf: manifest), base: base)
          catalog = collection?.catalog(from: base) ?? base
        }
        log.installExamplesIfNeeded(catalog)
        log.profileName = "Alex"
        return
      }
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      let file = directory.appendingPathComponent("journal.json")
      if FileManager.default.fileExists(atPath: file.path) {
        log = try JSONDecoder().decode(Journal.self, from: Data(contentsOf: file))
      }
      // The ordered index defines the current built-in library. Resolve older
      // custom exercises against the journal before building the lookup table.
      var libraryURL = Bundle.main.url(
        forResource: "Exercises", withExtension: "json", subdirectory: "Art")
      #if DEBUG
        if folder.hasPrefix("UITests-"),
          let sample = ProcessInfo.processInfo.environment["SETLINE_TEST_CATALOG"]
        {
          let fixture = directory.appendingPathComponent("Exercises.json")
          try Data(sample.utf8).write(to: fixture)
          libraryURL = fixture
        }
      #endif
      if let libraryURL {
        do {
          collection = try ExerciseCollection(
            data: Data(contentsOf: libraryURL),
            base: base, local: log.overrides)
          if let collection {
            catalog = collection.catalog(from: base)
            forms.link(collection)
          }
        } catch {
          message = "Some exercises could not be loaded. Your saved workouts are still available."
        }
      }
      log.installExamplesIfNeeded(catalog)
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
            let pack = try SetlinePack.read(Data(csv.utf8), library: catalog)
            let plan = try ImportPlan(pack, into: log, catalog: catalog)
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
    if !preview && canSave {
      WorkoutActivityActions.register(store: self)
      automaticBackup.schedule(log)
    }
  }
  private let thumbnails = NSCache<NSUUID, UIImage>()
  func artworkID(_ exercise: Exercise) -> String {
    exercise.artwork ?? collection?.byID[exercise.id]?.id ?? exercise.id
  }

  func libraryName(_ exercise: Exercise) -> String {
    guard let row = collection?.byID[exercise.id] else { return exercise.name }
    if let edited = log.overrides[exercise.id],
      edited.name != base.first(where: { $0.id == exercise.id })?.name
    {
      return edited.name
    }
    return row.name
  }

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
  var library: [Exercise] {
    let merged = log.library(catalog)
    return collection?.visibleLibrary(merged) ?? merged
  }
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
func setCountLabel(_ count: Int) -> String { count == 1 ? "1 set" : "\(count) sets" }
func clock(_ s: Int) -> String { String(format: "%d:%02d", s / 60, s % 60) }
#Preview {
  Root().environment(Store(preview: true)).environmentObject(Alerts()).preferredColorScheme(.dark)
}
