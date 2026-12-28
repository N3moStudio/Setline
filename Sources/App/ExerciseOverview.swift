import Charts
import SwiftUI

private struct CommonMistakes: View {
  @Environment(\.palette) private var palette
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var expanded = false
  let tips: [String]

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Button {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) { expanded.toggle() }
      } label: {
        HStack {
          Text("Common mistakes").font(.headline)
          Spacer()
          Image(systemName: "chevron.down").font(.subheadline.weight(.semibold))
            .rotationEffect(.degrees(expanded ? 180 : 0)).foregroundStyle(palette.muted)
        }.frame(minHeight: 44).contentShape(Rectangle())
      }.buttonStyle(.plain).accessibilityValue(expanded ? "Expanded" : "Collapsed")
        .accessibilityIdentifier("guide-mistakes")
      if expanded {
        ForEach(Array(tips.enumerated()), id: \.offset) { index, tip in
          HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("•").foregroundStyle(palette.muted).accessibilityHidden(true)
            Text(tip).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
              .accessibilityIdentifier("guide-mistake-\(index)")
          }
        }
      }
    }
  }
}

struct ExerciseDetails: View {
  @Environment(\.palette) private var palette
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(Store.self) var store
  var item: Exercise
  var actionTitle: String? = nil
  var add: (() -> Void)? = nil
  @State private var edit = false
  @State private var rest = false
  @State private var largeImage = false
  @State private var tab = DetailTab.summary
  @Namespace private var highlight
  private enum DetailTab: String, CaseIterable {
    case summary = "Summary"
    case history = "History"
    case guide = "How To"
  }
  var body: some View {
    let ex = store.exercise(item)
    let unit = store.log.settings.weightUnit(for: ex)
    let progress = ExerciseProgress(
      exercise: ex, history: store.log.history, measurements: store.log.measurements)
    NavigationStack {
      VStack(spacing: 0) {
        HStack(spacing: 0) {
          ForEach(DetailTab.allCases, id: \.self) { page in
            Button {
              withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) { tab = page }
            } label: {
              Text(page.rawValue).font(.subheadline.weight(.semibold))
                .foregroundStyle(tab == page ? palette.accent : palette.muted)
                .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                .overlay(alignment: .bottom) {
                  if tab == page {
                    Capsule().fill(palette.accent).frame(height: 2)
                      .matchedGeometryEffect(id: "page", in: highlight)
                  }
                }
            }.buttonStyle(.plain).accessibilityIdentifier("tab-" + page.rawValue)
              .accessibilityAddTraits(tab == page ? .isSelected : [])
          }
        }
        Divider()
        TabView(selection: $tab) {
          ScrollView {
            VStack(alignment: .leading, spacing: 18) {
              if store.forms.clip(for: ex) != nil {
                FormVideo(exercise: ex, active: tab == .summary)
              }
              identity(ex)
              ExerciseChart(progress: progress, unit: unit).id(ex.metric)
              ExerciseRecords(progress: progress, unit: unit)
              defaults(ex)
            }.padding()
          }.accessibilityHidden(tab != .summary).tag(DetailTab.summary)
          ExerciseHistory(ex: ex, sessions: progress.sessions, unit: unit).accessibilityHidden(
            tab != .history
          )
          .tag(DetailTab.history)
          ScrollView {
            VStack(alignment: .leading, spacing: 16) {
              identity(ex, guide: true)
              if store.forms.clip(for: ex) != nil {
                FormVideo(exercise: ex, active: tab == .guide)
              }
              let steps = instructions(for: ex)
              if !steps.isEmpty {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                  HStack(alignment: .firstTextBaseline, spacing: 14) {
                    Text("\(index + 1)").monospacedDigit().font(.subheadline.bold())
                      .foregroundStyle(palette.muted).frame(minWidth: 18)
                    Text(step).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                  }.accessibilityElement(children: .combine)
                }
                if let tips = store.collection?.byID[ex.id]?.mistakes, !tips.isEmpty {
                  CommonMistakes(tips: tips).id(ex.id)
                }
              }
              if store.forms.clip(for: ex) == nil {
                FormVideo(exercise: ex, active: tab == .guide)
              }
              Divider()
              Text("Pinned Exercise Notes").font(.headline)
              SavedNoteFields(location: .pinned(exercise: ex.id))
              if store.log[.pinned(exercise: ex.id)].items.isEmpty {
                Text("Pinned notes appear every time you log this exercise.").font(.subheadline)
                  .foregroundStyle(palette.muted)
              }
            }.padding().frame(maxWidth: .infinity, alignment: .leading)
          }.accessibilityHidden(tab != .guide).tag(DetailTab.guide)
        }.tabViewStyle(.page(indexDisplayMode: .never))
      }.pageSurface().navigationTitle("Exercise Details").navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
          if let actionTitle, let add {
            Button(action: add) { Text(actionTitle).frame(maxWidth: .infinity).blueButton() }
              .accessibilityIdentifier("add-from-details").padding(.horizontal).padding(
                .vertical, 8
              ).background(.bar)
          }
        }
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Close() }
          ToolbarItemGroup(placement: .primaryAction) {
            NavigationLink {
              TransferView(singleExercise: ex)
            } label: {
              Label("Export Exercise", systemImage: "square.and.arrow.up")
            }
            Button("Edit", systemImage: "pencil") { edit = true }.accessibilityIdentifier(
              "edit-exercise")
          }
        }.sheet(isPresented: $rest) { ExerciseRest(exercise: ex) }
        .sheet(isPresented: $edit) { EditExercise(item: ex) }
        .sheet(isPresented: $largeImage) {
          NavigationStack {
            Group {
              if let photo = store.exercisePhoto(ex) {
                Image(uiImage: photo).resizable().scaledToFit()
              } else {
                Art(exercise: ex, size: 280)
              }
            }.navigationTitle(store.libraryName(ex)).navigationBarTitleDisplayMode(.inline)
              .toolbar { ToolbarItem(placement: .confirmationAction) { Close() } }
          }.presentationDetents([.medium, .large])
        }
    }
  }

  private func instructions(for ex: Exercise) -> [String] {
    FormGuide.instructions(for: ex, base: store.base, library: store.collection)
  }

  private func identity(_ ex: Exercise, guide: Bool = false) -> some View {
    HStack(spacing: 14) {
      Button {
        largeImage = true
      } label: {
        Art(exercise: ex, size: 56)
      }.buttonStyle(.plain).accessibilityLabel("Enlarge exercise picture")
        .accessibilityIdentifier(guide ? "guide-picture" : "summary-picture")
      VStack(alignment: .leading, spacing: 4) {
        Text(store.libraryName(ex)).font(.title3.bold())
        Text("Primary · " + ex.target).foregroundStyle(palette.muted).font(.subheadline)
        if !guide, let other = ex.secondary, !other.isEmpty {
          Text("Secondary · " + other.joined(separator: ", ")).font(.subheadline).foregroundStyle(
            palette.muted)
        }
      }
    }
  }
  @ViewBuilder private func defaults(_ ex: Exercise) -> some View {
    Text("Defaults").font(.headline)
    VStack(spacing: 0) {
      let tracking = ex.resistance == .assisted ? "Assistance + Reps" : ex.metric.title
      detailRow("Track", ex.usesPerSideReps ? tracking + " per side" : tracking)
      Divider()
      if ex.metric.weight {
        LabeledContent {
          ExerciseUnitMenu(exercise: ex)
        } label: {
          Text("Weight unit").foregroundStyle(palette.muted)
        }.frame(minHeight: 48)
        Divider()
      }
      detailRow("Equipment", ex.equipment)
      Divider()
      Button {
        rest = true
      } label: {
        let seconds = store.log.rest(for: ex)
        detailRow("Rest timer", seconds == 0 ? "Off" : clock(seconds), editable: true)
      }.buttonStyle(.plain)
    }.padding(.horizontal, 14).padding(.vertical, 2).card(palette.surface, padding: 2)
    Button {
      withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) { tab = .guide }
    } label: {
      Label("How To & Pinned Notes", systemImage: "pin").frame(minHeight: 44)
    }
  }
  private func detailRow(_ name: String, _ value: String, editable: Bool = false) -> some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 16) {
        Text(name).foregroundStyle(palette.muted).fixedSize()
        Spacer(minLength: 0)
        Text(value).fixedSize()
        if editable {
          Image(systemName: "chevron.right").font(.footnote).foregroundStyle(palette.muted)
        }
      }
      VStack(alignment: .leading, spacing: 6) {
        Text(name).font(.subheadline).foregroundStyle(palette.muted)
        Text(value).fixedSize(horizontal: false, vertical: true)
      }
    }.padding(.vertical, 9)
      .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading).contentShape(Rectangle())
      .accessibilityElement(children: .combine)
  }
}

extension ExerciseMeasure {
  fileprivate func formatted(_ raw: Double, unit: Unit, perSide: Bool = false) -> String {
    switch self {
    case .duration, .totalTime: return clock(Int(min(9_999_999_999, raw)))
    case .distance, .totalDistance: return display(raw) + " m"
    case .reps, .totalReps:
      let reps = display(raw) + (raw == 1 ? " rep" : " reps")
      return self == .reps && perSide ? reps + " per side" : reps
    default: return display(unit.display(raw)) + " " + unit.rawValue
    }
  }
}

private struct ExerciseChart: View {
  @Environment(\.palette) private var palette
  let progress: ExerciseProgress
  let unit: Unit
  @State private var range = GraphRange.year
  @State private var metric: ExerciseMeasure?
  @State private var selection: Date?
  @State private var chooseRange = false
  private var current: ExerciseMeasure { metric ?? progress.measures.first ?? .reps }
  var body: some View {
    let comparePerSide = current.dependsOnRepBasis && progress.hasPerSideReps
    let data = progress.series(for: range).filter {
      !comparePerSide || $0.entries.contains(where: \.countsPerSide)
    }
    let point =
      selection.flatMap { time in
        data.min { abs($0.date.timeIntervalSince(time)) < abs($1.date.timeIntervalSince(time)) }
      } ?? data.last
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        if let point {
          VStack(alignment: .leading, spacing: 3) {
            Text(
              current.formatted(point.value(current), unit: unit, perSide: comparePerSide)
            ).font(.headline.monospacedDigit())
            Text(point.date.formatted(date: .abbreviated, time: .omitted)).font(.caption)
              .foregroundStyle(palette.muted)
          }
        } else {
          Text(current.rawValue).font(.headline)
        }
        Spacer()
        Button {
          chooseRange = true
        } label: {
          HStack {
            Text(range == .quarter ? "Last 3 months" : range.rawValue)
            Image(systemName: "chevron.down").font(.caption)
          }.font(.subheadline).frame(minHeight: 44)
        }.accessibilityIdentifier("exercise-range")
      }
      if data.isEmpty {
        Text(
          progress.results.isEmpty
            ? "Complete a working set to see your progress here."
            : (comparePerSide
              ? "No per-side sets in this period." : "No working sets in this period.")
        )
        .font(.subheadline).foregroundStyle(palette.muted).multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, minHeight: 100)
      } else {
        plot(data)
      }
      ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 9) {
          ForEach(progress.measures) { measure in
            let active = measure == current
            Button {
              metric = measure
              selection = nil
            } label: {
              Text(measure.rawValue).font(.subheadline.weight(.medium)).padding(.horizontal, 13)
                .padding(.vertical, 7).foregroundStyle(active ? palette.onAccent : palette.text)
                .background(active ? palette.accent : palette.raised, in: Capsule()).frame(
                  minHeight: 44)
            }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
          }
        }
      }
    }
    .sheet(isPresented: $chooseRange) {
      VStack(spacing: 0) {
        ForEach(GraphRange.allCases, id: \.self) { period in
          Button {
            selection = nil
            range = period
            chooseRange = false
          } label: {
            HStack {
              Text(period == .quarter ? "Last 3 months" : period.rawValue).foregroundStyle(
                palette.text)
              Spacer()
              if range == period { Image(systemName: "checkmark") }
            }.frame(maxWidth: .infinity, minHeight: 58).contentShape(Rectangle())
          }.accessibilityAddTraits(range == period ? .isSelected : [])
        }
      }.padding().presentationDetents([.medium]).presentationDragIndicator(.visible)
    }
  }
  private func plot(_ data: [ExerciseProgress.Result]) -> some View {
    Chart {
      ForEach(data) { point in
        let value = current.displayValue(point.value(current), unit: unit)
        LineMark(x: .value("Date", point.date), y: .value(current.rawValue, value)).foregroundStyle(
          palette.accent)
        PointMark(x: .value("Date", point.date), y: .value(current.rawValue, value))
          .foregroundStyle(palette.accent)
      }
      if let selection {
        RuleMark(x: .value("Date", selection)).foregroundStyle(palette.muted.opacity(0.6))
      }
    }.chartYAxis { AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) }
      .chartXAxis { AxisMarks(values: .automatic(desiredCount: 3)) }
      .chartXSelection(value: $selection).frame(height: 158)
      .accessibilityLabel(
        current == .reps && progress.hasPerSideReps ? "Most reps per side" : current.rawValue)
  }
}

private struct ExerciseRecords: View {
  @Environment(\.palette) private var palette
  @Environment(\.dynamicTypeSize) private var size
  let progress: ExerciseProgress
  let unit: Unit
  @State private var expanded = false
  @State private var help = false
  var body: some View {
    let records = progress.records
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Text("Personal Records").font(.headline)
        Spacer()
        Button("About records", systemImage: "questionmark.circle") { help = true }
          .labelStyle(.iconOnly).frame(width: 44, height: 44)
      }
      if records.isEmpty {
        Text("Your best working sets will appear here.").font(.subheadline).foregroundStyle(
          palette.muted)
      } else {
        ScrollView(.horizontal, showsIndicators: false) {
          HStack(alignment: .top, spacing: 12) {
            ForEach(records) { record in
              VStack(alignment: .leading, spacing: 14) {
                Label(
                  record.year.map { String($0) } ?? "All time",
                  systemImage: record.year == nil ? "trophy.fill" : "medal.fill"
                )
                .font(.subheadline.weight(.medium)).foregroundStyle(palette.muted)
                ForEach(Array(progress.measures.prefix(4))) { key in
                  LabeledContent {
                    Text(recordValue(key, record)).foregroundStyle(palette.accent).monospacedDigit()
                  } label: {
                    Text(key.rawValue)
                  }.font(.subheadline)
                }
              }.card(palette.surface).containerRelativeFrame(.horizontal) { width, _ in
                records.count > 1 && !size.isAccessibilitySize ? width * 0.91 : width
              }
            }
          }.scrollTargetLayout()
        }.scrollTargetBehavior(.viewAligned)
        if let all = records.first, !all.bestByReps.isEmpty {
          DisclosureGroup(isExpanded: $expanded) {
            ForEach(all.bestByReps.keys.sorted(), id: \.self) { reps in
              LabeledContent(
                ExerciseMeasure.reps.formatted(
                  Double(reps), unit: unit, perSide: progress.hasPerSideReps),
                value: ExerciseMeasure.heaviest.formatted(
                  all.bestByReps[reps] ?? 0, unit: unit)
              )
              .font(.subheadline).padding(.vertical, 6)
            }
          } label: {
            Text("Set Records").font(.headline).frame(minHeight: 44)
          }
        }
      }
    }.alert("Personal Records", isPresented: $help) {
      Button("OK") {}
    } message: {
      Text(recordHelp)
    }
  }
  private var recordHelp: String {
    let perSide = progress.hasPerSideReps
    let counting = perSide ? "10 reps per side add 20 to your total. " : ""
    let repRecords = perSide ? "Rep records use one side. " : "Records count reps. "
    switch progress.resistance {
    case .assisted:
      return counting + repRecords
        + "Volume uses your body weight minus assistance. Add your weight in Profile → Measures to include this exercise in workout volume."
    case .bodyweight:
      return counting + repRecords
        + "Volume uses your body weight from Profile → Measures."
    case .weighted:
      return counting
        + "Enter only the added weight. Volume includes your body weight from Profile → Measures. Heaviest Weight tracks the added weight alone."
    case .external:
      if perSide {
        let measures =
          progress.measures.contains(.max) ? "Rep records and estimated max" : "Rep records"
        return counting + measures + " use only sets logged per side."
      }
      return
        "Records use completed working sets. Set Records shows the heaviest weight for each rep count. A one-rep max is an estimate."
    }
  }
  private func recordValue(_ key: ExerciseMeasure, _ record: ExerciseProgress.Records) -> String {
    if key == .setVolume, progress.resistance == .external, let entry = record.bestVolumeSet {
      let weight = ExerciseMeasure.heaviest.formatted(entry.kg, unit: unit)
      let suffix = entry.countsPerSide ? " per side" : (progress.hasPerSideReps ? " total" : "")
      return weight + " × \(entry.reps)" + suffix
    }
    if progress.hasPerSideReps && key.dependsOnRepBasis && (record.values[key] ?? 0) <= 0 {
      return "—"
    }
    return key.formatted(record.values[key] ?? 0, unit: unit, perSide: progress.hasPerSideReps)
  }
}

private struct ExerciseHistory: View {
  @Environment(\.palette) private var palette
  let ex: Exercise
  let sessions: [Session]
  let unit: Unit
  var body: some View {
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 18) {
        if sessions.isEmpty {
          ContentUnavailableView(
            "No workouts yet", systemImage: "clock.arrow.circlepath", description: Text(ex.name))
        }
        ForEach(sessions) { session in
          VStack(alignment: .leading, spacing: 12) {
            NavigationLink {
              SessionSummary(session: session)
            } label: {
              HStack {
                VStack(alignment: .leading, spacing: 4) {
                  Text(session.displayName).font(.headline).multilineTextAlignment(.leading)
                  Text(session.start.formatted(date: .abbreviated, time: .shortened)).font(
                    .footnote
                  ).foregroundStyle(palette.muted)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(palette.muted)
              }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            if let text = session.note?.nonBlank {
              Label(text, systemImage: "note.text").font(.subheadline).foregroundStyle(
                palette.muted)
            }
            ForEach(session.blocks.filter { $0.exercise.id == ex.id }) { block in
              HStack {
                Art(exercise: ex, size: 34)
                Text(block.exercise.name).font(.subheadline.weight(.medium))
              }
              notes(block.pinnedAtFinish, icon: "pin")
              notes(block.note, icon: "doc")
              LoggedSets(block: block, unit: unit)
            }
          }
          Divider()
        }
      }.padding()
    }
  }
  @ViewBuilder private func notes(_ notes: NoteList?, icon: String) -> some View {
    ForEach(notes?.nonBlank?.items ?? []) { note in
      Label(note.text, systemImage: icon).font(.subheadline).foregroundStyle(palette.muted)
    }
  }
}
