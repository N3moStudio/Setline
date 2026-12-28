import Charts
import SwiftUI

struct ProgressHome: View {
  @Environment(\.dynamicTypeSize) private var type
  @Environment(Store.self) var store
  @State private var customize = false
  @State private var expanded = false
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 24) {
        TrainingInsights()
        ForEach(store.log.settings.sections.filter { !store.log.settings.hidden.contains($0) }) {
          kind in
          VStack(alignment: .leading, spacing: 12) {
            if kind == .body {
              Text("Body").font(.headline)
              LazyVGrid(
                columns: Array(
                  repeating: GridItem(.flexible()), count: type.isAccessibilitySize ? 1 : 2),
                spacing: 12
              ) {
                ForEach(
                  Measurement.kinds.prefix(expanded ? Measurement.kinds.count : 2), id: \.self
                ) { type in
                  NavigationLink {
                    BodyTrend(kind: type)
                  } label: {
                    MeasurementTile(kind: type)
                  }.buttonStyle(.plain)
                }
              }
              Button(
                expanded
                  ? "Show fewer measurements"
                  : "Show all measurements (\(Measurement.kinds.count - 2) more)"
              ) {
                expanded.toggle()
              }.frame(maxWidth: .infinity)
            } else if kind == .photos {
              NavigationLink {
                PhotoJournal()
              } label: {
                VStack(alignment: .leading, spacing: 12) {
                  SectionLink(label: "Photos")
                  HStack {
                    PhotoCard(title: "Then", filename: store.log.photos.first)
                    PhotoCard(
                      title: "Now",
                      filename: store.log.photos.count > 1 ? store.log.photos.last : nil)
                  }
                }
              }.buttonStyle(.plain)
            } else {
              NavigationLink {
                Statistics(kind: kind)
              } label: {
                VStack(alignment: .leading, spacing: 12) {
                  SectionLink(label: kind.rawValue)
                  Statistics(kind: kind, compact: true)
                }
              }.buttonStyle(.plain)
            }
          }
        }
        Button {
          customize = true
        } label: {
          Label("Customize", systemImage: "slider.horizontal.3").frame(maxWidth: .infinity)
        }.buttonStyle(.bordered).buttonBorderShape(.capsule)
      }.padding(.horizontal).padding(.bottom, 72)
    }.pageSurface().navigationTitle("Statistics").navigationBarTitleDisplayMode(.inline).sheet(
      isPresented: $customize
    ) {
      CustomizeProgress()
    }
  }
}

struct CustomizeProgress: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @Environment(\.dismiss) var dismiss
  @State private var sections = [SectionKind]()
  @State private var hidden = Set<SectionKind>()
  var body: some View {
    NavigationStack {
      List {
        Section {
          ForEach(sections) { k in
            Button {
              if hidden.contains(k) { hidden.remove(k) } else { hidden.insert(k) }
            } label: {
              Label(
                k.rawValue, systemImage: hidden.contains(k) ? "circle" : "checkmark.circle.fill")
            }.buttonStyle(.borderless)
          }.onMove { sections.move(fromOffsets: $0, toOffset: $1) }
        } header: {
          Text("Sections")
        } footer: {
          Text("Drag to reorder. Tap a section to show or hide it.")
        }.listRowBackground(palette.surface)
        Button("Reset to Default") {
          sections = SectionKind.allCases
          hidden = []
        }
      }.pageSurface().environment(\.editMode, .constant(.active))
        .navigationTitle("Customize Progress").navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Close() }
          ToolbarItem(placement: .confirmationAction) {
            Button("Save", systemImage: "checkmark") {
              store.log.settings.sections = sections
              store.log.settings.hidden = hidden
              dismiss()
            }
          }
        }
    }.onAppear {
      sections = store.log.settings.sections
      hidden = store.log.settings.hidden
    }
  }
}

struct Statistics: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  let kind: SectionKind
  var compact = false
  @State private var group = Grouping.exercise
  @State private var selection = ""
  @State private var metric = VolumeMeasure.load
  @State private var breakdown = Period.week
  @State private var annual = false
  @State private var months = 3
  private var choices: [String] {
    if group == .exercise {
      return store.log.tracked.filter {
        kind == .volume
          || (kind == .max ? $0.estimatesMax : $0.metric == .weightReps && $0.tracksWeightRecords)
      }.map(\.id)
    }
    return Set(store.log.tracked.map { group == .category ? $0.category : $0.target }).sorted()
  }
  private var target: String { choices.contains(selection) ? selection : choices.first ?? "" }
  private func label(_ key: String) -> String {
    if key.isEmpty { return "Select exercise" }
    return group == .exercise ? (store.log.tracked.first { $0.id == key }?.name ?? key) : key
  }
  private var emptyMessage: String {
    switch kind {
    case .balance: return "No completed working sets in this range yet."
    case .volume: return "No volume data for this selection yet."
    case .records: return "No weighted records for this exercise yet."
    default: return "No estimated max for this exercise yet."
    }
  }
  var body: some View {
    if compact {
      summary
    } else {
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          filters
          summary
          if kind == .records {
            let best = store.log.bests(target)
            let unit = store.log.seriesUnit(grouping: group, target: target)
            let perSide = store.log.hasPerSideReps(target)
            VStack(alignment: .leading, spacing: 12) {
              Text("PR List").font(.headline)
              ForEach(1...20, id: \.self) { n in
                let count = n == 1 ? "1 rep" : "\(n) reps"
                LabeledContent(
                  count + (perSide ? " per side" : ""),
                  value: best[n].map { display(unit.display($0)) + " " + unit.rawValue }
                    ?? "No PR yet"
                ).monospacedDigit()
              }
            }.card()
          }
        }.padding()
      }.pageSurface().navigationTitle(kind.rawValue).navigationBarTitleDisplayMode(.inline)
    }
  }
  private var filters: some View {
    VStack(alignment: .leading, spacing: 12) {
      if kind == .balance {
        Text("Time Range").font(.subheadline)
        Picker("Range", selection: $months) {
          ForEach([1, 3, 6, 12], id: \.self) { n in Text(n == 12 ? "1Y" : "\(n)M").tag(n) }
        }.pickerStyle(.segmented)
      } else {
        Text("Filters").font(.headline)
        if kind == .volume {
          Text("Group By").font(.caption).foregroundStyle(palette.muted)
          Picker("Group by", selection: $group) {
            ForEach(Grouping.allCases, id: \.self) { g in Text(g.rawValue).tag(g) }
          }.pickerStyle(.segmented)
        }
        Menu {
          ForEach(choices, id: \.self) { choice in Button(label(choice)) { selection = choice } }
        } label: {
          Label(label(target), systemImage: "dumbbell").card(palette.raised, padding: 11)
        }.disabled(choices.isEmpty)
        if kind == .volume {
          Text("Metric").font(.caption).foregroundStyle(palette.muted)
          Picker("Metric", selection: $metric) {
            ForEach(VolumeMeasure.allCases, id: \.self) { m in Text(m.rawValue).tag(m) }
          }.pickerStyle(.segmented)
          Text("Breakdown").font(.caption).foregroundStyle(palette.muted)
          Picker("Breakdown", selection: $breakdown) {
            ForEach([Period.week, .month, .quarter], id: \.self) { p in Text(p.rawValue).tag(p) }
          }.pickerStyle(.segmented)
        }
        if kind == .max {
          Picker("Breakdown", selection: $annual) {
            Text("Monthly").tag(false)
            Text("Annual").tag(true)
          }.pickerStyle(.segmented)
        }
      }
    }.card()
  }
  private var summary: some View {
    VStack(alignment: .leading, spacing: 8) {
      if kind == .balance {
        let days = months == 12 ? 365 : months * 30
        let since = store.calendar.date(byAdding: .day, value: -days, to: .now) ?? .distantPast
        let areas = store.log.muscleSets(since: since)
        Text("Last \(days) days").foregroundStyle(palette.muted)
        if areas.isEmpty {
          empty
        } else {
          let highest = Double(areas.first?.value ?? 1)
          ForEach(areas.prefix(compact ? 4 : areas.count), id: \.key) { area in
            HStack {
              Text(area.key).frame(width: 95, alignment: .leading)
              ProgressView(value: Double(area.value), total: highest)
              Text("\(area.value)")
            }
          }
        }
      } else {
        let unit = store.log.seriesUnit(grouping: group, target: target)
        let displayTitle =
          target.isEmpty ? (kind == .volume ? "Exercise" : kind.rawValue) : label(target)
        HStack {
          Text(displayTitle).lineLimit(2)
          if compact { Image(systemName: "chevron.up.chevron.down").font(.caption2) }
        }.foregroundStyle(palette.muted)
        if kind == .volume {
          Text(metric.rawValue + " · " + breakdown.rawValue).font(.caption).foregroundStyle(
            palette.muted)
        }
        if kind == .records {
          let best = store.log.bests(target)
          if best.isEmpty {
            empty
          } else {
            let axis = store.log.hasPerSideReps(target) ? "Reps per side" : "Reps"
            Chart(best.keys.sorted(), id: \.self) { n in
              BarMark(
                x: .value(axis, n),
                y: .value(unit.rawValue, unit.display(best[n] ?? 0))
              ).foregroundStyle(palette.accent)
            }.frame(height: 136)
          }
        } else {
          let period = kind == .volume ? breakdown : (annual ? Period.year : Period.month)
          let points = store.log.series(
            grouping: group, target: target, period: period, calendar: store.calendar,
            measure: kind == .volume ? metric : nil)
          if points.isEmpty {
            empty
          } else {
            let suffix =
              kind == .max || metric == .load ? unit.rawValue : metric.rawValue.lowercased()
            Text(display(points.last?.value ?? 0) + " " + suffix).font(.headline)
            Chart(points) { point in
              BarMark(x: .value("Period", point.date, unit: .day), y: .value("Value", point.value))
                .foregroundStyle(palette.accent)
            }.frame(height: 145)
          }
        }
      }
    }.font(.subheadline).frame(minHeight: 152, alignment: .topLeading).card()
  }
  private var empty: some View {
    Text(emptyMessage).foregroundStyle(palette.muted).multilineTextAlignment(.center).frame(
      maxWidth: .infinity, minHeight: 108)
  }
}
#Preview {
  NavigationStack { ProgressHome() }.environment(Store(preview: true)).preferredColorScheme(.dark)
}
