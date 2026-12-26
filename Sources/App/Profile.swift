import Charts
import PhotosUI
import SwiftUI

private struct Portrait: View {
  @Environment(\.palette) private var palette
  var bytes: Data?
  var size: CGFloat = 76
  var body: some View {
    Group {
      if let bytes, let image = UIImage(data: bytes) {
        Image(uiImage: image).resizable().scaledToFill()
      } else {
        Image(systemName: "person.fill").font(.system(size: size * 0.45)).foregroundStyle(
          palette.accent
        )
        .frame(width: size, height: size).background(palette.accent.opacity(0.14))
      }
    }.frame(width: size, height: size).clipShape(Circle()).overlay(
      Circle().stroke(.white.opacity(0.15)))
  }
}

struct ProfileEditor: View {
  @Environment(Store.self) var store
  @Environment(\.dismiss) var dismiss
  var onboarding = false
  @State private var name = ""
  @State private var avatar: AvatarPhoto?
  @State private var draft: AvatarDraft?
  @State private var photoChanged = false
  @State private var selection: PhotosPickerItem?
  @State private var unit = Unit.lb
  @State private var issue = ""
  @State private var loading = false
  @State private var requestingPermission = false
  @State private var ready = false
  private enum Step: CaseIterable, Sendable {
    case name, photo, unit, appearance, notifications
    var title: String {
      switch self {
      case .name: "What should we call you?"
      case .photo: "Add a profile photo"
      case .unit: "How do you log weight?"
      case .appearance: "Choose your colors"
      case .notifications: "Workout alerts"
      }
    }
  }
  @Environment(\.palette) private var palette
  @FocusState private var focused: Bool
  @State private var step = Step.name
  var body: some View {
    Group {
      if onboarding {
        N3moPagePush(
          steps: Step.allCases, current: $step, theme: palette, title: { $0.title },
          actionTitle: step == .notifications ? "Enable Notifications" : "Continue",
          canAdvance: !loading && !requestingPermission, beforeMove: { focused = false },
          onFinish: enableNotifications
        ) { page, active in
          switch page {
          case .name:
            HStack(spacing: 12) {
              Image("Mark").resizable().frame(width: 48, height: 48).clipShape(
                RoundedRectangle(cornerRadius: 12))
              Text("Setline").font(.title2.bold())
            }
            nameField
            Text("Your name is optional. You can edit it later in Profile.").foregroundStyle(
              palette.muted)
          case .photo:
            Text("Choose a photo for your profile on this iPhone, or continue without one.")
              .foregroundStyle(palette.muted)
            photoButton.allowsHitTesting(active)
          case .unit:
            Text("You can switch units at any time in Settings.").foregroundStyle(palette.muted)
            VStack(spacing: 0) {
              weightChoice(.lb, "Pounds (lb)")
              Divider().padding(.leading, 54)
              weightChoice(.kg, "Kilograms (kg)")
            }.background(palette.surface, in: RoundedRectangle(cornerRadius: 20))
          case .appearance:
            Text("Tap a theme to try it.")
              .foregroundStyle(palette.muted)
            VStack(spacing: 10) { ThemeChoices() }.card()
          case .notifications:
            VStack(alignment: .leading, spacing: 18) {
              alertRow(
                "bell", "Rest alerts",
                "Get notified when your rest timer ends, even with your phone locked.")
              Divider()
              alertRow(
                "timer", "Live Activities",
                "Your workout appears on the Lock Screen automatically when iOS allows it.")
            }.card()
            Button {
              save(restAlerts: false)
            } label: {
              Text("Not Now").font(.headline)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("setup-skip-notifications")
          }
          if active && !issue.isEmpty { Text(issue).foregroundStyle(.orange) }
        }.disabled(requestingPermission)
      } else {
        NavigationStack {
          ScrollView {
            VStack(spacing: 22) {
              photoButton
              nameField
              if !issue.isEmpty { Text(issue).foregroundStyle(.orange) }
              Button {
                save()
              } label: {
                Text("Save Changes").frame(maxWidth: .infinity).blueButton()
              }
              .disabled(loading).accessibilityIdentifier("save-profile")
            }.padding(24)
          }.pageSurface().navigationTitle("Edit Profile").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Close() } }
        }
      }
    }.onAppear {
      guard !ready else { return }
      avatar = store.avatar
      name = store.log.profileName ?? ""
      unit = store.unit
      ready = true
    }
    .fullScreenCover(item: $draft) { input in
      AvatarEditor(draft: input) { result in
        avatar = result
        photoChanged = true
        issue = ""
      }
    }
    .task(id: selection) {
      guard let picked = selection else { return }
      loading = true
      defer {
        if !Task.isCancelled {
          loading = false
          selection = nil
        }
      }
      guard let bytes = try? await picked.loadTransferable(type: Data.self),
        !Task.isCancelled, let jpeg = await AvatarPhoto.prepare(bytes),
        let input = AvatarDraft(jpeg)
      else {
        if !Task.isCancelled { issue = "Couldn’t read this photo. Try another image." }
        return
      }
      guard !Task.isCancelled else { return }
      issue = ""
      draft = input
    }
  }
  private var nameField: some View {
    TextField("Name (optional)", text: $name).focused($focused).textContentType(.name).submitLabel(
      .done
    )
    .font(.title3).frame(minHeight: 44).card().accessibilityIdentifier("profile-name")
  }
  private var photoButton: some View {
    VStack(spacing: 8) {
      if let avatar {
        Button {
          draft = AvatarDraft(avatar.source, crop: avatar.crop)
          if draft == nil { issue = "Couldn’t read this photo. Choose another image." }
        } label: {
          VStack(spacing: 10) {
            Portrait(bytes: avatar.portrait, size: 116)
            Label("Adjust Photo", systemImage: "crop").font(.headline)
          }.foregroundStyle(palette.accent)
        }.accessibilityIdentifier("adjust-avatar")
        PhotosPicker("Change Photo", selection: $selection, matching: .images).frame(minHeight: 44)
        Button("Remove Photo", role: .destructive) {
          self.avatar = nil
          photoChanged = true
          issue = ""
        }.frame(minHeight: 44)
      } else {
        PhotosPicker(selection: $selection, matching: .images) {
          VStack(spacing: 10) {
            Portrait(bytes: nil, size: 116)
            Text("Choose Photo").font(.headline).foregroundStyle(palette.accent)
          }
        }
      }
      if loading { ProgressView() }
    }.frame(maxWidth: .infinity).disabled(loading)
  }
  private func weightChoice(_ value: Unit, _ title: String) -> some View {
    Button {
      unit = value
    } label: {
      HStack(spacing: 12) {
        Image(systemName: "dumbbell").frame(width: 26)
        Text(title).font(.body.weight(.medium))
        Spacer()
        Image(systemName: unit == value ? "checkmark.circle.fill" : "circle").foregroundStyle(
          unit == value ? palette.accent : palette.muted)
      }.padding(.horizontal, 16).padding(.vertical, 14).frame(minHeight: 62).contentShape(
        Rectangle())
    }.buttonStyle(.plain).accessibilityAddTraits(unit == value ? .isSelected : [])
  }
  private func alertRow(_ icon: String, _ title: String, _ subtitle: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 12) {
      Image(systemName: icon).font(.title3).foregroundStyle(palette.accent)
        .frame(width: 26).accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 6) {
        Text(title).font(.headline)
        Text(subtitle).foregroundStyle(palette.muted)
          .fixedSize(horizontal: false, vertical: true)
      }
    }.accessibilityElement(children: .combine)
  }
  private func enableNotifications() {
    guard !requestingPermission else { return }
    requestingPermission = true
    Task { @MainActor in
      let allowed = await Alerts.requestPermission()
      requestingPermission = false
      save(restAlerts: allowed)
    }
  }
  private func save(restAlerts: Bool = false) {
    do {
      var next = store.log
      next.profileName = name.nonBlank ?? ""
      if onboarding {
        next.settings.unit = unit
        next.settings.options.restAlert = restAlerts
      }
      try store.saveProfile(next, photo: avatar, changed: photoChanged)
      if !onboarding { dismiss() }
    } catch { issue = error.localizedDescription }
  }
}

struct ProfileHome: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @State private var editing = false
  @State private var library = false
  @State private var settings = false
  var body: some View {
    let weekly = store.log.weekStats(calendar: store.calendar)
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 18) {
        Button {
          editing = true
        } label: {
          HStack(spacing: 18) {
            Portrait(bytes: store.avatar?.portrait)
            VStack(alignment: .leading, spacing: 6) {
              Text(store.log.profileName?.nonBlank ?? "My Profile").font(.title3.bold())
              HStack(spacing: 22) {
                column("Workouts", store.log.history.count)
                column("This week", weekly.count)
                column("Week streak", weekly.streak)
              }
            }
          }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("edit-profile")
        ProfileChart()
        Text("Dashboard").font(.headline)
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
          NavigationLink {
            ProgressHome()
          } label: {
            tile("Statistics", "chart.xyaxis.line")
          }.accessibilityIdentifier("statistics")
          Button {
            library = true
          } label: {
            tile("Exercises", "dumbbell")
          }
          NavigationLink {
            CalendarScreen(date: .now)
          } label: {
            tile("Calendar", "calendar")
          }.accessibilityIdentifier("calendar-dashboard")
          NavigationLink {
            BodyTrend()
          } label: {
            tile("Measures", "ruler")
          }.accessibilityIdentifier("measures-dashboard")
        }.buttonStyle(.plain)
        Text("Workouts").font(.headline)
        if store.log.history.isEmpty {
          Text("Your first saved workout will appear here.").foregroundStyle(palette.muted).card()
        }
        ForEach(store.log.history) { SessionLink(session: $0) }
      }.padding().padding(.bottom, 74)
    }.pageSurface().navigationTitle("Profile").navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItemGroup(placement: .primaryAction) {
          Button("Edit profile", systemImage: "pencil") { editing = true }
          NavigationLink {
            TransferView()
          } label: {
            Label("Import & Export", systemImage: "square.and.arrow.up")
          }.accessibilityIdentifier("profile-transfer")
          Button("Settings", systemImage: "gearshape") { settings = true }
        }
      }
      .sheet(isPresented: $editing) { ProfileEditor() }
      .sheet(isPresented: $library) { Library() }
      .sheet(isPresented: $settings) { Preferences() }
  }
  private func tile(_ name: String, _ icon: String) -> some View {
    Label(name, systemImage: icon).font(.subheadline.weight(.medium)).lineLimit(1)
      .minimumScaleFactor(0.7).card(padding: 14)
  }
  private func column(_ label: String, _ count: Int) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      Text("\(count)").font(.headline)
      Text(label).font(.caption).foregroundStyle(palette.muted).lineLimit(1).minimumScaleFactor(0.7)
    }
  }
}

private struct ProfileChart: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @State private var range = GraphRange.quarter
  @State private var type = GraphValue.duration
  @State private var focus: Date?
  var body: some View {
    let points = store.log.graph(type, range: range, calendar: store.calendar)
    let selected = focus.flatMap { date in
      points.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
    }
    let number = selected?.value ?? points.last?.value ?? 0
    let suffix =
      type == .duration ? "hr" : type == .load ? store.unit.rawValue : type.rawValue.lowercased()
    VStack(spacing: 14) {
      HStack {
        VStack(alignment: .leading, spacing: 3) {
          Text(display(number) + " " + suffix).font(.title2.bold()).monospacedDigit()
          Text(
            selected.map { $0.date.formatted(date: .abbreviated, time: .omitted) }
              ?? (range == .quarter ? "This week" : "This month")
          )
          .font(.caption).foregroundStyle(palette.muted)
        }
        Spacer()
        Picker("Range", selection: $range) {
          ForEach(GraphRange.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }.pickerStyle(.menu)
      }
      Chart(points) { point in
        BarMark(
          x: .value("Period", point.date, unit: range == .quarter ? .weekOfYear : .month),
          y: .value(type.rawValue, point.value)
        )
        .foregroundStyle(
          palette.accent.opacity(selected == nil || selected?.date == point.date ? 1 : 0.4)
        )
        .cornerRadius(3)
      }.chartYAxis { AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) }
        .chartXAxis {
          AxisMarks(values: .automatic(desiredCount: 4)) {
            AxisValueLabel(
              format: range == .quarter
                ? .dateTime.month().day() : .dateTime.month().year(.twoDigits))
          }
        }
        .chartYScale(domain: 0...max(1, (points.map(\.value).max() ?? 0) * 1.15))
        .chartXSelection(value: $focus).frame(height: 146)
      Picker("Graph", selection: $type) {
        ForEach([GraphValue.duration, .load, .reps], id: \.self) { Text($0.rawValue).tag($0) }
      }.pickerStyle(.segmented)
    }.onChange(of: range) { _, _ in focus = nil }.card()
  }
}
