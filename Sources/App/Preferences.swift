import SwiftUI
import UserNotifications

struct Preferences: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  var body: some View {
    @Bindable var store = store
    let settings = $store.log.settings
    let options = settings.options
    NavigationStack {
      List {
        Section {
          NavigationLink {
            AppearanceView()
          } label: {
            SettingLabel(title: "Appearance", symbol: "paintpalette.fill", color: palette.accent)
          }.accessibilityIdentifier("appearance")
        }.listRowBackground(palette.surface)
        Section("Training") {
          NavigationLink {
            Form {
              Section("Calendar") {
                Picker("Week starts on", selection: options.firstDay) {
                  Text("System").tag(0)
                  ForEach(1...7, id: \.self) { day in
                    Text(Calendar.current.standaloneWeekdaySymbols[day - 1]).tag(day)
                  }
                }
              }.listRowBackground(palette.surface)
              Section {
                Toggle("Autofill previous sets", isOn: options.autofillPrevious)
              } footer: {
                Text(
                  "Start with the weight, reps and RPE from each matching set. Turn off to use routine targets or start blank."
                )
              }.listRowBackground(palette.surface)
              Section {
                Toggle("Show exercise notes", isOn: settings.showNotes)
              } header: {
                Text("During a workout")
              } footer: {
                Text(
                  "Tap Note to add a pinned reminder or a note just for this workout."
                )
              }.listRowBackground(palette.surface)
            }.pageSurface().navigationTitle("Workouts")
          } label: {
            SettingLabel(title: "Workouts", symbol: "calendar", color: palette.accent)
          }
          NavigationLink {
            AlertPreferences()
          } label: {
            SettingLabel(title: "Notifications", symbol: "bell.badge.fill", color: .pink)
          }
          NavigationLink {
            Equipment()
          } label: {
            SettingLabel(title: "Equipment", symbol: "dumbbell.fill", color: .indigo)
          }.accessibilityIdentifier("equipment-settings")
          NavigationLink {
            Form {
              Section {
                Picker("Weight unit", selection: settings.unit) {
                  Text("Pounds").tag(Unit.lb)
                  Text("Kilograms").tag(Unit.kg)
                }
                Picker("Weight picker step", selection: options.weightStep) {
                  ForEach([0.25, 0.5, 1, 1.25, 2.5, 5, 10], id: \.self) { step in
                    Text(display(step) + " " + store.unit.rawValue).tag(step)
                  }
                }
              } header: {
                Text("Weight")
              } footer: {
                Text(
                  "History keeps the unit used to finish each workout. Charts use the selected unit. Tap a set number and choose Adjust Values to use the picker step."
                )
              }.listRowBackground(palette.surface)
              Section("Body Measurements") {
                Picker("Circumference unit", selection: options.inches) {
                  Text("Inches").tag(true)
                  Text("Centimeters").tag(false)
                }
              }.listRowBackground(palette.surface)
            }.pageSurface().navigationTitle("Units")
          } label: {
            SettingLabel(title: "Units", symbol: "ruler.fill", color: .orange)
          }
          NavigationLink {
            Form {
              Section {
                Toggle("Show rest timer", isOn: settings.timer)
                Toggle("Start rest after each set", isOn: settings.startRest)
                Toggle("Close the timer when rest ends", isOn: settings.autoClose)
              } header: {
                Text("Rest timer")
              } footer: {
                Text("Leave the timer open to see how much extra time you rested.")
              }.listRowBackground(palette.surface)
              Section("Default rest") {
                Stepper(
                  "Warm-up sets   " + clock(store.log.settings.warmup), value: settings.warmup,
                  in: 15...900, step: 15)
                Stepper(
                  "Working sets   " + clock(store.log.settings.rest), value: settings.rest,
                  in: 15...900, step: 15)
              }.listRowBackground(palette.surface)
              Section {
                Toggle("Stop timed sets when time is up", isOn: options.stopAtTarget)
                Picker("Time picker step", selection: options.timeStep) {
                  ForEach([1, 5, 10, 15, 30, 60], id: \.self) { seconds in
                    Text("\(seconds) sec").tag(seconds)
                  }
                }
              } header: {
                Text("Timed sets")
              } footer: {
                Text(
                  "Enter a target in seconds before starting a timer. Leave it blank to count up until you tap Stop."
                )
              }.listRowBackground(palette.surface)
            }.pageSurface().navigationTitle("Timers")
          } label: {
            SettingLabel(title: "Timers", symbol: "timer", color: palette.accent)
          }
        }.listRowBackground(palette.surface)
        Section {
          NavigationLink {
            BackupScreen()
          } label: {
            SettingLabel(
              title: "Backup and Restore", symbol: "icloud.and.arrow.up", color: palette.accent)
          }
          NavigationLink {
            TransferView()
          } label: {
            SettingLabel(
              title: "Import & Export", symbol: "arrow.up.arrow.down", color: palette.accent)
          }
        } header: {
          Text("Data")
        }.listRowBackground(palette.surface)
        Section("About") {
          NavigationLink("Credits") { DesignNotices() }
          LabeledContent(
            "Setline",
            value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
              ?? "1.0")
        }.listRowBackground(palette.surface)
      }.pageSurface()
        .navigationTitle("Settings").toolbar {
          ToolbarItem(placement: .cancellationAction) { Close() }
        }
    }
  }
}
private struct SettingLabel: View {
  @Environment(\.palette) private var palette
  let title: String
  let symbol: String
  let color: Color
  var body: some View {
    Label {
      Text(title)
    } icon: {
      Image(systemName: symbol).font(.system(size: 16, weight: .medium)).foregroundStyle(
        palette.onAccent
      )
      .frame(width: 30, height: 30).background(
        color.gradient, in: RoundedRectangle(cornerRadius: 7))
    }
  }
}
enum Alerts {
  @MainActor static func update(_ alerts: [TrainingReminder]) async {
    let center = UNUserNotificationCenter.current()
    let pending = await center.pendingNotificationRequests()
    guard !Task.isCancelled else { return }
    let ids = pending.map(\.identifier).filter { $0.hasPrefix("setline.") }
    center.removePendingNotificationRequests(withIdentifiers: ids)
    guard !alerts.isEmpty else { return }
    let status = await center.notificationSettings()
    guard [.authorized, .provisional, .ephemeral].contains(status.authorizationStatus) else {
      return
    }
    let future = alerts.filter { $0.fire > .now }.sorted { $0.fire < $1.fire }
    for reminder in future.prefix(60) {
      guard !Task.isCancelled else { return }
      let content = UNMutableNotificationContent()
      content.title = reminder.rest ? "Rest complete" : "Scheduled workout"
      content.body = reminder.rest ? "Ready for your next set?" : "Open Setline for your workout."
      content.sound = .default
      let trigger = UNTimeIntervalNotificationTrigger(
        timeInterval: max(1, reminder.fire.timeIntervalSinceNow), repeats: false)
      try? await center.add(
        UNNotificationRequest(
          identifier: "setline." + reminder.id, content: content, trigger: trigger))
    }
  }
}
private struct AlertPreferences: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @State private var denied = false
  private func permission(_ key: WritableKeyPath<TrainingOptions, Bool>) -> Binding<Bool> {
    Binding(
      get: { store.log.settings.options[keyPath: key] },
      set: { enabled in
        if !enabled {
          store.log.settings.options[keyPath: key] = false
          return
        }
        Task { @MainActor in
          let ok =
            (try? await UNUserNotificationCenter.current().requestAuthorization(options: [
              .alert, .sound,
            ])) == true
          store.log.settings.options[keyPath: key] = ok
          denied = !ok
        }
      })
  }
  var body: some View {
    @Bindable var store = store
    Form {
      Section {
        Toggle("Rest alerts", isOn: permission(\.restAlert))
      } header: {
        Text("During a workout")
      } footer: {
        Text("Get a notification when your rest ends while Setline is in the background.")
      }.listRowBackground(palette.surface)
      Section {
        Toggle("Scheduled workout reminders", isOn: permission(\.reminders))
        Picker("Remind me", selection: $store.log.settings.options.minutesBefore) {
          Text("At start").tag(0)
          ForEach([5, 10, 15, 30, 60], id: \.self) { n in Text("\(n) min before").tag(n) }
        }
      } header: {
        Text("Calendar")
      }.listRowBackground(palette.surface)
      if let url = URL(string: UIApplication.openSettingsURLString) {
        Link("Open iPhone Settings", destination: url)
      }
    }.pageSurface().navigationTitle("Notifications")
      .alert("Notifications are off", isPresented: $denied) {
        Button("OK") {}
      } message: {
        Text(
          "Allow notifications for Setline in iPhone Settings, then turn this reminder on again.")
      }
  }
}
