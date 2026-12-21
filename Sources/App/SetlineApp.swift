import SwiftUI

@main
struct SetlineApp: App {
  @State private var store = Store()
  var body: some Scene {
    WindowGroup {
      Root().environment(store).preferredColorScheme(.dark).tint(.sky)
    }
  }
}

enum AppTab { case workout, progress }
struct Root: View {
  @Environment(Store.self) var store
  @State private var tab: AppTab = .workout
  var body: some View {
    let tabs = TabView(selection: $tab) {
      NavigationStack { WorkoutHome() }.tabItem { Label("Workout", systemImage: "dumbbell.fill") }
        .tag(AppTab.workout)
      NavigationStack { ProgressHome() }.tabItem {
        Label("Progress", systemImage: "chart.bar.fill")
      }.tag(AppTab.progress)
    }
    Group {
      #if compiler(>=6.2)
        if #available(iOS 26, *) { tabs.tabBarMinimizeBehavior(.onScrollDown) } else { tabs }
      #else
        tabs
      #endif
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
}

@MainActor @Observable
final class Store {
  var message: String?
  private(set) var base = [Exercise]()
  let directory: URL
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
    let restored = backup.restoring(over: log)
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
    canSave = !preview
    do {
      guard let url = Bundle.main.url(forResource: "catalog", withExtension: "json") else {
        throw CocoaError(.fileNoSuchFile)
      }
      base = try JSONDecoder().decode([Exercise].self, from: Data(contentsOf: url))
      guard !preview else { return }
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      let file = directory.appendingPathComponent("journal.json")
      if FileManager.default.fileExists(atPath: file.path) {
        log = try JSONDecoder().decode(Journal.self, from: Data(contentsOf: file))
      }
    } catch {
      canSave = false
      message =
        "Could not open your library. Saving has been disabled to protect existing data. "
        + error.localizedDescription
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
extension View {
  func card(_ color: Color = .tile, padding: CGFloat = 16) -> some View {
    self.padding(padding).frame(maxWidth: .infinity, alignment: .leading).background(
      color, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
  }
  func blueButton() -> some View {
    self.font(.body.weight(.medium)).foregroundStyle(.white).padding(.horizontal, 22).frame(
      minHeight: 51
    )
    .background(
      LinearGradient(
        colors: [.sky, .sky.opacity(0.8)], startPoint: .topLeading, endPoint: .bottomTrailing),
      in: Capsule()
    )
    .overlay(Capsule().stroke(.white.opacity(0.25)))
  }
}
struct Counter: View {
  let title: String
  let value: String
  var color: Color = .tile
  var body: some View {
    VStack(alignment: .leading, spacing: 9) {
      Text(value).font(.title.bold()).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
      Text(title).font(.footnote).foregroundStyle(.secondary).lineLimit(2).minimumScaleFactor(0.7)
    }.frame(minHeight: 84, alignment: .topLeading).card(color, padding: 14)
  }
}
struct SectionLink: View {
  var label: String
  var body: some View {
    HStack(spacing: 4) {
      Text(label).font(.headline)
      Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(.secondary)
    }
  }
}
struct Close: View {
  @Environment(\.dismiss) var dismiss
  var body: some View {
    Button("Close", systemImage: "xmark") { dismiss() }.labelStyle(.iconOnly).foregroundStyle(
      .primary)
  }
}
func display(_ v: Double) -> String { v.formatted(.number.precision(.fractionLength(0...2))) }
func clock(_ s: Int) -> String { String(format: "%d:%02d", s / 60, s % 60) }
#Preview { Root().environment(Store(preview: true)).preferredColorScheme(.dark) }
