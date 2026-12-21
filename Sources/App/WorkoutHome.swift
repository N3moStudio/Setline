import SwiftUI

private enum HomeSheet: String, Identifiable {
  case settings, exercises, weight, session
  var id: String { rawValue }
}
struct WorkoutHome: View {
  @Environment(Store.self) var store
  @State private var sheet: HomeSheet?
  @State private var date = Date()
  var body: some View {
    let stats = store.log.weekStats(calendar: store.calendar)
    let weight = store.log.measurements.first {
      $0.kind == "Body Weight" && store.calendar.isDateInToday($0.when)
    }
    ScrollView {
      VStack(alignment: .leading, spacing: 24) {
        HStack(spacing: 12) {
          Counter(title: "Total Workouts", value: String(store.log.history.count))
          Counter(title: "This Week", value: String(stats.count))
          Counter(title: "Week Streak", value: String(stats.streak))
        }
        VStack(alignment: .leading, spacing: 12) {
          VStack(alignment: .leading, spacing: 5) {
            Text(store.log.current?.name ?? "Quick Workout").font(.title3.weight(.semibold))
            Text(
              store.log.current == nil
                ? "Choose exercises as you go." : "Your workout is in progress."
            ).font(.subheadline).foregroundStyle(.secondary)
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
          HStack(spacing: 12) {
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
        if !store.log.history.isEmpty {
          Text("Recent Workouts").font(.headline)
          ForEach(store.log.history.prefix(5)) { s in SessionLink(session: s) }
        }
      }.padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 86)
    }.navigationTitle("Workout")
      .toolbar {
        ToolbarItem(placement: .primaryAction) {
          Button("Settings", systemImage: "gearshape") { sheet = .settings }.foregroundStyle(
            .primary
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
        Image(systemName: symbol).foregroundStyle(Color.sky).frame(width: 36, height: 36)
          .background(Color.sky.opacity(0.11), in: Circle()).padding(.bottom, 4)
        Text(title).font(.subheadline.weight(.semibold))
        Text(subtitle).font(.footnote).foregroundStyle(.secondary)
      }.frame(minHeight: 84, alignment: .topLeading).card(padding: 14)
    }.buttonStyle(.plain)
  }
}
struct MonthGrid: View {
  @Environment(Store.self) var store
  @Binding var date: Date
  var body: some View {
    let cal = store.calendar
    let month = cal.dateInterval(of: .month, for: date)?.start ?? date
    let skip = (cal.component(.weekday, from: month) - cal.firstWeekday + 7) % 7
    let count = cal.range(of: .day, in: .month, for: month)?.count ?? 0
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
      }.foregroundStyle(.primary)
      LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 10)
      {
        ForEach(0..<7, id: \.self) { i in
          Text(cal.shortStandaloneWeekdaySymbols[(cal.firstWeekday - 1 + i) % 7]).font(.caption)
            .foregroundStyle(.secondary)
        }
        ForEach(0..<(count + skip), id: \.self) { i in
          if i >= skip, let day = cal.date(byAdding: .day, value: i - skip, to: month) {
            let on = cal.isDate(day, inSameDayAs: date)
            let logged = store.log.history.contains { cal.isDate($0.start, inSameDayAs: day) }
            let planned = store.log.scheduled.contains { cal.isDate($0.start, inSameDayAs: day) }
            Button {
              date = day
            } label: {
              Text("\(i-skip+1)").monospacedDigit().foregroundStyle(on ? Color.sky : Color.primary)
                .frame(width: 32, height: 32).overlay(
                  Circle().stroke(on ? Color.sky : .clear, lineWidth: 1.5)
                )
                .overlay(alignment: .bottom) {
                  if logged || planned {
                    Circle().fill(logged ? Color.green : Color.sky).frame(width: 5, height: 5)
                      .offset(y: 4)
                  }
                }
                .frame(maxWidth: .infinity, minHeight: 38)
            }.accessibilityLabel(day.formatted(date: .complete, time: .omitted))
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
  @Environment(Store.self) var store
  @State var date: Date
  @State private var showAll = false
  @State private var filter = "All"
  @State private var schedule = false
  @State private var name = ""
  @State private var active = false
  @State private var time = Date()
  func inRange(_ item: Session) -> Bool {
    showAll || store.calendar.isDate(item.start, equalTo: date, toGranularity: .month)
  }
  var body: some View {
    let finished = store.log.history.filter(inRange)
    let planned = store.log.scheduled.filter(inRange).sorted { $0.start < $1.start }
    ScrollView {
      VStack(spacing: 15) {
        if !showAll { MonthGrid(date: $date) }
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
        if filter != "Done" {
          ForEach(planned) { s in
            VStack(alignment: .leading, spacing: 10) {
              Text(s.name).font(.headline)
              Text(s.start, format: .dateTime.month().day().hour().minute()).foregroundStyle(
                .secondary)
              HStack {
                Button("Start Workout") {
                  store.log.current = s.repeated(at: .now)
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
        }
        if filter != "Planned" { ForEach(finished) { s in SessionLink(session: s) } }
        if (filter == "Planned" || finished.isEmpty) && (filter == "Done" || planned.isEmpty) {
          ContentUnavailableView(
            "No Workouts Yet", systemImage: "calendar",
            description: Text("Scheduled and completed workouts appear here.")
          ).card()
        }
      }.padding()
    }.navigationTitle("Calendar")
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
      .sheet(isPresented: $schedule) {
        NavigationStack {
          Form {
            TextField("Workout name", text: $name)
            DatePicker("Date", selection: $time)
          }
          .navigationTitle("Plan Workout").navigationBarTitleDisplayMode(.inline)
          .toolbar {
            ToolbarItem(placement: .cancellationAction) { Close() }
            ToolbarItem(placement: .confirmationAction) {
              Button("Save") {
                store.log.scheduled.append(
                  Session(start: time, name: name.isEmpty ? "Workout" : name))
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
  let session: Session
  var body: some View {
    NavigationLink {
      SessionSummary(session: session)
    } label: {
      VStack(alignment: .leading, spacing: 6) {
        Text(session.name).font(.headline)
        Text(
          session.start.formatted(date: .abbreviated, time: .shortened)
            + " · \(session.completed) sets"
        ).font(.subheadline).foregroundStyle(.secondary)
      }.card()
    }.buttonStyle(.plain)
  }
}
struct SessionSummary: View {
  @Environment(Store.self) var store
  @Environment(\.dismiss) var dismiss
  let session: Session
  @State private var start = false
  @State private var delete = false
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        Text(session.start.formatted()).foregroundStyle(.secondary)
        ForEach(session.blocks) { b in
          VStack(alignment: .leading, spacing: 10) {
            MovementLabel(exercise: b.exercise)
            ForEach(b.sets) { s in
              let unit = session.loggedUnit ?? store.unit
              let values = [
                s.kg > 0 ? display(unit.display(s.kg)) + " " + unit.rawValue : nil,
                s.reps > 0 ? "\(s.reps) reps" : nil, s.meters > 0 ? display(s.meters) + " m" : nil,
                s.seconds > 0 ? clock(s.seconds) : nil,
              ]
              Text(
                (s.warmup ? "Warm-up · " : "") + values.compactMap { $0 }.joined(separator: " · ")
              ).font(.subheadline).monospacedDigit()
            }
          }.card()
        }
        Button("Repeat Workout") {
          store.log.current = session.repeated(at: .now)
          start = true
        }.buttonStyle(.borderedProminent).disabled(store.log.current != nil)
      }.padding()
    }.navigationTitle(session.name).sheet(isPresented: $start) { WorkoutSheet() }
      .toolbar { Button("Delete", systemImage: "trash", role: .destructive) { delete = true } }
      .confirmationDialog("Delete workout?", isPresented: $delete) {
        Button("Delete Workout", role: .destructive) {
          store.log.history.removeAll { $0.id == session.id }
          dismiss()
        }
      }
  }
}
