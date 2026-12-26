import SwiftUI
import UserNotifications

struct Preferences: View {
  @Environment(\.palette) private var palette
  @Environment(\.dynamicTypeSize) private var type
  @Environment(\.n3moSize) private var scale
  @Environment(Store.self) var store
  @State private var appearance = false
  @State private var profile = false
  var body: some View {
    let settings = store.log.settings
    let options = settings.options
    NavigationStack {
      List {
        Section {
          Button {
            appearance = true
          } label: {
            HStack(spacing: 15) {
              if !type.isAccessibilitySize { ThemeSample() }
              VStack(alignment: .leading, spacing: 5 + scale.extraTextSpacing) {
                Text("Appearance").font(.title2.bold())
                Text((palette.style?.title ?? "Setline") + " · " + scale.title)
                  .font(.subheadline).foregroundStyle(palette.muted)
              }.fixedSize(horizontal: false, vertical: true)
              Spacer(minLength: 0)
              arrow
            }.padding(.horizontal, 17).padding(.vertical, 10).multilineTextAlignment(.leading)
              .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
          }.buttonStyle(.plain).listRowInsets(EdgeInsets())
            .accessibilityLabel("Appearance")
            .accessibilityValue((palette.style?.title ?? "Setline") + ", " + scale.title)
            .accessibilityIdentifier("appearance")
        }.listRowBackground(palette.surface)
        Section {
          Button {
            profile = true
          } label: {
            HStack {
              SettingLabel("Profile", "person")
              Spacer()
              arrow
            }.contentShape(Rectangle())
          }.buttonStyle(.plain).accessibilityIdentifier("profile-settings")
          NavigationLink {
            AlertPreferences()
          } label: {
            SettingLabel(
              "Notifications", "bell", options.restAlert || options.reminders ? "On" : "Off")
          }
        } header: {
          heading("Personal")
        }.listRowInsets(EdgeInsets(top: 3, leading: 16, bottom: 3, trailing: 16)).listRowBackground(
          palette.surface)
        Section {
          NavigationLink {
            WorkoutPreferences()
          } label: {
            SettingLabel(
              "Workouts", "dumbbell",
              options.autofillPrevious ? "Autofill on" : "Autofill off")
          }
          NavigationLink {
            TimerPreferences()
          } label: {
            SettingLabel(
              "Timers", "timer", settings.timer && settings.startRest ? "Per exercise" : "Off")
          }
          NavigationLink {
            Equipment()
          } label: {
            SettingLabel("Equipment", "circle.circle", settings.gym.name)
          }.accessibilityIdentifier("equipment-settings")
          NavigationLink {
            UnitPreferences()
          } label: {
            SettingLabel(
              "Units", "ruler", store.unit.rawValue + (options.inches ? " · in" : " · cm"))
          }.accessibilityIdentifier("units-settings")
        } header: {
          heading("Training")
        }.listRowInsets(EdgeInsets(top: 3, leading: 16, bottom: 3, trailing: 16)).listRowBackground(
          palette.surface)
        Section {
          NavigationLink {
            TransferView()
          } label: {
            SettingLabel("Import & Export", "arrow.up.arrow.down")
          }
          NavigationLink {
            BackupScreen()
          } label: {
            SettingLabel("Backup & Restore", "externaldrive")
          }
        } header: {
          heading("Data")
        }.listRowInsets(EdgeInsets(top: 3, leading: 16, bottom: 3, trailing: 16)).listRowBackground(
          palette.surface)
        Section {
          NavigationLink {
            DesignNotices()
          } label: {
            SettingLabel("Credits", "info.circle")
          }
        } header: {
          heading("About")
        } footer: {
          let version =
            Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
          Text("Setline " + (version ?? "")).font(.footnote).foregroundStyle(palette.muted)
            .frame(maxWidth: .infinity).padding(.vertical, 8)
        }.listRowInsets(EdgeInsets(top: 3, leading: 16, bottom: 3, trailing: 16)).listRowBackground(
          palette.surface)
      }.listSectionSpacing(12).contentMargins(.top, 10, for: .scrollContent).pageSurface()
        .navigationTitle("Settings").navigationBarTitleDisplayMode(.inline).toolbar {
          ToolbarItem(placement: .cancellationAction) { Close() }
        }
        .navigationDestination(isPresented: $appearance) { AppearanceView() }
        .sheet(isPresented: $profile) { ProfileEditor() }
    }
  }
  private func heading(_ label: String) -> some View {
    Text(label).font(.headline).textCase(nil).foregroundStyle(palette.text)
  }
  private var arrow: some View {
    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(
      palette.muted
    )
    .accessibilityHidden(true)
  }
}

// Adapted from N3mo Studio's Elsepin appearance card. See Credits/Elsepin-MIT.txt.
private struct ThemeSample: View {
  @Environment(\.palette) private var palette
  var body: some View {
    let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
    ZStack {
      shape.fill(palette.secondary.opacity(0.40)).rotationEffect(.degrees(-15)).offset(x: -8, y: 1)
      shape.fill(palette.accent).rotationEffect(.degrees(-7)).offset(x: -3)
      Image("Mark").resizable().clipShape(shape).offset(x: 3, y: -1)
    }.frame(width: 54, height: 54).padding(.leading, 10).padding(.vertical, 5).accessibilityHidden(
      true)
  }
}
private struct SettingLabel: View {
  @Environment(\.palette) private var palette
  @Environment(\.dynamicTypeSize) private var type
  let title, symbol: String
  let value: String?
  init(_ title: String, _ symbol: String, _ value: String? = nil) {
    self.title = title
    self.symbol = symbol
    self.value = value
  }
  var body: some View {
    HStack(spacing: 14) {
      Image(systemName: symbol).font(.title3.weight(.regular)).foregroundStyle(palette.text)
        .frame(width: 28).accessibilityHidden(true)
      let row =
        type >= .xxxLarge
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
        : AnyLayout(HStackLayout(spacing: 8))
      row {
        Text(title).font(.body.weight(.medium))
        if let value {
          if type < .xxxLarge { Spacer(minLength: 0) }
          Text(value).font(.subheadline).foregroundStyle(palette.muted)
        }
      }
    }.frame(minHeight: 44)
  }
}

private struct WorkoutPreferences: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) private var store
  var body: some View {
    @Bindable var store = store
    let settings = $store.log.settings
    let options = settings.options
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
  }
}

private struct UnitPreferences: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) private var store
  var body: some View {
    @Bindable var store = store
    let settings = $store.log.settings
    let options = settings.options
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
  }
}

private struct TimerPreferences: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) private var store
  var body: some View {
    @Bindable var store = store
    let settings = $store.log.settings
    let options = settings.options
    Form {
      Section {
        Toggle("Show rest timer", isOn: settings.timer)
        Toggle("Start rest after each set", isOn: settings.startRest)
        Toggle("Close the timer when rest ends", isOn: settings.autoClose)
      } header: {
        Text("Rest timer")
      } footer: {
        Text(
          "Tap Rest under an exercise to set its timer. Exercises start with rest off and remember the time you choose."
        )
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
