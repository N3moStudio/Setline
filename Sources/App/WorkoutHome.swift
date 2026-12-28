import SwiftUI

private enum HomeSheet: String, Identifiable {
  case settings, exercises, weight, session
  var id: String { rawValue }
}
struct WorkoutHome: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @Environment(\.dynamicTypeSize) var type
  @Environment(\.n3moSize) var size
  @State private var sheet: HomeSheet?
  @State private var date = Date()
  var body: some View {
    let stats = store.log.weekStats(calendar: store.calendar)
    let weight = store.log.measurements.first {
      $0.kind == "Body Weight" && store.calendar.isDateInToday($0.when)
    }
    ScrollView {
      VStack(
        alignment: .leading,
        spacing: size.metric(
          regular: 24, compact: 20, step: 2, accessibility: type.isAccessibilitySize)
      ) {
        let row =
          type.isAccessibilitySize
          ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
        row {
          Counter(title: "Total Workouts", value: String(store.log.history.count))
          Counter(title: "This Week", value: String(stats.count))
          Counter(title: "Week Streak", value: String(stats.streak))
        }
        VStack(alignment: .leading, spacing: 12) {
          VStack(alignment: .leading, spacing: 5) {
            Text(store.log.current?.displayName ?? "Quick Workout").font(.title3.weight(.semibold))
            Text(
              store.log.current == nil
                ? "Choose exercises as you go." : "Your workout is in progress."
            ).font(.subheadline).foregroundStyle(palette.muted)
            HStack {
              Spacer()
              Button {
                if store.log.current == nil { store.log.current = Session() }
                sheet = .session
              } label: {
                Label(
                  store.log.current == nil ? "Start Quick Workout" : "Resume Workout",
                  systemImage: "bolt.fill"
                ).blueButton()
              }.accessibilityIdentifier("start-workout")
              Spacer()
            }.padding(.top, 10)
          }.card()
          row {
            tile("Exercises", "books.vertical.fill", "\(store.library.count) exercises", .exercises)
              .accessibilityIdentifier("exercises")
            tile(
              "Log Weight", "scalemass.fill",
              weight.map { display(store.unit.display($0.value)) + " " + store.unit.rawValue }
                ?? "Not logged today", .weight)
          }
        }
        VStack(alignment: .leading, spacing: 12) {
          NavigationLink {
            CalendarScreen(date: date)
          } label: {
            SectionLink(label: "Calendar")
          }.buttonStyle(.plain)
          MonthGrid(date: $date)
        }
        let selected = store.log.history.filter {
          store.calendar.isDate($0.start, inSameDayAs: date)
        }
        let plans = store.log.scheduled.filter {
          store.calendar.isDate($0.start, inSameDayAs: date)
        }
        if !selected.isEmpty || !plans.isEmpty {
          Text(date, format: .dateTime.weekday(.wide).month(.wide).day()).font(.headline)
          ForEach(selected) { s in SessionLink(session: s) }
          ForEach(plans) { s in
            NavigationLink {
              CalendarScreen(date: date)
            } label: {
              VStack(alignment: .leading, spacing: 6) {
                Text(s.displayName).font(.headline).fixedSize(horizontal: false, vertical: true)
                Text("Planned · " + s.start.formatted(date: .omitted, time: .shortened))
                  .font(.subheadline).foregroundStyle(palette.muted)
              }.card()
            }.buttonStyle(.plain)
          }
        }
        let recent = store.log.history.filter {
          !store.calendar.isDate($0.start, inSameDayAs: date)
        }.prefix(5)
        if !recent.isEmpty {
          Text("Recent Workouts").font(.headline)
          ForEach(recent) { s in SessionLink(session: s) }
        }
      }.padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 86)
    }.pageSurface().navigationTitle("Home")
      .toolbar {
        ToolbarItem(placement: .primaryAction) {
          Button("Settings", systemImage: "gearshape") { sheet = .settings }.foregroundStyle(
            palette.text
          ).accessibilityIdentifier("open-settings")
        }
      }
      .sheet(item: $sheet) { item in
        switch item {
        case .settings: Preferences()
        case .exercises: Library()
        case .weight: MeasurementForm(kind: "Body Weight")
        case .session: WorkoutSheet()
        }
      }
  }
  private func tile(_ title: String, _ symbol: String, _ subtitle: String, _ route: HomeSheet)
    -> some View
  {
    Button {
      sheet = route
    } label: {
      VStack(alignment: .leading, spacing: 4) {
        Image(systemName: symbol).foregroundStyle(palette.accent).frame(width: 36, height: 36)
          .background(palette.accent.opacity(0.11), in: Circle()).padding(.bottom, 4)
        Text(title).font(.subheadline.weight(.semibold))
        Text(subtitle).font(.footnote).foregroundStyle(palette.muted)
      }.frame(minHeight: 84, alignment: .topLeading).card(padding: 14)
    }.buttonStyle(.plain)
  }
}
struct MonthGrid: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @Binding var date: Date
  var body: some View {
    let cal = store.calendar
    let month = cal.dateInterval(of: .month, for: date)?.start ?? date
    let skip = (cal.component(.weekday, from: month) - cal.firstWeekday + 7) % 7
    let count = cal.range(of: .day, in: .month, for: month)?.count ?? 0
    let history = Dictionary(grouping: store.log.history) { cal.startOfDay(for: $0.start) }
    let schedule = Dictionary(grouping: store.log.scheduled) { cal.startOfDay(for: $0.start) }
    VStack(spacing: 16) {
      HStack {
        Button("Previous month", systemImage: "chevron.left") {
          date = cal.date(byAdding: .month, value: -1, to: month) ?? date
        }.labelStyle(.iconOnly)
        Spacer()
        Text(
          date,
          format: cal.isDate(date, equalTo: .now, toGranularity: .year)
            ? .dateTime.month(.wide) : .dateTime.month(.wide).year()
        ).font(.headline)
        Spacer()
        Button("Next month", systemImage: "chevron.right") {
          date = cal.date(byAdding: .month, value: 1, to: month) ?? date
        }.labelStyle(.iconOnly)
      }.foregroundStyle(palette.text)
      LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 10)
      {
        ForEach(0..<7, id: \.self) { i in
          Text(cal.shortStandaloneWeekdaySymbols[(cal.firstWeekday - 1 + i) % 7]).font(.caption)
            .foregroundStyle(palette.muted)
        }
        ForEach(0..<(count + skip), id: \.self) { i in
          if i >= skip, let day = cal.date(byAdding: .day, value: i - skip, to: month) {
            let on = cal.isDate(day, inSameDayAs: date)
            let workouts = history[cal.startOfDay(for: day)] ?? []
            let planned = schedule[cal.startOfDay(for: day)] ?? []
            Button {
              date = day
            } label: {
              VStack(spacing: 2) {
                Text("\(i-skip+1)").font(.subheadline).monospacedDigit().foregroundStyle(
                  !workouts.isEmpty ? palette.onAccent : palette.text
                )
                .frame(width: 30, height: 30).background(
                  !workouts.isEmpty ? palette.accent : Color.clear, in: Circle()
                )
                .overlay(
                  Circle().stroke(on ? palette.accent : Color.clear, lineWidth: 1.5).padding(-2))
                HStack(spacing: 3) {
                  if workouts.count > 1 {
                    ForEach(0..<min(3, workouts.count), id: \.self) { _ in
                      Circle().fill(palette.accent).frame(width: 5, height: 5)
                    }
                  }
                  if !planned.isEmpty {
                    Circle().stroke(palette.accent, lineWidth: 1.4).frame(width: 5, height: 5)
                  }
                }.frame(height: 8).padding(.top, 3)
              }.frame(maxWidth: .infinity, minHeight: 48).contentShape(Rectangle())
            }.accessibilityLabel(day.formatted(date: .complete, time: .omitted))
              .accessibilityValue(
                (workouts.map(\.displayName) + planned.map { "Planned " + $0.displayName }).joined(
                  separator: ", ")
              )
              .accessibilityAddTraits(on ? .isSelected : [])
          } else {
            Color.clear.frame(height: 32)
          }
        }
      }
    }.card()
  }
}

struct CalendarScreen: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @State var date: Date
  @State private var showAll = false
  @State private var filter = "All"
  @State private var schedule = false
  @State private var pastWorkout: SessionEdit?
  @State private var name = ""
  @State private var active = false
  @State private var routineID: UUID?
  @State private var time = Date()
  func inRange(_ item: Session) -> Bool {
    showAll || store.calendar.isDate(item.start, equalTo: date, toGranularity: .month)
  }
  private func isSelected(_ session: Session) -> Bool {
    !showAll && store.calendar.isDate(session.start, inSameDayAs: date)
  }
  private func plannedCard(_ s: Session) -> some View {
    VStack(alignment: .leading, spacing: 10) {
      Text(s.displayName).font(.headline).fixedSize(horizontal: false, vertical: true)
      Text("Planned").font(.caption.weight(.semibold)).foregroundStyle(palette.accent)
      Text(s.start, format: .dateTime.month().day().hour().minute()).foregroundStyle(
        palette.muted)
      HStack {
        Button("Start Workout") {
          store.log.current = store.log.fillingTargets(in: s.repeated(at: .now))
          store.log.scheduled.removeAll { $0.id == s.id }
          active = true
        }.disabled(store.log.current != nil)
        Spacer()
        Button("Remove", role: .destructive) {
          store.log.scheduled.removeAll { $0.id == s.id }
        }
      }
    }.card()
  }
  var body: some View {
    let finished = store.log.history.filter(inRange)
    let planned = store.log.scheduled.filter(inRange).sorted { $0.start < $1.start }
    ScrollView {
      VStack(spacing: 15) {
        if !showAll {
          let stats = store.log.monthStats(date, calendar: store.calendar)
          HStack {
            Counter(title: "Workouts", value: String(stats.workouts))
            Counter(title: "Rest days", value: String(stats.rest))
            Counter(
              title: "Week streak",
              value: String(store.log.weekStats(calendar: store.calendar).streak))
          }
          MonthGrid(date: $date)
          if store.calendar.startOfDay(for: date) <= Date.now {
            Button {
              pastWorkout = SessionEdit(on: date, unit: store.unit, calendar: store.calendar)
            } label: {
              Label(
                "Log Workout · " + date.formatted(.dateTime.month().day()),
                systemImage: "calendar.badge.plus"
              ).frame(maxWidth: .infinity, minHeight: 44)
            }.buttonStyle(.bordered).accessibilityIdentifier("log-past-workout")
          }
        }
        HStack {
          if showAll {
            Text("History").font(.headline)
          } else {
            Text(date, format: .dateTime.month(.wide)).font(.headline)
          }
          Spacer()
          Picker("Status", selection: $filter) {
            ForEach(["All", "Done", "Planned"], id: \.self) { Text($0) }
          }.pickerStyle(.segmented).frame(maxWidth: 225)
        }
        let done = filter == "Planned" ? [] : finished
        let upcoming = filter == "Done" ? [] : planned
        let selected = done.filter(isSelected)
        let scheduled = upcoming.filter(isSelected)
        if !selected.isEmpty || !scheduled.isEmpty {
          Text(date, format: .dateTime.weekday(.wide).month().day()).font(.headline)
            .frame(maxWidth: .infinity, alignment: .leading)
          ForEach(selected) { SessionLink(session: $0) }
          ForEach(scheduled) { plannedCard($0) }
          if selected.count < done.count || scheduled.count < upcoming.count {
            Text("Other days").font(.headline).frame(maxWidth: .infinity, alignment: .leading)
          }
        }
        ForEach(upcoming.filter { !isSelected($0) }) { plannedCard($0) }
        ForEach(done.filter { !isSelected($0) }) { SessionLink(session: $0) }
        if (filter == "Planned" || finished.isEmpty) && (filter == "Done" || planned.isEmpty) {
          ContentUnavailableView(
            "No Workouts Yet", systemImage: "calendar",
            description: Text("Scheduled and completed workouts appear here.")
          ).card()
        }
      }.padding().padding(.bottom, 68)
    }.pageSurface().navigationTitle("Calendar")
      .toolbar {
        ToolbarItemGroup(placement: .primaryAction) {
          Button("Schedule", systemImage: "plus") {
            time = date
            schedule = true
          }
          Button("Toggle history", systemImage: showAll ? "calendar" : "list.bullet") {
            showAll.toggle()
          }
        }
      }.sheet(isPresented: $active) { WorkoutSheet() }
      .sheet(item: $pastWorkout) { draft in
        EditSession(draft) { savedDate in
          date = savedDate
          filter = "All"
        }
      }
      .sheet(isPresented: $schedule) {
        NavigationStack {
          Form {
            Picker("Routine", selection: $routineID) {
              Text("Empty workout").tag(nil as UUID?)
              ForEach(store.log.routines) { Text($0.name).tag(Optional($0.id)) }
            }
            TextField("Workout name", text: $name)
            DatePicker("Date", selection: $time)
          }.pageSurface()
            .navigationTitle("Plan Workout").navigationBarTitleDisplayMode(.inline)
            .toolbar {
              ToolbarItem(placement: .cancellationAction) { Close() }
              ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                  let routine = store.log.routines.first { $0.id == routineID }
                  var next =
                    routine?.session(at: time, overrides: store.log.overrides)
                    ?? Session(start: time)
                  if let newName = name.nonBlank { next.name = newName }
                  store.log.scheduled.append(next)
                  routineID = nil
                  date = time
                  name = ""
                  filter = "All"
                  schedule = false
                }
              }
            }
        }.presentationDetents([.medium])
      }
  }
}
struct SessionLink: View {
  @Environment(\.palette) private var palette
  let session: Session
  var body: some View {
    NavigationLink {
      SessionSummary(session: session)
    } label: {
      VStack(alignment: .leading, spacing: 6) {
        Text(session.displayName).font(.headline).multilineTextAlignment(.leading)
          .fixedSize(horizontal: false, vertical: true)
        Text(
          session.start.formatted(date: .abbreviated, time: .shortened)
            + " · " + setCountLabel(session.completed)
        ).font(.subheadline).foregroundStyle(palette.muted)
      }.card()
    }.buttonStyle(.plain).accessibilityIdentifier("session-" + session.displayName)
  }
}
struct SessionSummary: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @Environment(\.dismiss) var dismiss
  private let snapshot: Session
  init(session: Session) { snapshot = session }
  private var session: Session { store.log.history.first { $0.id == snapshot.id } ?? snapshot }
  @State private var report = false
  @State private var edit: SessionEdit?
  @State private var routine: Routine?
  @State private var start = false
  @State private var delete = false
  @State private var rename = false
  @State private var title = ""
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        if session.displayName.count > 24 {
          Text(session.displayName).font(.title2.bold()).fixedSize(
            horizontal: false, vertical: true)
        }
        ViewThatFits(in: .horizontal) {
          HStack {
            Text(session.start.formatted()).fixedSize().foregroundStyle(palette.muted)
            Spacer()
            editButton.fixedSize()
          }
          VStack(alignment: .leading) {
            Text(session.start.formatted()).foregroundStyle(palette.muted)
            editButton
          }
        }
        WorkoutMetrics(session: session)
        WorkoutRecords(session: session)
        TextField(
          "Workout note",
          text: Binding(
            get: { session.note ?? "" },
            set: { store.log.setSessionNote($0, sessionID: snapshot.id) }), axis: .vertical
        ).card()
        ForEach(session.blocks) { b in
          VStack(alignment: .leading, spacing: 10) {
            SupersetLabel(block: b, blocks: session.blocks)
            MovementLabel(exercise: b.exercise)
            ForEach(b.pinnedAtFinish?.items ?? []) { item in
              Label(item.text, systemImage: "pin").font(.footnote).foregroundStyle(palette.muted)
            }
            LoggedSets(block: b, unit: b.loggedWeightUnit ?? session.loggedUnit ?? store.unit)
            SavedNoteFields(location: .workout(session: snapshot.id, block: b.id))
          }.card()
        }
        Button("Prepare ChatGPT Review", systemImage: "square.and.arrow.up") { report = true }
          .buttonStyle(.bordered)
        Button("Save as Routine", systemImage: "doc.badge.plus") { routine = Routine.from(session) }
        Button("Repeat Workout") {
          store.log.current = session.repeated(
            at: .now, keepingEffort: store.log.settings.options.autofillPrevious)
          start = true
        }.buttonStyle(.borderedProminent).disabled(store.log.current != nil)
      }.padding()
    }.pageSurface().navigationTitle(
      session.displayName.count > 24 ? "Workout" : session.displayName
    )
    .navigationBarTitleDisplayMode(.inline).sheet(isPresented: $start) { WorkoutSheet() }
    .sheet(isPresented: $report) { ReportView(workouts: [session]) }
    .sheet(item: $edit) { EditSession($0) }
    .sheet(item: $routine) { RoutineEditor(draft: $0) }
    .toolbar {
      Button("Rename Workout", systemImage: "pencil") {
        title = session.displayName
        rename = true
      }.accessibilityIdentifier("rename-workout")
      Button("Delete", systemImage: "trash", role: .destructive) { delete = true }
        .accessibilityIdentifier("delete-workout")
    }
    .alert("Rename workout", isPresented: $rename) {
      TextField("Workout name", text: $title)
      Button("Cancel", role: .cancel) {}
      Button("Save") {
        if let index = store.log.history.firstIndex(where: { $0.id == snapshot.id }) {
          store.log.history[index].name = title.nonBlank ?? "Quick Workout"
        }
      }.disabled(title.nonBlank == nil)
    } message: {
      Text("Only this entry in your history will change.")
    }
    .alert("Delete workout?", isPresented: $delete) {
      Button("Cancel", role: .cancel) {}
      Button("Delete Workout", role: .destructive) {
        // The live session reads history. Use the original ID throughout the mutation.
        var journal = store.log
        journal.deleteWorkout(id: snapshot.id)
        do {
          try store.replaceJournal(journal)
          dismiss()
        } catch {
          store.message = "Couldn’t delete this workout. Your history is unchanged."
        }
      }
    } message: {
      Text(
        "This will permanently remove “\(session.displayName.prefix(55))” from \(session.start.formatted(date: .abbreviated, time: .standard)) and its notes. Pinned notes will stay."
      )
    }
  }

  private var editButton: some View {
    Button("Edit Workout") { edit = SessionEdit(editing: session) }
      .frame(minHeight: 44).accessibilityIdentifier("edit-workout")
  }
}

/// Keep every set's numbers in the same column, including in the import preview.
struct LoggedSets: View {
  @Environment(\.palette) private var palette
  @Environment(\.dynamicTypeSize) private var size
  let block: Block
  let unit: Unit
  private var effort: Bool { block.sets.contains { $0.rpe != nil } }
  private var metric: Metric { block.exercise.metric }

  var body: some View {
    VStack(spacing: 0) {
      if !size.isAccessibilitySize {
        row(nil, label: "Set")
          .font(.caption.weight(.medium)).foregroundStyle(palette.muted)
        Divider()
      }
      ForEach(Array(block.sets.enumerated()), id: \.element.id) { i, entry in
        let title = "Set \(i + 1)"
        if size.isAccessibilitySize {
          VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.headline)
            Text(entry.summary(unit)).monospacedDigit()
          }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
        } else {
          row(entry, label: entry.type == .normal ? "\(i + 1)" : entry.type.title)
            .font(.body.monospacedDigit())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title + ", " + entry.summary(unit))
        }
      }
    }
  }
  private func row(_ entry: Entry?, label: String) -> some View {
    HStack(spacing: 8) {
      Text(label).frame(maxWidth: .infinity, alignment: .leading).foregroundStyle(palette.muted)
      if metric.weight {
        cell(entry.map { display(unit.display($0.kg)) } ?? "Weight (\(unit.rawValue))")
      }
      if metric.distance { cell(entry.map { display($0.meters) } ?? "Meters") }
      if metric.repsRequired { cell(entry.map { block.repLabel($0) } ?? block.repColumn) }
      if metric.timeRequired { cell(entry.map { clock($0.seconds) } ?? "Time") }
      if effort { cell(entry.map { $0.rpe.map(display) ?? "—" } ?? "RPE") }
    }.padding(.vertical, 6).frame(minHeight: entry == nil ? 26 : 34)
  }

  private func cell(_ text: String) -> some View {
    Text(text).lineLimit(1).minimumScaleFactor(0.7)
      .frame(maxWidth: .infinity, alignment: .trailing)
  }
}
