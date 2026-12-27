import Charts
import SwiftUI

struct RoutineHome: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @State private var selectedID: UUID?
  @State private var editor: Routine?
  @State private var removing: Routine?
  @State private var workout = false
  @State private var sharing: Routine?
  @State private var grouping: FolderRequest?
  @State private var collapsed = Set<String>()
  @State private var deletingFolder: String?
  var body: some View {
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 16) {
        Button {
          if store.log.current == nil { store.log.current = Session() }
          workout = true
        } label: {
          Label(
            store.log.current == nil ? "Start Empty Workout" : "Resume Workout",
            systemImage: store.log.current == nil ? "plus" : "play.fill"
          )
          .frame(maxWidth: .infinity).blueButton()
        }.accessibilityIdentifier("empty-workout")
        HStack(spacing: 12) {
          Button {
            editor = Routine()
          } label: {
            action("New Routine", "doc.badge.plus")
          }.accessibilityIdentifier("new-routine")
          NavigationLink {
            ExploreRoutines()
          } label: {
            action("Explore Routines", "magnifyingglass")
          }.accessibilityIdentifier("explore-routines")
        }.buttonStyle(.plain)
        ViewThatFits(in: .horizontal) {
          HStack {
            Text("My Routines").font(.headline).fixedSize()
            Spacer(minLength: 12)
            organize.fixedSize()
          }
          VStack(alignment: .leading, spacing: 2) {
            Text("My Routines").font(.headline)
            organize
          }
        }
        let groups = store.log.routineGroups
        if groups.count == 1 && store.log.routines.isEmpty {
          ContentUnavailableView(
            "No Routines Yet", systemImage: "list.clipboard",
            description: Text("Create a routine, explore examples or import a file."))
        }
        ForEach(groups) { group in
          if let name = group.name {
            folderHeader(name, count: group.routines.count)
          } else if groups.count > 1 && !group.routines.isEmpty {
            Text("No Folder").font(.headline).accessibilityAddTraits(.isHeader)
              .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
              .dropDestination(for: String.self) { items, _ in drop(items, in: nil) }
          }
          if group.id.map({ !collapsed.contains($0) }) ?? true {
            if let name = group.name, group.routines.isEmpty {
              Button("Add Routine", systemImage: "plus") { editor = Routine(folder: name) }
                .frame(minHeight: 44)
            }
            ForEach(group.routines) { routine in
              routineCard(routine, canMove: groups.count > 1)
            }
          }
        }
      }.padding().padding(.bottom, 68)
    }.pageSurface().navigationTitle("Routines")
      .navigationDestination(item: $selectedID) { RoutineDetail(id: $0) }
      .sheet(isPresented: $workout) { WorkoutSheet() }
      .sheet(item: $editor) { RoutineEditor(draft: $0) }
      .sheet(item: $grouping) { request in
        FolderEditor(request: request, name: request.original ?? "") { saved in
          if let saved { collapsed.remove(saved.lowercased()) }
        }
      }
      .alert(
        "Delete folder “\(deletingFolder ?? "")”?",
        isPresented: Binding(
          get: { deletingFolder != nil }, set: { if !$0 { deletingFolder = nil } }),
        presenting: deletingFolder
      ) { name in
        Button("Cancel", role: .cancel) {}
        Button("Delete Folder", role: .destructive) {
          var next = store.log
          guard next.renameFolder(name, to: nil) else { return }
          do {
            try store.replaceJournal(next)
            collapsed.remove(name.lowercased())
          } catch { store.message = "Couldn’t delete the folder. Try again." }
        }
      } message: { _ in
        Text("Your routines and workout history will stay in Setline.")
      }
      .sheet(item: $sharing) { r in
        NavigationStack {
          TransferView(singleRoutine: r).toolbar {
            ToolbarItem(placement: .cancellationAction) { Close() }
          }
        }
      }
      .alert(
        "Delete “\(removing?.name ?? "")”?",
        isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
        presenting: removing
      ) { item in
        Button("Cancel", role: .cancel) { removing = nil }
        Button("Delete Routine", role: .destructive) {
          store.log.routines.removeAll { $0.id == item.id }
        }
      } message: { _ in
        Text("Completed workouts will stay in your history.")
      }
  }
  private func routineCard(_ r: Routine, canMove: Bool) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      Button {
        selectedID = r.id
      } label: {
        SectionLink(label: r.name)
          .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
          .multilineTextAlignment(.leading).contentShape(Rectangle())
      }.buttonStyle(.plain)
        .accessibilityIdentifier("edit-routine-" + r.name)
        .accessibilityHint("Opens routine details. Touch and hold for more actions.")
        .accessibilityActions { routineActions(r) }
      RoutineSummary(routine: r)
      ViewThatFits(in: .horizontal) {
        HStack {
          if canMove {
            Image(systemName: "line.3.horizontal").foregroundStyle(palette.muted)
              .frame(width: 44, height: 44).contentShape(Rectangle())
              .draggable("setline-routine-" + r.id.uuidString)
              .accessibilityHidden(true)
          }
          counts(r).fixedSize()
          Spacer(minLength: 8)
          startButton(r).fixedSize()
        }
        VStack(alignment: .leading, spacing: 10) {
          counts(r)
          startButton(r)
        }
      }
    }.card()
      .contentShape(.interaction, cardShape)
      .contentShape(.contextMenuPreview, cardShape)
      .contextMenu { routineActions(r) }
  }

  private func folderHeader(_ name: String, count: Int) -> some View {
    let key = name.lowercased()
    let isClosed = collapsed.contains(key)
    return HStack(spacing: 8) {
      Button {
        if isClosed { collapsed.remove(key) } else { collapsed.insert(key) }
      } label: {
        HStack {
          Image(systemName: isClosed ? "chevron.right" : "chevron.down")
            .font(.caption.bold()).frame(width: 12)
          Image(systemName: "folder").foregroundStyle(palette.accent)
          Text(name).font(.headline).multilineTextAlignment(.leading)
          Text(String(count)).font(.subheadline).foregroundStyle(palette.muted)
          Spacer(minLength: 0)
        }.frame(minHeight: 44).contentShape(Rectangle())
      }.buttonStyle(.plain).accessibilityIdentifier("folder-" + name)
        .accessibilityLabel(name + (count == 1 ? ", 1 routine" : ", \(count) routines"))
        .accessibilityValue(isClosed ? "Collapsed" : "Expanded")
        .accessibilityAddTraits(.isHeader)
      Menu {
        Button("New Routine", systemImage: "plus") {
          collapsed.remove(key)
          editor = Routine(folder: name)
        }
        Button("Rename Folder", systemImage: "pencil") { grouping = .init(original: name) }
        Button("Delete Folder", systemImage: "trash", role: .destructive) { deletingFolder = name }
      } label: {
        Image(systemName: "slider.horizontal.3").frame(width: 44, height: 44).contentShape(
          Rectangle())
      }.accessibilityLabel("Manage " + name).accessibilityIdentifier("manage-folder-" + name)
    }.dropDestination(for: String.self) { items, _ in drop(items, in: name) }
  }

  private func drop(_ items: [String], in folder: String?) -> Bool {
    let prefix = "setline-routine-"
    guard items.count == 1, let first = items.first, first.hasPrefix(prefix),
      let id = UUID(uuidString: String(first.dropFirst(prefix.count)))
    else { return false }
    var next = store.log
    guard next.moveRoutine(id, to: folder) else { return false }
    do {
      try store.replaceJournal(next)
      if let folder { collapsed.remove(folder.lowercased()) }
      return true
    } catch {
      store.message = "Couldn’t move the routine. Try again."
      return false
    }
  }

  private var organize: some View {
    HStack(spacing: 6) {
      Button {
        grouping = .init()
      } label: {
        Label("New Folder", systemImage: "folder.badge.plus").labelStyle(.iconOnly)
          .frame(width: 44, height: 44).contentShape(Rectangle())
      }.accessibilityIdentifier("new-folder")
      transfers
    }
  }

  private var cardShape: RoundedRectangle {
    RoundedRectangle(cornerRadius: palette.cornerRadius, style: .continuous)
  }
  private var transfers: some View {
    NavigationLink {
      TransferView(routinesOnly: true)
    } label: {
      Text("Import & Export").font(.subheadline.weight(.medium))
        .frame(minHeight: 44).contentShape(Rectangle())
    }.accessibilityIdentifier("routine-transfer")
  }
  @ViewBuilder private func routineActions(_ routine: Routine) -> some View {
    Button("Edit", systemImage: "pencil") { editor = routine }
    Button("Duplicate", systemImage: "plus.square.on.square") {
      var copy = routine
      copy.id = UUID()
      copy.name += " Copy"
      editor = copy
    }
    Button("Move to Folder", systemImage: "folder") { grouping = .init(routine: routine) }
    Button("Export", systemImage: "square.and.arrow.up") { sharing = routine }
    Button("Delete", systemImage: "trash", role: .destructive) { removing = routine }
  }
  private func counts(_ routine: Routine) -> some View {
    Text(routine.countSummary).font(.footnote).foregroundStyle(palette.muted)
  }
  private func startButton(_ routine: Routine) -> some View {
    Button("Start Routine") { if store.log.start(routine) { workout = true } }
      .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).tint(palette.accent)
      .foregroundStyle(
        palette.style == nil && palette.scheme == .dark ? Color.black : palette.onAccent
      )
      .disabled(store.log.current != nil).accessibilityIdentifier("start-" + routine.name)
  }
  private func action(_ title: String, _ symbol: String) -> some View {
    VStack(spacing: 10) {
      Image(systemName: symbol).font(.title2).foregroundStyle(palette.accent)
      Text(title).font(.subheadline.weight(.medium)).lineLimit(1).minimumScaleFactor(0.7)
    }.frame(maxWidth: .infinity, minHeight: 70).card(padding: 12)
  }
}

private struct FolderRequest: Identifiable {
  let id = UUID()
  var original: String?
  var routine: Routine?
}

private struct FolderEditor: View {
  @Environment(\.dismiss) private var dismiss
  @Environment(\.palette) private var palette
  @Environment(Store.self) private var store
  let request: FolderRequest
  @State var name: String
  var saved: (String?) -> Void
  @State private var failure = false

  private var title: String {
    if request.routine != nil { return "Move to Folder" }
    return request.original == nil ? "New Folder" : "Rename Folder"
  }

  var body: some View {
    let allowed = store.log.availableFolderName(name, replacing: request.original)
    NavigationStack {
      Form {
        if let routine = request.routine, !store.log.folderNames.isEmpty {
          Section {
            destination(routine, nil)
            ForEach(store.log.folderNames, id: \.self) { destination(routine, $0) }
          } header: {
            Text(routine.name)
          }
          .listRowBackground(palette.surface)
        }
        Section {
          TextField("Folder name", text: $name).accessibilityIdentifier("folder-name")
            .submitLabel(.done).onSubmit { if let allowed { save(allowed) } }
        } header: {
          if request.routine != nil { Text("New Folder") }
        } footer: {
          if name.nonBlank != nil, allowed == nil {
            Text(
              RoutineFolder.clean(name) == nil
                ? "Use up to 80 characters." : "This folder already exists.")
          }
        }.listRowBackground(palette.surface)
      }.pageSurface().navigationTitle(title).navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
          ToolbarItem(placement: .confirmationAction) {
            Button(request.original == nil ? "Create" : "Save") {
              if let allowed { save(allowed) }
            }.disabled(allowed == nil).accessibilityIdentifier("save-folder")
          }
        }
        .alert("Couldn’t save the folder. Try again.", isPresented: $failure) { Button("OK") {} }
    }.presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
  }

  private func destination(_ routine: Routine, _ folder: String?) -> some View {
    let selected = routine.folder?.lowercased() == folder?.lowercased()
    return Button {
      var next = store.log
      guard next.moveRoutine(routine.id, to: folder) else {
        failure = true
        return
      }
      commit(next, destination: folder)
    } label: {
      HStack {
        Label(folder ?? "No Folder", systemImage: folder == nil ? "tray" : "folder")
          .foregroundStyle(palette.text)
        Spacer()
        if selected { Image(systemName: "checkmark") }
      }.frame(minHeight: 44).contentShape(Rectangle())
    }.accessibilityAddTraits(selected ? .isSelected : [])
      .accessibilityIdentifier("move-to-" + (folder ?? "ungrouped"))
  }

  private func save(_ name: String) {
    var next = store.log
    if let original = request.original {
      guard next.renameFolder(original, to: name) else {
        failure = true
        return
      }
    } else {
      guard next.createFolder(name, moving: request.routine?.id) else {
        failure = true
        return
      }
    }
    commit(next, destination: name)
  }

  private func commit(_ next: Journal, destination: String?) {
    do {
      try store.replaceJournal(next)
      saved(destination)
      dismiss()
    } catch { failure = true }
  }
}

private struct RoutineDetail: View {
  @Environment(Store.self) private var store
  @Environment(\.palette) private var palette
  @Environment(\.dynamicTypeSize) private var type
  let id: UUID
  @State private var editing = false
  @State private var workout = false

  var body: some View {
    if let routine = store.log.routines.first(where: { $0.id == id }) {
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 18) {
          VStack(alignment: .leading, spacing: 6) {
            Text(routine.name).font(.largeTitle.bold()).fixedSize(horizontal: false, vertical: true)
              .accessibilityAddTraits(.isHeader)
            if let name = store.log.profileName?.nonBlank {
              Text("Saved by \(name)").font(.subheadline).foregroundStyle(palette.muted)
            }
            if let instructions = routine.instructions?.nonBlank {
              Text(instructions).font(.subheadline).padding(.top, 6)
            }
          }
          let underway = store.log.current?.routineID == id
          Button {
            if underway || store.log.start(routine) { workout = true }
          } label: {
            Text(underway ? "Resume Workout" : "Start Routine").frame(maxWidth: .infinity)
              .blueButton()
          }.disabled(!underway && store.log.current != nil)
            .accessibilityIdentifier("detail-start")
          RoutineChart(
            sessions: store.log.history.filter { $0.routineID == id }
              .sorted { $0.start < $1.start }, unit: store.unit)
          let header =
            type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout())
          header {
            Text("Exercises").font(.title2.bold()).accessibilityAddTraits(.isHeader)
            if !type.isAccessibilitySize { Spacer() }
            Button("Edit Routine") { editing = true }
              .font(.body.weight(.medium)).foregroundStyle(palette.accent).frame(minHeight: 44)
              .accessibilityIdentifier("detail-edit")
          }
          ForEach(routine.blocks) { block in
            SupersetLabel(block: block, blocks: routine.blocks)
            RoutineTargets(block: block)
          }
        }.padding().padding(.bottom, 68)
      }.pageSurface().navigationTitle("Routine").navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .primaryAction) {
            NavigationLink {
              TransferView(singleRoutine: routine)
            } label: {
              Label("Export Routine", systemImage: "square.and.arrow.up")
            }.accessibilityIdentifier("detail-export")
          }
        }
        .sheet(isPresented: $editing) { RoutineEditor(draft: routine) }
        .sheet(isPresented: $workout) { WorkoutSheet() }
    } else {
      ContentUnavailableView("Routine unavailable", systemImage: "list.clipboard")
    }
  }
}

private struct RoutineChart: View {
  @Environment(Store.self) private var store
  @Environment(\.palette) private var palette
  @Environment(\.dynamicTypeSize) private var type
  let sessions: [Session]
  let unit: Unit
  @State private var metric = GraphValue.load
  @State private var focus: Date?

  private var selected: Session? {
    guard let focus else { return sessions.last }
    return sessions.min {
      abs($0.start.timeIntervalSince(focus)) < abs($1.start.timeIntervalSince(focus))
    }
  }
  private func value(_ session: Session) -> Double {
    metric == .duration
      ? session.duration / 60
      : metric.value(session, unit, bodyweight: store.log.bodyweight(for: session))
  }
  private func caption(_ session: Session) -> String {
    if metric == .duration { return clock(Int(session.duration)) + " min" }
    return display(value(session)) + (metric == .load ? " " + unit.rawValue : " reps")
  }
  var body: some View {
    VStack(spacing: 12) {
      if let selected {
        VStack(alignment: .leading, spacing: 6) {
          Text(caption(selected)).font(.title3.bold()).monospacedDigit()
          Text(selected.start.formatted(date: .abbreviated, time: .shortened))
            .font(.caption).foregroundStyle(palette.muted)
          Chart(sessions) { session in
            LineMark(x: .value("Date", session.start), y: .value(metric.rawValue, value(session)))
              .foregroundStyle(palette.accent)
            PointMark(x: .value("Date", session.start), y: .value(metric.rawValue, value(session)))
              .foregroundStyle(palette.accent)
              .symbolSize(session.id == selected.id ? 50 : 12)
              .accessibilityLabel(
                Text(session.start.formatted(date: .abbreviated, time: .shortened))
              )
              .accessibilityValue(Text(caption(session)))
          }.chartYAxis { AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) }
            .chartXAxis { AxisMarks(values: .automatic(desiredCount: 3)) }
            .chartYScale(domain: 0...max(1, (sessions.map(value).max() ?? 0) * 1.1))
            .chartXSelection(value: $focus).frame(height: 120)
        }.card()
      } else {
        VStack(spacing: 9) {
          Image(systemName: "chart.xyaxis.line").font(.title).accessibilityHidden(true)
          Text("No data yet").font(.subheadline)
        }.foregroundStyle(palette.muted).frame(maxWidth: .infinity, minHeight: 110).card()
      }
      let layout =
        type.isAccessibilitySize
        ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
      layout {
        ForEach([GraphValue.load, .reps, .duration], id: \.self) { item in
          Button {
            metric = item
          } label: {
            Text(item.rawValue).font(.subheadline.weight(.medium))
              .foregroundStyle(item == metric ? selectedInk : palette.text)
              .frame(maxWidth: .infinity, minHeight: 38)
              .background(item == metric ? palette.accent : palette.surface, in: Capsule())
              .frame(minHeight: 44).contentShape(Rectangle())
          }.buttonStyle(.plain).accessibilityAddTraits(item == metric ? .isSelected : [])
            .accessibilityIdentifier("detail-metric-" + item.rawValue)
        }
      }
    }
  }
  private var selectedInk: Color {
    palette.style == nil && palette.scheme == .dark ? .black : palette.onAccent
  }
}

private struct RoutineTargets: View {
  @Environment(Store.self) private var store
  @Environment(\.palette) private var palette
  @Environment(\.dynamicTypeSize) private var type
  let block: Block
  @State private var details = false
  @State private var rest = false

  var body: some View {
    let exercise = store.exercise(block.exercise)
    let unit = store.log.settings.weightUnit(for: exercise)
    let seconds = store.log.rest(for: exercise)
    VStack(alignment: .leading, spacing: 6) {
      Button {
        details = true
      } label: {
        HStack(spacing: 12) {
          Art(exercise: exercise, size: 40)
          Text(exercise.name).font(.headline).foregroundStyle(palette.accent)
            .multilineTextAlignment(.leading)
        }.frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(Rectangle())
      }.buttonStyle(.plain).accessibilityHint("Opens exercise details.")
      Button {
        rest = true
      } label: {
        Label("Rest Timer · " + (seconds > 0 ? clock(seconds) : "Off"), systemImage: "timer")
          .font(.subheadline).foregroundStyle(palette.muted).frame(minHeight: 44)
          .contentShape(Rectangle())
      }.buttonStyle(.plain)
      if !type.isAccessibilitySize {
        row(nil, label: "SET", metric: exercise.metric, unit: unit).font(.caption.weight(.medium))
          .foregroundStyle(palette.muted)
        Divider()
      }
      ForEach(Array(block.sets.enumerated()), id: \.element.id) { index, set in
        // A metric change also clears incompatible targets when the routine starts.
        let target = exercise.metric == block.exercise.metric ? set : Entry(warmup: set.warmup)
        let title = "Set \(index + 1)"
        let summary = target.summary(unit).nonBlank ?? "No target"
        if type.isAccessibilitySize {
          VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.headline)
            Text(summary).monospacedDigit()
          }.padding(.vertical, 6)
        } else {
          row(
            target, label: target.type == .normal ? "\(index + 1)" : target.type.title,
            metric: exercise.metric, unit: unit
          )
          .font(.body.monospacedDigit()).frame(minHeight: 30)
          .accessibilityElement(children: .ignore).accessibilityLabel(title + ", " + summary)
        }
      }
      Divider().padding(.top, 10)
    }.sheet(isPresented: $details) { ExerciseDetails(item: exercise) }
      .sheet(isPresented: $rest) { ExerciseRest(exercise: exercise) }
  }

  private func row(_ set: Entry?, label: String, metric: Metric, unit: Unit) -> some View {
    HStack(spacing: 8) {
      Text(label).frame(maxWidth: .infinity, alignment: .leading)
      if metric.weight {
        cell(
          set.map { $0.kg > 0 || $0.zeroLoad == true ? display(unit.display($0.kg)) : "—" }
            ?? (unit == .lb ? "LBS" : "KG"))
      }
      if metric.distance { cell(set.map { $0.meters > 0 ? display($0.meters) : "—" } ?? "METERS") }
      if metric.repsRequired { cell(set.map(\.plannedReps) ?? "REPS") }
      if metric.timeRequired {
        cell(set.map { $0.seconds > 0 ? clock($0.seconds) : "—" } ?? "TIME")
      }
      if block.sets.contains(where: { $0.rpe != nil }) {
        cell(set.map { $0.rpe.map(display) ?? "—" } ?? "RPE")
      }
    }
  }

  private func cell(_ label: String) -> some View {
    Text(label).lineLimit(1).minimumScaleFactor(0.7)
      .frame(maxWidth: .infinity, alignment: .trailing)
  }
}

private struct RoutineSummary: View {
  @Environment(Store.self) private var store
  @Environment(\.palette) private var palette
  @State private var expanded = false
  let routine: Routine

  var body: some View {
    VStack(alignment: .leading, spacing: 5) {
      ForEach(routine.blocks.prefix(expanded ? routine.blocks.count : 2)) { block in
        Text(store.exercise(block.exercise).name)
          .foregroundStyle(palette.muted).fixedSize(horizontal: false, vertical: true)
      }
      if routine.blocks.count > 2 {
        Button {
          expanded.toggle()
        } label: {
          HStack(spacing: 5) {
            Text(expanded ? "Show less" : "Show \(routine.blocks.count - 2) more")
            Image(systemName: expanded ? "chevron.up" : "chevron.down").font(.caption2)
          }.frame(minHeight: 34).frame(maxWidth: .infinity, alignment: .leading).contentShape(
            Rectangle())
        }.buttonStyle(.plain).foregroundStyle(palette.accent)
          .accessibilityIdentifier("expand-" + routine.name)
      }
    }.font(.subheadline)
  }
}

struct ExploreRoutines: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @Environment(\.dismiss) var dismiss
  @State private var items = [DiscoverRoutine]()
  @State private var category = "All"
  @State private var query = ""
  @State private var selection: Routine?
  private var results: [DiscoverRoutine] {
    items.filter { item in
      (category == "All" || item.category == category)
        && (query.isEmpty || item.routine.name.localizedCaseInsensitiveContains(query)
          || item.routine.blocks.contains { $0.exercise.matches(query) })
    }
  }
  var body: some View {
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 14) {
        ScrollView(.horizontal, showsIndicators: false) {
          HStack {
            ForEach(["All"] + Set(items.map(\.category)).sorted(), id: \.self) { name in
              Button(name) { category = name }.buttonStyle(.borderedProminent).buttonBorderShape(
                .capsule
              )
              .tint(category == name ? palette.accent : palette.raised)
            }
          }
        }
        Text("Pick a session to customize and save to My Routines.").font(.subheadline)
          .foregroundStyle(palette.muted)
        if results.isEmpty { ContentUnavailableView.search(text: query) }
        ForEach(results) { item in
          Button {
            selection = item.routine
          } label: {
            HStack(spacing: 14) {
              if let first = item.routine.blocks.first { Art(exercise: first.exercise, size: 60) }
              VStack(alignment: .leading, spacing: 5) {
                Text(item.category.uppercased()).font(.caption2.bold()).foregroundStyle(
                  palette.accent)
                Text(item.routine.name).font(.headline)
                Text(item.routine.countSummary)
                  .foregroundStyle(palette.muted).font(.footnote)
              }
              Spacer()
              Image(systemName: "chevron.right").foregroundStyle(palette.muted)
            }.multilineTextAlignment(.leading).card()
          }.buttonStyle(.plain)
        }
      }.padding().padding(.bottom, 60)
    }.pageSurface().navigationTitle("Explore Routines").navigationBarTitleDisplayMode(.inline)
      .searchable(text: $query, prompt: "Routine, exercise or equipment")
      .onAppear { if items.isEmpty { items = DiscoverRoutine.library(store.catalog) } }
      .sheet(item: $selection) { routine in RoutineEditor(draft: routine, onSaved: { dismiss() }) }
  }
}

struct RoutineEditor: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @Environment(\.dismiss) var dismiss
  @State var draft: Routine
  var onSaved: (() -> Void)? = nil
  @State private var adding = false
  @State private var replacing: Block?
  private var existing: Bool { store.log.routines.contains { $0.id == draft.id } }
  private var conflict: Bool {
    store.log.routines.contains { $0.id != draft.id && $0.name.matchKey == draft.name.matchKey }
  }
  var body: some View {
    NavigationStack {
      List {
        Section {
          TextField("Routine title", text: $draft.name).font(.title3.bold())
            .accessibilityIdentifier("routine-title")
          if conflict {
            Text("There’s already a routine with this name. Choose another.").font(.footnote)
              .foregroundStyle(.orange)
          }
          TextField(
            "Routine instructions",
            text: Binding(get: { draft.instructions ?? "" }, set: { draft.instructions = $0 }),
            axis: .vertical)
          if !store.log.folderNames.isEmpty {
            Picker("Folder", selection: $draft.folder) {
              Text("No Folder").tag(String?.none)
              ForEach(store.log.folderNames, id: \.self) { name in Text(name).tag(Optional(name)) }
            }
          }
        }.listRowBackground(palette.surface)
        Section {
          ForEach($draft.blocks) { $block in
            RoutineBlock(block: $block, blocks: $draft.blocks) { replacing = block }
          }.onDelete { offsets in
            draft.blocks.remove(atOffsets: offsets)
            draft.blocks.clearOrphanedLinks()
          }.onMove {
            draft.blocks.move(fromOffsets: $0, toOffset: $1)
          }
        } header: {
          if !draft.blocks.isEmpty {
            Text(draft.countSummary)
          }
        } footer: {
          if !draft.blocks.isEmpty {
            Text("Tap a set to change its target. Swipe left on an exercise to remove it.")
          }
        }.listRowBackground(palette.surface)
        if draft.blocks.isEmpty {
          ContentUnavailableView(
            "Add your first exercise", systemImage: "dumbbell",
            description: Text("Choose exercises in workout order, then set your targets.")
          )
          .listRowBackground(Color.clear)
        }
      }.pageSurface().scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
          Button {
            adding = true
          } label: {
            Label("Add Exercise", systemImage: "plus").frame(maxWidth: .infinity).blueButton()
          }.accessibilityIdentifier("routine-add")
            .padding(.horizontal).padding(.vertical, 10)
            .background(palette.canvas, ignoresSafeAreaEdges: .bottom)
            .overlay(alignment: .top) { Divider() }
        }
        .navigationTitle(existing ? "Edit Routine" : "New Routine").navigationBarTitleDisplayMode(
          .inline
        )
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Close() }
          ToolbarItemGroup(placement: .primaryAction) {
            if draft.blocks.count > 1 { EditButton() }
            Button("Save") {
              draft.name = draft.name.nonBlank ?? ""
              draft.instructions = draft.instructions?.nonBlank
              var updated = store.log.routines
              if let i = updated.firstIndex(where: { $0.id == draft.id }) {
                updated[i] = draft
              } else {
                updated.insert(draft, at: 0)
              }
              store.log.routines = updated
              dismiss()
              onSaved?()
            }.disabled(!draft.valid || conflict).accessibilityIdentifier("save-routine")
          }
        }
        .sheet(item: $replacing) { old in
          Library(replacing: old) { selection in
            guard let item = selection.first,
              let index = draft.blocks.firstIndex(where: { $0.id == old.id })
            else { return }
            let next = store.log.replacement(
              for: old, with: item, in: Session(blocks: draft.blocks))
            draft.blocks[index] = Block(
              exercise: next.exercise, sets: next.sets.map { $0.next() },
              supersetID: next.supersetID)
          }
        }
        .sheet(isPresented: $adding) {
          Library { selection in
            for e in selection {
              let previous =
                store.log.settings.options.autofillPrevious
                ? store.log.previous(for: e, before: .now)?.sets : nil
              let targets =
                previous?.map {
                  var target = $0.next()
                  target.repRange = nil
                  return target
                } ?? (0..<3).map { _ in Entry() }
              draft.blocks.append(Block(exercise: e, sets: targets))
            }
          }
        }
    }
  }
}

extension Routine {
  var countSummary: String {
    let exercises = blocks.count == 1 ? "1 exercise" : "\(blocks.count) exercises"
    return exercises + " · " + setCountLabel(setCount)
  }
}

private struct RoutineBlock: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @Binding var block: Block
  @Binding var blocks: [Block]
  let replace: () -> Void
  @State private var target: Entry?
  @State private var warmUps = false
  var body: some View {
    let exercise = store.exercise(block.exercise)
    let unit = store.log.settings.weightUnit(for: exercise)
    VStack(alignment: .leading, spacing: 10) {
      SupersetLabel(block: block, blocks: blocks)
      HStack {
        MovementLabel(exercise: exercise)
        Spacer(minLength: 4)
        if blocks.count > 1 {
          SupersetMenu(block: block, blocks: $blocks)
            .labelStyle(.iconOnly).buttonStyle(.borderless).frame(minWidth: 44, minHeight: 44)
        }
        Button("Replace Exercise", systemImage: "arrow.triangle.2.circlepath", action: replace)
          .labelStyle(.iconOnly).buttonStyle(.borderless).frame(minWidth: 44, minHeight: 44)
      }
      if let last = store.log.previous(for: block.exercise) {
        Text(
          "Previous · \(setCountLabel(last.sets.count)) · "
            + last.date.formatted(date: .abbreviated, time: .omitted)
        )
        .font(.footnote).foregroundStyle(palette.muted)
      }
      ForEach(block.sets) { entry in
        Button {
          target = entry
        } label: {
          let text = entry.summary(unit)
          HStack {
            Text(
              entry.warmup
                ? "Warm-up"
                : "Set \(block.sets.prefix { $0.id != entry.id }.filter { !$0.warmup }.count + 1)"
            ).foregroundStyle(palette.muted)
            Spacer()
            Text(text.isEmpty ? "Set target" : text)
            Image(systemName: "chevron.right").font(.caption)
          }.font(.subheadline)
        }.buttonStyle(.borderless).accessibilityIdentifier("routine-set-target")
      }
      if WarmUpPlan.supports(exercise) {
        Button("Add Warm-up Sets", systemImage: "flame") { warmUps = true }
          .buttonStyle(.borderless).font(.subheadline)
      }
      Stepper(
        setCountLabel(block.sets.count),
        onIncrement: {
          block.sets.append(block.sets.last?.next() ?? Entry())
        }, onDecrement: block.sets.count > 1 ? { block.sets.removeLast() } : nil)
    }.padding(.vertical, 6)
      .sheet(isPresented: $warmUps) {
        WarmUpCalculator(block: block) { sets in block.applyWarmUps(sets) }
      }
      .sheet(item: $target) { entry in
        AdjustSet(
          entry: Binding(
            get: { block.sets.first { $0.id == entry.id } ?? entry },
            set: { new in
              if let i = block.sets.firstIndex(where: { $0.id == entry.id }) { block.sets[i] = new }
            }), exercise: block.exercise, planning: true)
      }
  }
}
