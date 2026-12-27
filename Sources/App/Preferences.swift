import ActivityKit
import SwiftUI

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
            SettingLabel("Notifications", "bell")
          }.accessibilityIdentifier("notifications-settings")
        } header: {
          SettingsHeading("Personal")
        }.listRowInsets(EdgeInsets(top: 3, leading: 16, bottom: 3, trailing: 16)).listRowBackground(
          palette.surface)
        Section {
          NavigationLink {
            WorkoutPreferences()
          } label: {
            SettingLabel("Workouts", "dumbbell")
          }.accessibilityIdentifier("workouts-settings")
          NavigationLink {
            TimerPreferences()
          } label: {
            SettingLabel("Timers", "timer")
          }.accessibilityIdentifier("timers-settings")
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
          SettingsHeading("Training")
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
          NavigationLink {
            HealthPreferences()
          } label: {
            SettingLabel("Apple Health", "heart")
          }
        } header: {
          SettingsHeading("Data")
        }.listRowInsets(EdgeInsets(top: 3, leading: 16, bottom: 3, trailing: 16)).listRowBackground(
          palette.surface)
        Section {
          NavigationLink {
            DesignNotices()
          } label: {
            SettingLabel("Credits", "info.circle")
          }
        } header: {
          SettingsHeading("About")
        } footer: {
          let version =
            Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
          Text("Setline " + (version ?? "")).font(.footnote).foregroundStyle(palette.muted)
            .frame(maxWidth: .infinity).padding(.vertical, 8)
        }.listRowInsets(EdgeInsets(top: 3, leading: 16, bottom: 3, trailing: 16)).listRowBackground(
          palette.surface)
      }.settingsPage("Settings").toolbar {
        ToolbarItem(placement: .cancellationAction) { Close() }
      }
      .navigationDestination(isPresented: $appearance) { AppearanceView() }
      .sheet(isPresented: $profile) { ProfileEditor() }
    }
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

struct SettingsHeading: View {
  @Environment(\.palette) private var palette
  private let title: String
  init(_ title: String) { self.title = title }
  var body: some View {
    Text(title).font(.headline).textCase(nil).foregroundStyle(palette.text)
      .padding(.bottom, 8)
      .accessibilityAddTraits(.isHeader)
  }
}

extension View {
  func settingsPage(_ title: String) -> some View {
    self.listSectionSpacing(18)
      .environment(\.defaultMinListRowHeight, 50)
      .contentMargins(.top, 16, for: .scrollContent)
      .pageSurface().navigationTitle(title).navigationBarTitleDisplayMode(.inline)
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
      Section {
        Picker("Previous column", selection: options.compareSameRoutine) {
          Text("Any workout").tag(false)
          Text("Same routine").tag(true)
        }
        .pickerStyle(.menu)
        .accessibilityIdentifier("previous-column")
        .accessibilityHint("Changes the comparison in routines. Autofill uses your latest sets.")
        Toggle(isOn: options.autofillPrevious) {
          Text("Autofill previous sets")
          Text("Latest weight, reps and RPE")
        }
        Toggle("Show exercise notes", isOn: settings.showNotes)
        Toggle("Smart superset scrolling", isOn: options.smartScrolling)
        Toggle(
          "Live personal records",
          isOn: Binding(
            get: { store.log.settings.options.liveRecords ?? true },
            set: { store.log.settings.options.liveRecords = $0 }))
        NavigationLink("Warm-up Calculator") { WarmUpPreferences() }
      } header: {
        SettingsHeading("During workouts")
      }.listRowBackground(palette.surface)
      Section {
        Picker("Week starts on", selection: options.firstDay) {
          Text("System").tag(0)
          ForEach(1...7, id: \.self) { day in
            Text(Calendar.current.standaloneWeekdaySymbols[day - 1]).tag(day)
          }
        }
      } header: {
        SettingsHeading("Calendar")
      }.listRowBackground(palette.surface)
    }.settingsPage("Workouts")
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
        LabeledContent("Weight unit") {
          Picker("Weight unit", selection: settings.unit) {
            Text("lb").accessibilityLabel("Pounds").tag(Unit.lb)
            Text("kg").accessibilityLabel("Kilograms").tag(Unit.kg)
          }.labelsHidden().pickerStyle(.segmented).frame(maxWidth: 126)
        }
        Picker("Weight increment", selection: options.weightStep) {
          ForEach([0.25, 0.5, 1, 1.25, 2.5, 5, 10], id: \.self) { step in
            Text(display(step) + " " + store.unit.rawValue).tag(step)
          }
        }
      } header: {
        SettingsHeading("Weight")
      }.listRowBackground(palette.surface)
      Section {
        LabeledContent("Body measurements") {
          Picker("Body measurements", selection: options.inches) {
            Text("in").accessibilityLabel("Inches").tag(true)
            Text("cm").accessibilityLabel("Centimeters").tag(false)
          }.labelsHidden().pickerStyle(.segmented).frame(maxWidth: 126)
        }
      } header: {
        SettingsHeading("Measurements")
      }.listRowBackground(palette.surface)
    }.settingsPage("Units")
  }
}

struct TimerPreferences: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) private var store
  var body: some View {
    @Bindable var store = store
    let settings = $store.log.settings
    let options = settings.options
    Form {
      Section {
        Toggle("Show rest timer", isOn: settings.timer)
          .onChange(of: store.log.settings.timer) { _, enabled in
            if !enabled { store.log.skipRest() }
          }
        if store.log.settings.timer {
          Toggle("Start after each set", isOn: settings.startRest)
          Toggle("Hide when finished", isOn: settings.autoClose)
        }
      } header: {
        SettingsHeading("Rest timer")
      } footer: {
        Text("Tap Rest on an exercise to set its duration.")
      }.listRowBackground(palette.surface)
      Section {
        Toggle("Stop at target time", isOn: options.stopAtTarget)
        Picker("Time increment", selection: options.timeStep) {
          ForEach([1, 5, 10, 15, 30, 60], id: \.self) { seconds in
            Text("\(seconds) sec").tag(seconds)
          }
        }
      } header: {
        SettingsHeading("Timed sets")
      }.listRowBackground(palette.surface)
    }.settingsPage("Timers")
  }
}

private struct AlertPreferences: View {
  @Environment(\.palette) private var palette
  @Environment(\.scenePhase) private var phase
  @Environment(Store.self) var store
  @AppStorage("setline.liveActivities") private var live = true
  @State private var liveAllowed = ActivityAuthorizationInfo().areActivitiesEnabled
  @State private var authorized: Bool?
  @State private var requesting = false
  @State private var denied = false

  private func permission(_ key: WritableKeyPath<TrainingOptions, Bool>) -> Binding<Bool> {
    Binding(
      get: { authorized != false && store.log.settings.options[keyPath: key] },
      set: { enabled in
        if !enabled {
          store.log.settings.options[keyPath: key] = false
          return
        }
        requesting = true
        Task { @MainActor in
          let ok = await Alerts.requestPermission()
          authorized = ok
          store.log.settings.options[keyPath: key] = ok
          requesting = false
          denied = !ok
        }
      })
  }
  var body: some View {
    @Bindable var store = store
    Form {
      Section {
        Toggle("Rest alerts", isOn: permission(\.restAlert)).disabled(requesting)
          .accessibilityIdentifier("rest-alerts")
        Toggle(isOn: $live) {
          Text("Live Activities")
          Text("Show timers on the Lock Screen")
        }.accessibilityIdentifier("live-activities")
      } header: {
        SettingsHeading("During workouts")
      } footer: {
        if live && !liveAllowed {
          Text("Allow Live Activities in iPhone Settings.")
        }
      }.listRowBackground(palette.surface)
      Section {
        Toggle("Workout reminders", isOn: permission(\.reminders)).disabled(requesting)
        if store.log.settings.options.reminders && authorized != false {
          Picker("Remind me", selection: $store.log.settings.options.minutesBefore) {
            Text("At start").tag(0)
            ForEach([5, 10, 15, 30, 60], id: \.self) { n in Text("\(n) min before").tag(n) }
          }
        }
      } header: {
        SettingsHeading("Calendar")
      }.listRowBackground(palette.surface)
      if let url = URL(string: UIApplication.openSettingsURLString) {
        Link("Open iPhone Settings", destination: url).listRowBackground(palette.surface)
      }
    }.settingsPage("Notifications")
      .task(id: phase) {
        guard phase == .active else { return }
        liveAllowed = ActivityAuthorizationInfo().areActivitiesEnabled
        authorized = await Alerts.isAuthorized()
      }
      .alert("Notifications are off", isPresented: $denied) {
        Button("Open Settings") {
          if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
          }
        }
        Button("Cancel", role: .cancel) {}
      } message: {
        Text("Allow notifications for Setline, then turn this alert on.")
      }
  }
}
