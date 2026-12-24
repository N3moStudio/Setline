import Charts
import SwiftUI

enum Insight: String {
  case sets = "Sets by muscle"
  case chart = "Weekly comparison"
  case body = "Weekly body map"
  case main = "Most used exercises"
  case records = "Personal records"
  case month = "Monthly report"
  var icon: String {
    switch self {
    case .sets: "chart.bar"
    case .chart: "chart.bar.xaxis"
    case .body: "figure.stand"
    case .main: "dumbbell"
    case .records: "medal"
    case .month: "doc.text"
    }
  }
}

struct TrainingInsights: View {
  @Environment(Store.self) var store
  @Environment(\.palette) var palette
  var body: some View {
    let now = Date.now
    let today = store.calendar.startOfDay(for: now)
    let start = store.calendar.date(byAdding: .day, value: -6, to: today) ?? today
    let items = store.log.history.filter { $0.start >= start && $0.start <= now }
    VStack(alignment: .leading, spacing: 12) {
      Text("Last 7 days").font(.headline)
      WeekDiagram(start: start, items: items).card()
      Text("Advanced statistics").font(.headline).padding(.top, 8)
      group("Workout progress", options: [.records, .main, .month])
      group("Muscle balance", options: [.body, .sets, .chart])
    }
  }

  private func group(_ heading: String, options: [Insight]) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Text(heading).font(.subheadline.weight(.semibold)).foregroundStyle(palette.muted)
        .padding(.bottom, 4).accessibilityAddTraits(.isHeader)
      ForEach(options, id: \.self) { option in
        if option != options.first { Divider().padding(.leading, 36) }
        NavigationLink {
          InsightDetail(kind: option)
        } label: {
          HStack(spacing: 10) {
            Image(systemName: option.icon).frame(width: 26).foregroundStyle(palette.accent)
            Text(option.rawValue).multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(palette.muted)
          }.frame(minHeight: 46).contentShape(Rectangle())
        }.buttonStyle(.plain)
      }
    }.card(padding: 14)
  }
}

private struct WeekDiagram: View {
  @Environment(Store.self) var store
  @Environment(\.palette) var palette
  let start: Date
  let items: [Session]
  @State private var day: Date?
  var body: some View {
    let cal = store.calendar
    let selected = day.map { d in items.filter { cal.isDate(d, inSameDayAs: $0.start) } } ?? items
    let muscles = selected.reduce(into: Set<String>()) { $0.formUnion($1.muscles) }
    VStack(spacing: 14) {
      HStack(spacing: 4) {
        ForEach(0..<7, id: \.self) { n in
          if let date = cal.date(byAdding: .day, value: n, to: start) {
            let active = items.contains { cal.isDate($0.start, inSameDayAs: date) }
            Button {
              day = day == date ? nil : date
            } label: {
              VStack(spacing: 4) {
                Text(date, format: .dateTime.weekday(.narrow)).font(.caption)
                Text(date, format: .dateTime.day()).font(.subheadline.bold())
                Circle().fill(active ? palette.accent : Color.clear).frame(width: 5, height: 5)
              }.frame(maxWidth: .infinity, minHeight: 54)
                .background(
                  palette.accent.opacity(day == date ? 0.26 : 0.07),
                  in: RoundedRectangle(cornerRadius: 10))
            }.buttonStyle(.plain).accessibilityLabel(
              date.formatted(date: .complete, time: .omitted))
          }
        }
      }
      MuscleMap(muscles: muscles).frame(height: 260)
      Text(muscles.isEmpty ? "No working sets logged" : muscles.sorted().joined(separator: " · "))
        .font(.footnote).foregroundStyle(palette.muted)
        .multilineTextAlignment(.center)
    }.onChange(of: start) { _, _ in day = nil }
  }
}

private struct InsightDetail: View {
  @Environment(Store.self) var store
  @Environment(\.palette) var palette
  let kind: Insight
  @State private var date = Date()
  @State private var report = false
  @State private var item: Exercise?
  private var period: Period { kind == .month ? .month : .week }
  private func snapshot(_ start: Date) -> Journal {
    let end =
      store.calendar.date(byAdding: period == .week ? .weekOfYear : .month, value: 1, to: start)
      ?? date
    return Journal(history: store.log.history.filter { $0.start >= start && $0.start < end })
  }
  var body: some View {
    let cal = store.calendar
    let start = period.start(date, calendar: cal)
    let component: Calendar.Component = period == .month ? .month : .weekOfYear
    let prev = cal.date(byAdding: component, value: -1, to: start) ?? start
    let selected = snapshot(start)
    ScrollView {
      VStack(alignment: .leading, spacing: 15) {
        if kind == .main || kind == .records {
          ranking
        } else {
          HStack {
            Button("Previous", systemImage: "chevron.left") { date = prev }.labelStyle(.iconOnly)
            Spacer()
            if period == .month {
              Text(start, format: .dateTime.month(.wide).year())
            } else {
              Text("Week of " + start.formatted(date: .abbreviated, time: .omitted))
            }
            Spacer()
            Button("Next", systemImage: "chevron.right") {
              date = cal.date(byAdding: component, value: 1, to: start) ?? date
            }
            .labelStyle(.iconOnly).disabled(start >= period.start(.now, calendar: cal))
          }.font(.headline)
          if kind == .body { WeekDiagram(start: start, items: selected.history).card() }
          if kind == .month {
            HStack {
              Counter(title: "Workouts", value: String(selected.history.count))
              Counter(
                title: "Hours",
                value: display(selected.history.reduce(0) { $0 + $1.duration } / 3600))
              Counter(title: "Sets", value: String(selected.history.flatMap(\.working).count))
            }
            Button("Review Month", systemImage: "square.and.arrow.up") { report = true }.disabled(
              selected.history.isEmpty)
            ForEach(selected.history) { SessionLink(session: $0) }
          } else {
            distribution(selected, previous: snapshot(prev))
          }
        }
      }.padding().padding(.bottom, 60)
    }.pageSurface().navigationTitle(kind.rawValue).navigationBarTitleDisplayMode(.inline)
      .sheet(isPresented: $report) { ReportView(workouts: selected.history) }
      .sheet(item: $item) { ExerciseDetails(item: $0) }
  }
  private var ranking: some View {
    let options = store.log.tracked.sorted {
      store.log.weightStats($0.id).count > store.log.weightStats($1.id).count
    }
    let visible = options.filter { kind == .main || store.log.weightStats($0.id).top > 0 }
    return VStack {
      if visible.isEmpty { ContentUnavailableView("No records yet", systemImage: kind.icon) }
      ForEach(visible) { exercise in
        let stats = store.log.weightStats(exercise.id)
        Button {
          item = exercise
        } label: {
          HStack {
            MovementLabel(exercise: exercise)
            Spacer()
            Text(
              kind == .main
                ? "\(stats.count) workouts"
                : display(store.unit.display(stats.top)) + " " + store.unit.rawValue
            )
            .font(.footnote).foregroundStyle(palette.accent)
          }.card()
        }.buttonStyle(.plain)
      }
    }
  }
  private func distribution(_ journal: Journal, previous: Journal) -> some View {
    let counts = Dictionary(uniqueKeysWithValues: journal.muscleSets(since: .distantPast))
    let prior = Dictionary(uniqueKeysWithValues: previous.muscleSets(since: .distantPast))
    let keys = Set(Exercise.muscles).union(counts.keys).union(prior.keys).sorted()
    return VStack(spacing: 14) {
      if kind == .chart {
        Text("Working sets · Selected week vs. previous week").font(.subheadline)
        Chart(keys.filter { counts[$0] != nil || prior[$0] != nil }, id: \.self) { key in
          BarMark(x: .value("Sets", counts[key] ?? 0), y: .value("Muscle", key)).position(
            by: .value("Week", "Selected week")
          ).foregroundStyle(palette.accent)
          BarMark(x: .value("Sets", prior[key] ?? 0), y: .value("Muscle", key)).position(
            by: .value("Week", "Previous week")
          ).foregroundStyle(palette.muted.opacity(0.5))
        }.frame(height: max(128, CGFloat(Set(counts.keys).union(prior.keys).count) * 38))
      }
      LabeledContent("Total working sets", value: "\(journal.history.flatMap(\.working).count)")
        .font(.headline)
      Text("Counts use the primary muscle. The body map also highlights secondary muscles.").font(
        .footnote
      ).foregroundStyle(palette.muted)
      ForEach(keys, id: \.self) { key in
        HStack {
          Text(key)
          Spacer()
          Text("\(counts[key] ?? 0)").bold()
          if kind == .chart { Text("vs \(prior[key] ?? 0)").foregroundStyle(palette.muted) }
        }
      }
    }.card()
  }
}
