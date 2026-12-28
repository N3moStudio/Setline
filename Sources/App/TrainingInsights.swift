import Charts
import SwiftUI

private enum Insight: String, CaseIterable {
  case sets = "Set count per muscle group"
  case chart = "Muscle distribution (Chart)"
  case body = "Muscle distribution (Body)"
  case main = "Main exercises"
  case records = "Personal records"
  case month = "Monthly report"

  var icon: String {
    switch self {
    case .sets: "chart.xyaxis.line"
    case .chart: "hexagon"
    case .body: "figure.stand"
    case .main: "dumbbell"
    case .records: "medal"
    case .month: "doc.text"
    }
  }

  var summary: String {
    switch self {
    case .sets: "See how many sets you logged for each muscle."
    case .chart: "Compare muscle groups across two weeks."
    case .body: "See a weekly heat map of the muscles you trained."
    case .main: "Find the exercises you do most often."
    case .records: "See your heaviest lifts and best rep counts."
    case .month: "Review your workouts and totals for the month."
    }
  }
}

struct TrainingInsights: View {
  @Environment(Store.self) private var store
  @Environment(\.palette) private var palette
  @State private var day: Date?

  var body: some View {
    let now = Date.now
    let today = store.calendar.startOfDay(for: now)
    let start = store.calendar.date(byAdding: .day, value: -6, to: today) ?? today
    let items = store.log.history.filter { $0.start >= start && $0.start <= now }
    VStack(alignment: .leading, spacing: 0) {
      Text("Last 7 days").font(.headline).padding(.bottom, 12)
      WeekDiagram(start: start, items: items, day: $day)
      Text("Advanced statistics").font(.title3.weight(.semibold))
        .padding(.top, 30).padding(.bottom, 8).accessibilityAddTraits(.isHeader)
      ForEach(Insight.allCases, id: \.self) { option in
        NavigationLink {
          InsightDetail(kind: option)
        } label: {
          HStack(spacing: 14) {
            if option == .chart {
              RadarIcon().stroke(palette.text, lineWidth: 1.35)
                .frame(width: 22, height: 22).frame(width: 24).accessibilityHidden(true)
            } else {
              Image(systemName: option.icon).font(.title3).foregroundStyle(palette.text)
                .frame(width: 24).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 4) {
              Text(option.rawValue).font(.body.weight(.medium))
              Text(option.summary).font(.subheadline).foregroundStyle(palette.muted)
                .fixedSize(horizontal: false, vertical: true)
            }.multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.medium))
              .foregroundStyle(palette.muted).accessibilityHidden(true)
          }.padding(.vertical, 14).frame(minHeight: 82).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier(option.rawValue)
        Divider().padding(.horizontal, -16)
      }
    }
  }
}

private struct WeekDiagram: View {
  @Environment(Store.self) private var store
  @Environment(\.palette) private var palette
  let start: Date
  let items: [Session]
  @Binding var day: Date?
  @State private var enlarging = false

  var body: some View {
    let cal = store.calendar
    let selected = day.map { d in items.filter { cal.isDate(d, inSameDayAs: $0.start) } } ?? items
    let heat = MuscleHeat(selected)
    VStack(spacing: 14) {
      HStack(spacing: 2) {
        ForEach(0..<7, id: \.self) { n in
          if let date = cal.date(byAdding: .day, value: n, to: start) {
            let active = items.contains { cal.isDate($0.start, inSameDayAs: date) }
            Button {
              day = day == date ? nil : date
            } label: {
              VStack(spacing: 4) {
                Text(date, format: .dateTime.weekday(.narrow)).font(.caption)
                Text(date, format: .dateTime.day()).font(.subheadline.bold())
                  .lineLimit(1).minimumScaleFactor(0.6)
                Circle().fill(active ? palette.accent : Color.clear).frame(width: 5, height: 5)
              }.frame(maxWidth: .infinity, minHeight: 54)
                .background(
                  day == date ? palette.accent.opacity(0.24) : Color.clear,
                  in: RoundedRectangle(cornerRadius: 12)
                )
                .contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel(
              date.formatted(date: .complete, time: .omitted)
            )
            .accessibilityValue(active ? "Workout" : "No workout")
            .accessibilityAddTraits(day == date ? .isSelected : [])
          }
        }
      }
      Button {
        enlarging = true
      } label: {
        MuscleMap(muscles: heat.muscles, heat: heat).frame(height: 260)
          .contentShape(Rectangle())
      }.buttonStyle(.plain).accessibilityHint("Enlarge the muscle map")
      if heat.muscles.isEmpty {
        Text("No working sets logged").font(.footnote).foregroundStyle(palette.muted)
      } else {
        HStack(spacing: 8) {
          Text("Fewer sets")
          LinearGradient(
            colors: [Color.blue.opacity(0.35), Color.blue], startPoint: .leading,
            endPoint: .trailing
          )
          .frame(width: 92, height: 5).clipShape(Capsule())
          Text("More sets")
        }.font(.caption).foregroundStyle(palette.muted).accessibilityHidden(true)
        Text(heat.muscles.sorted().joined(separator: " · ")).font(.footnote)
          .foregroundStyle(palette.muted).multilineTextAlignment(.center)
      }
      if day != nil {
        Button("Show full week") { day = nil }.font(.subheadline).frame(minHeight: 44)
      }
    }.onChange(of: start) { _, _ in day = nil }
      .sheet(isPresented: $enlarging) { WorkedMuscles(muscles: heat.muscles, heat: heat) }
  }
}

private struct InsightDetail: View {
  @Environment(Store.self) private var store
  @Environment(\.palette) private var palette
  @Environment(\.dynamicTypeSize) private var type
  let kind: Insight
  @State private var date = Date()
  @State private var day: Date?
  @State private var report = false
  @State private var item: Exercise?
  private var period: Period { kind == .month ? .month : .week }

  var body: some View {
    ScrollView {
      if kind == .main || kind == .records {
        ranking.padding()
      } else {
        timeline.padding()
      }
    }.safeAreaPadding(.bottom, 60)
      .pageSurface().navigationTitle(kind.rawValue).navigationBarTitleDisplayMode(.inline)
      .sheet(item: $item) { ExerciseDetails(item: $0) }
  }

  private var timeline: some View {
    let cal = store.calendar
    let start = period.start(date, calendar: cal)
    let component: Calendar.Component = period == .month ? .month : .weekOfYear
    let prev = cal.date(byAdding: component, value: -1, to: start) ?? start
    let sessions = store.log.completedSessions(in: period, containing: start, calendar: cal)
    return VStack(alignment: .leading, spacing: 16) {
      HStack {
        Button {
          date = prev
        } label: {
          Image(systemName: "chevron.left").frame(width: 44, height: 44)
        }.accessibilityLabel("Previous")
        Spacer()
        if period == .month {
          Text(start, format: .dateTime.month(.wide).year())
        } else {
          Text("Week of " + start.formatted(date: .abbreviated, time: .omitted))
        }
        Spacer()
        Button {
          date = cal.date(byAdding: component, value: 1, to: start) ?? date
        } label: {
          Image(systemName: "chevron.right").frame(width: 44, height: 44)
        }.accessibilityLabel("Next").disabled(start >= period.start(.now, calendar: cal))
      }.font(.headline).multilineTextAlignment(.center)
      if kind == .month {
        monthlyReport(sessions)
      } else {
        if kind == .body {
          WeekDiagram(start: start, items: sessions, day: $day)
        }
        let active =
          day.map { d in sessions.filter { cal.isDate(d, inSameDayAs: $0.start) } } ?? sessions
        let prior =
          kind == .chart
          ? store.log.completedSessions(in: .week, containing: prev, calendar: cal) : []
        MuscleTotals(sessions: active, prior: prior, compare: kind == .chart)
      }
    }.sheet(isPresented: $report) { ReportView(workouts: sessions) }
  }

  @ViewBuilder
  private func monthlyReport(_ sessions: [Session]) -> some View {
    let hours = sessions.reduce(0) { $0 + $1.duration } / 3600
    let load = sessions.reduce(0) { $0 + store.log.load(for: $1) }
    let sets = sessions.reduce(0) { $0 + $1.working.count }
    let reps = sessions.reduce(0) { $0 + $1.totalReps }
    let days = Set(sessions.map { store.calendar.startOfDay(for: $0.start) }).count
    let cols = type.isAccessibilitySize ? 1 : 3
    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: cols)) {
      Counter(title: "Workouts", value: String(sessions.count))
      Counter(title: "Active days", value: String(days))
      Counter(title: "Hours", value: display(hours))
      Counter(title: "Sets", value: String(sets))
      Counter(title: "Reps", value: String(reps))
      Counter(title: "Volume (\(store.unit.rawValue))", value: display(store.unit.display(load)))
    }
    if sessions.isEmpty {
      Text("No workouts this month.").foregroundStyle(palette.muted)
    } else {
      Button("Review Month", systemImage: "square.and.arrow.up") { report = true }.frame(
        minHeight: 44)
      ForEach(sessions) { SessionLink(session: $0) }
    }
  }

  private var ranking: some View {
    let visible = store.log.exerciseRanks.filter {
      kind == .main || $0.heaviest > 0 || $0.mostReps > 0
    }
    return LazyVStack(alignment: .leading, spacing: 0) {
      if visible.isEmpty {
        ContentUnavailableView(
          kind == .main ? "No exercises logged" : "No records yet", systemImage: kind.icon)
      }
      ForEach(visible) { rank in
        Button {
          item = rank.exercise
        } label: {
          let unit = store.log.settings.weightUnit(for: rank.exercise)
          let record =
            rank.mostReps > 0
            ? (rank.mostReps == 1 ? "1 rep" : "\(rank.mostReps) reps")
              + (rank.repsPerSide ? " per side" : "")
            : display(unit.display(rank.heaviest)) + " " + unit.rawValue
          let stacked =
            type.isAccessibilitySize || (kind != .main && rank.repsPerSide && type >= .xxLarge)
          let layout =
            stacked
            ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
          layout {
            MovementLabel(exercise: rank.exercise)
            if !stacked { Spacer() }
            Text(
              kind == .main
                ? (rank.count == 1 ? "1 workout" : "\(rank.count) workouts")
                : record
            )
            .font(.subheadline).monospacedDigit().foregroundStyle(palette.accent)
            .multilineTextAlignment(stacked ? .leading : .trailing)
            .fixedSize(horizontal: !stacked, vertical: true)
          }.padding(.vertical, 12).frame(maxWidth: .infinity, alignment: .leading).contentShape(
            Rectangle())
        }.buttonStyle(.plain)
        Divider()
      }
    }
  }
}

private struct MuscleTotals: View {
  @Environment(\.palette) private var palette
  @Environment(\.dynamicTypeSize) private var type
  let sessions: [Session]
  let prior: [Session]
  let compare: Bool
  @State private var bars = false

  var body: some View {
    let counts = Dictionary(
      uniqueKeysWithValues: Journal(history: sessions).muscleSets(since: .distantPast))
    let old = Dictionary(
      uniqueKeysWithValues: Journal(history: prior).muscleSets(since: .distantPast))
    let all = Set(Exercise.muscles).union(counts.keys).union(old.keys)
    let keys = all.sorted {
      let a = counts[$0, default: 0]
      let b = counts[$1, default: 0]
      return a == b ? $0 < $1 : a > b
    }
    let peak = max(1, counts.values.max() ?? 0)
    VStack(alignment: .leading, spacing: 12) {
      if compare {
        comparison(selected: counts, previous: old, keys: keys)
      }
      LabeledContent("Total working sets", value: "\(counts.values.reduce(0, +))")
        .font(.headline)
      Text(
        "Each set counts toward its primary muscle. The body map also includes secondary muscles."
      )
      .font(.footnote).foregroundStyle(palette.muted)
      if compare && !type.isAccessibilitySize {
        HStack(spacing: 10) {
          Text("Muscle")
          Spacer()
          Text("Selected").frame(minWidth: 62, alignment: .trailing)
          Text("Previous").frame(minWidth: 62, alignment: .trailing)
        }.font(.caption.weight(.medium)).foregroundStyle(palette.muted)
      }
      ForEach(keys, id: \.self) { key in
        Divider()
        let stacked = type.isAccessibilitySize && compare
        let layout =
          stacked
          ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
          : AnyLayout(HStackLayout(spacing: 10))
        layout {
          Text(key)
          if !stacked { Spacer() }
          if !compare && !type.isAccessibilitySize {
            ProgressView(value: Double(counts[key, default: 0]), total: Double(peak))
              .frame(maxWidth: 140).accessibilityHidden(true)
          }
          if stacked {
            Text("Selected week · " + setCountLabel(counts[key, default: 0])).font(.subheadline)
            Text("Previous week · " + setCountLabel(old[key, default: 0])).font(.subheadline)
              .foregroundStyle(palette.muted)
          } else {
            Text("\(counts[key, default: 0])").fontWeight(.medium)
              .frame(minWidth: compare ? 62 : 34, alignment: .trailing)
            if compare {
              Text("\(old[key, default: 0])").foregroundStyle(palette.muted)
                .frame(minWidth: 62, alignment: .trailing)
            }
          }
        }.monospacedDigit().accessibilityElement(children: .ignore)
          .accessibilityLabel(key)
          .accessibilityValue(
            setCountLabel(counts[key, default: 0])
              + (compare ? ", previous week " + setCountLabel(old[key, default: 0]) : ""))
      }
    }
  }

  @ViewBuilder
  private func comparison(selected: [String: Int], previous: [String: Int], keys: [String])
    -> some View
  {
    let model = MuscleComparison(selected: selected, previous: previous)
    if !type.isAccessibilitySize {
      Picker("Chart style", selection: $bars) {
        Text("Radar").tag(false)
        Text("Bars").tag(true)
      }.pickerStyle(.segmented)
    }
    let legend =
      type.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 16))
    legend {
      Label("Selected week", systemImage: "circle.fill").foregroundStyle(palette.accent)
      Label("Previous week", systemImage: "circle").foregroundStyle(palette.muted)
    }.font(.subheadline).frame(maxWidth: .infinity)
    Group {
      if bars || type.isAccessibilitySize {
        let active = keys.filter { selected[$0] != nil || previous[$0] != nil }
        if !active.isEmpty {
          Chart(active, id: \.self) { key in
            BarMark(x: .value("Sets", selected[key] ?? 0), y: .value("Muscle", key))
              .position(by: .value("Week", "Selected week")).foregroundStyle(palette.accent)
            BarMark(x: .value("Sets", previous[key] ?? 0), y: .value("Muscle", key))
              .position(by: .value("Week", "Previous week")).foregroundStyle(
                palette.muted.opacity(0.7))
          }.frame(height: max(120, CGFloat(active.count) * 48))
        }
      } else {
        WeeklyRadar(model: model).frame(height: 264)
      }
    }.accessibilityIdentifier("weekly-muscle-chart")
    if model.maximum == 0 {
      Text("No working sets in either week.").foregroundStyle(palette.muted)
        .frame(maxWidth: .infinity)
    } else if !bars && !type.isAccessibilitySize {
      Text("Outer ring · \(setCountLabel(model.maximum))").font(.footnote)
        .foregroundStyle(palette.muted).frame(maxWidth: .infinity)
    }
  }
}

private struct RadarGrid {
  let axes: Int
  let center: CGPoint
  let radius: CGFloat
  func point(_ i: Int, scale: CGFloat = 1, label: Bool = false) -> CGPoint {
    let angle = 2 * CGFloat.pi * CGFloat(i) / CGFloat(axes)
    let x = center.x + sin(angle) * (scale * radius + (label ? 28 : 0))
    let y = center.y - cos(angle) * (scale * radius + (label ? 16 : 0))
    return CGPoint(x: x, y: y)
  }

  func ring(_ scale: (Int) -> CGFloat) -> Path {
    var path = Path()
    for i in 0..<axes {
      let p = point(i, scale: scale(i))
      if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
    }
    path.closeSubpath()
    return path
  }
  var spokes: Path {
    var path = Path()
    for i in 0..<axes {
      path.move(to: center)
      path.addLine(to: point(i))
    }
    return path
  }
}

private struct RadarIcon: Shape {
  func path(in rect: CGRect) -> Path {
    let grid = RadarGrid(
      axes: 5, center: CGPoint(x: rect.midX, y: rect.midY),
      radius: min(rect.width, rect.height) / 2)
    var path = grid.spokes
    path.addPath(grid.ring { _ in 1 })
    path.addPath(grid.ring { $0.isMultiple(of: 2) ? 0.62 : 0.45 })
    return path
  }
}

private struct WeeklyRadar: View {
  @Environment(\.palette) private var palette
  let model: MuscleComparison
  var body: some View {
    GeometryReader { proxy in
      let size = proxy.size
      let grid = RadarGrid(
        axes: model.axes.count, center: CGPoint(x: size.width / 2, y: size.height / 2),
        radius: max(1, min(size.width - 126, size.height - 54) / 2))
      let peak = CGFloat(max(1, model.maximum))
      let current = grid.ring { CGFloat(model.axes[$0].selected) / peak }
      let prior = grid.ring { CGFloat(model.axes[$0].previous) / peak }
      ZStack {
        grid.spokes.stroke(palette.muted.opacity(0.35), lineWidth: 0.8)
        ForEach(1...4, id: \.self) { level in
          grid.ring { _ in CGFloat(level) / 4 }.stroke(palette.muted.opacity(0.32), lineWidth: 0.8)
        }
        current.fill(palette.accent.opacity(0.16))
        current.stroke(palette.accent, lineWidth: 2)
        prior.stroke(palette.muted, style: StrokeStyle(lineWidth: 1.75, dash: [5, 4]))
        ForEach(model.axes.indices, id: \.self) { index in
          let axis = model.axes[index]
          if axis.previous > 0 {
            Circle().stroke(palette.muted, lineWidth: 1.75).frame(width: 10, height: 10)
              .position(grid.point(index, scale: CGFloat(axis.previous) / peak))
          }
          if axis.selected > 0 {
            Circle().fill(palette.accent).frame(width: 6, height: 6)
              .position(grid.point(index, scale: CGFloat(axis.selected) / peak))
          }
          Text(axis.title).font(.caption.weight(.medium)).lineLimit(1).minimumScaleFactor(0.7)
            .frame(width: 70).position(grid.point(index, label: true))
        }
      }
    }.accessibilityElement(children: .ignore).accessibilityLabel("Weekly muscle comparison")
      .accessibilityValue(
        model.axes.map { "\($0.title), \($0.selected) sets, previous week \($0.previous)" }.joined(
          separator: ". "))
  }
}
