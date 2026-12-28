import SwiftUI
import UniformTypeIdentifiers

private struct ExportDocument: FileDocument {
  static var readableContentTypes: [UTType] { [.json, .commaSeparatedText, .plainText] }
  var bytes: Data
  init(_ bytes: Data) { self.bytes = bytes }
  init(configuration: ReadConfiguration) throws {
    guard let data = configuration.file.regularFileContents else {
      throw CocoaError(.fileReadCorruptFile)
    }
    bytes = data
  }
  func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
    FileWrapper(regularFileWithContents: bytes)
  }
}

private enum ExportScope: String, CaseIterable {
  case library = "Exercise library"
  case changes = "Custom & edited exercises"
  case routines = "Routines"
  case history = "Workout history"
  case all = "Library, routines & workouts"
  var supportsCSV: Bool { self != .routines && self != .all }
}

private enum ExportFormat {
  case setline, csv, strong
}

struct TransferView: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  var singleRoutine: Routine?
  var singleExercise: Exercise?
  var routinesOnly = false
  @State private var excludedRoutines = Set<UUID>()
  @State private var skippedRoutines = 0
  @State private var scope = ExportScope.all
  @State private var includeNotes = false
  @State private var importing = false
  @State private var pasting = false
  @State private var pastedText = ""
  @State private var selection = HistorySelection()
  @State private var inspecting: Session?
  @State private var reading = false
  @State private var package: SetlinePack?
  @State private var preview: ImportPlan?
  @State private var update = false
  @State private var notice = ""
  @State private var exporting = false
  @State private var file = ExportDocument(Data())
  @State private var format = ExportFormat.setline
  @State private var report = false
  private var single: Bool { singleRoutine != nil || singleExercise != nil }
  private var exportScope: ExportScope { routinesOnly ? .routines : scope }
  private var heading: String {
    if package != nil { return routinesOnly ? "Review Routines" : "Review Import" }
    if singleRoutine != nil { return "Export Routine" }
    if routinesOnly { return "Import & Export Routines" }
    return single ? "Export" : "Import & Export"
  }
  private var disabled: Bool {
    if single { return false }
    switch exportScope {
    case .changes: return store.log.overrides.isEmpty
    case .routines: return store.log.routines.isEmpty
    case .history: return store.log.history.isEmpty
    default: return false
    }
  }
  var body: some View {
    Form {
      if let package {
        review(package)
      } else if !single {
        Section {
          if !routinesOnly {
            Button("Paste Workout History", systemImage: "doc.on.clipboard") { pasting = true }
              .accessibilityIdentifier("paste-workout-history").disabled(reading)
          }
          Button(routinesOnly ? "Import Routines" : "Import File", systemImage: "folder") {
            importing = true
          }.disabled(reading).accessibilityIdentifier("import-file")
          if reading { ProgressView("Checking file…") }
        } header: {
          SettingsHeading("Import")
        } footer: {
          Text(
            routinesOnly
              ? "Setline JSON or Hevy CSV with routine templates."
              : "Setline, Hevy, JSON, CSV or TSV."
          )
        }.listRowBackground(palette.surface)
      }
      if package == nil {
        Section {
          if let item = singleRoutine {
            Text(item.name)
          } else if let item = singleExercise {
            Text(item.name)
          } else if routinesOnly {
            LabeledContent("My Routines", value: "\(store.log.routines.count)")
          } else {
            Picker("Include", selection: $scope) {
              ForEach(ExportScope.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
          }
          Toggle("Include notes & instructions", isOn: $includeNotes)
          Button(
            routinesOnly ? "Export All Routines" : "Save Setline File",
            systemImage: "doc.badge.arrow.up"
          ) { save(.setline) }
          .disabled(disabled).accessibilityIdentifier("save-setline")
          if singleExercise != nil || (!single && exportScope.supportsCSV) {
            Button("Save CSV", systemImage: "tablecells") { save(.csv) }.disabled(disabled)
          }
          if !single && exportScope == .history {
            Button("Save Strong CSV for Hevy", systemImage: "arrow.up.doc") { save(.strong) }
              .disabled(disabled).accessibilityIdentifier("save-strong-csv")
          }
        } header: {
          SettingsHeading("Export")
        } footer: {
          if routinesOnly {
            Text("For one routine, touch and hold its card and tap Export.")
          } else if !single && exportScope == .history {
            Text(
              "Strong CSV uses kg and combined reps. 10 per side becomes 20. Hevy only officially supports direct Strong exports, so this file may not import."
            )
          } else {
            Text("Excludes photos and measurements.")
          }
        }.listRowBackground(palette.surface)
        if !single && !routinesOnly {
          Section {
            Button("Prepare Workout Review", systemImage: "text.document") { report = true }
              .disabled(
                store.log.history.isEmpty)
          } footer: {
            Text("Preview before sharing with ChatGPT.")
          }
        }
      }
    }.settingsPage(heading)
      .navigationBarBackButtonHidden(package != nil)
      .toolbar(package == nil ? .automatic : .hidden, for: .tabBar)
      .toolbar {
        if package != nil {
          ToolbarItem(placement: .cancellationAction) { Button("Cancel") { reset() } }
        }
      }
      .safeAreaInset(edge: .bottom, spacing: 0) {
        if let package {
          Button {
            apply(package)
          } label: {
            Text(actionTitle).frame(maxWidth: .infinity).blueButton()
          }.disabled((preview?.changes ?? 0) == 0)
            .opacity((preview?.changes ?? 0) == 0 ? 0.45 : 1)
            .accessibilityIdentifier("apply-import")
            .padding(.horizontal, 20).padding(.vertical, 10).background(palette.canvas)
        }
      }
      .onChange(of: selection) { _, value in
        if let package {
          if !value.excluded.isEmpty { update = false }
          plan(package)
        }
      }
      .navigationBarTitleDisplayMode(.inline)
      .fileImporter(
        isPresented: $importing,
        allowedContentTypes: [.json, .commaSeparatedText, .tabSeparatedText, .plainText]
      ) { result in
        do { try read(result.get()) } catch { notice = error.localizedDescription }
      }
      .fileExporter(
        isPresented: $exporting, document: file,
        contentType: format == .setline ? .json : .commaSeparatedText,
        defaultFilename: format == .strong
          ? "Setline Strong CSV - Combined reps"
          : "Setline "
            + (singleRoutine?.name ?? singleExercise?.name ?? exportScope.rawValue)
      ) { result in
        if case let .failure(error) = result { notice = error.localizedDescription }
      }
      .sheet(item: $inspecting) { item in
        WorkoutDateReview(workout: item, start: selection.starts[item.id] ?? item.start) { date in
          selection.starts[item.id] = date
        }
      }
      .sheet(isPresented: $report) { ReportView(workouts: store.log.history) }
      .sheet(isPresented: $pasting) {
        PasteWorkoutHistory(text: $pastedText) { accept($0) }
      }
      .alert(
        "Setline", isPresented: Binding(get: { !notice.isEmpty }, set: { if !$0 { notice = "" } })
      ) {
        Button("OK") { notice = "" }
      } message: {
        Text(notice)
      }
  }
  private var actionTitle: String {
    if routinesOnly {
      let count = preview?.routines.count ?? 0
      return count == 1
        ? "Import 1 Routine" : (count == 0 ? "Import Routines" : "Import \(count) Routines")
    }
    guard let preview else { return "Import" }
    let n = preview.workouts.count
    if n > 0 && preview.routines.isEmpty && preview.edited.isEmpty {
      return "Import \(n) " + (n == 1 ? "Workout" : "Workouts")
    }
    return "Import Changes"
  }

  @ViewBuilder private func review(_ pack: SetlinePack) -> some View {
    let history = !pack.workouts.isEmpty
    if routinesOnly {
      Section {
        ForEach(pack.routines) { routine in
          let selected = !excludedRoutines.contains(routine.id)
          Button {
            if selected {
              excludedRoutines.insert(routine.id)
            } else {
              excludedRoutines.remove(routine.id)
            }
            update = false
            plan(pack)
          } label: {
            HStack(spacing: 12) {
              Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(selected ? palette.accent : palette.muted)
              VStack(alignment: .leading, spacing: 4) {
                Text(routine.name).font(.headline)
                Text(routine.countSummary).font(.subheadline).foregroundStyle(palette.muted)
              }.multilineTextAlignment(.leading)
            }.frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).contentShape(
              Rectangle())
          }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
        }
      } header: {
        SettingsHeading("Choose routines")
      } footer: {
        if skippedRoutines > 0 {
          Text(
            skippedRoutines == 1 ? "1 duplicate skipped." : "\(skippedRoutines) duplicates skipped."
          )
        }
      }.listRowBackground(palette.surface)
    }
    let subset =
      routinesOnly ? pack.routineSubset(into: store.log, excluding: excludedRoutines) : pack
    if history {
      WorkoutChoices(workouts: pack.workouts, selection: $selection, inspecting: $inspecting)
      if pack.exercises.contains(where: \.usesPerSideReps) {
        Text("Only sets marked per side count twice. Reps from Hevy stay as logged.")
          .font(.footnote).foregroundStyle(palette.muted).listRowBackground(Color.clear)
      }
    }
    if !subset.cues.isEmpty
      || pack.workouts.contains(where: {
        $0.blocks.contains { $0.pinnedAtFinish?.nonBlank != nil }
      })
    {
      Section {
        Toggle("Show pinned notes next time", isOn: $selection.keepPins)
          .tint(palette.accent).padding(.vertical, 6)
      }.listRowBackground(palette.surface)
    }
    if let preview {
      if preview.skipped > 0 {
        Text(preview.skipped == 1 ? "1 duplicate skipped" : "\(preview.skipped) duplicates skipped")
          .foregroundStyle(palette.muted).listRowBackground(Color.clear)
      }
      if (!routinesOnly && !preview.routines.isEmpty) || !preview.exercises.isEmpty
        || !preview.edited.isEmpty
        || (!history && preview.pinnedCount > 0)
      {
        Section(history ? "Also importing" : "Import summary") {
          if !preview.exercises.isEmpty {
            DisclosureGroup("New exercises (\(preview.exercises.count))") {
              ForEach(preview.exercises) { Text($0.name) }
            }
          }
          if !preview.edited.isEmpty {
            DisclosureGroup("Exercise updates (\(preview.edited.count))") {
              ForEach(preview.edited) {
                Text($0.name + ($0.restSeconds.map { " · " + clock($0) } ?? ""))
              }
            }
          }
          if !routinesOnly && !preview.routines.isEmpty {
            DisclosureGroup("Routines (\(preview.routines.count))") {
              ForEach(preview.routines) { Text($0.name) }
            }
          }
          if !history && preview.pinnedCount > 0 {
            LabeledContent("New pinned notes", value: "\(preview.pinnedCount)")
          }
        }.listRowBackground(palette.surface)
      }
      if preview.changes == 0 && preview.skipped == 0 && selection.excluded.isEmpty {
        Text("Everything is already in your library.").foregroundStyle(palette.muted)
      }
    }
    if selection.excluded.isEmpty && !subset.exercises.isEmpty
      && (update
        || subset.exercises.contains { item in
          let existing =
            store.log.overrides[item.id] ?? store.catalog.first(where: { $0.id == item.id })
          return existing != nil && existing != item
        })
    {
      Section {
        Toggle("Update matching exercises", isOn: $update)
          .onChange(of: update) { _, _ in plan(pack) }
      } footer: {
        Text("Replace matching exercise details with those from the file.")
      }.listRowBackground(palette.surface)
    }
    if !selection.excluded.isEmpty && !pack.routines.isEmpty {
      Text("Only selected workouts and their exercises will be imported.").foregroundStyle(
        palette.muted)
    }
  }
  private func read(_ url: URL) throws {
    reset()
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    let handle = try FileHandle(forReadingFrom: url)
    defer { try? handle.close() }
    let data = try handle.read(upToCount: 32 * 1024 * 1024 + 1) ?? Data()
    let library = store.library
    reading = true
    Task {
      defer { reading = false }
      do {
        let incoming = try await Task.detached(priority: .userInitiated) {
          try SetlinePack.read(data, library: library)
        }.value
        accept(incoming)
      } catch { notice = error.localizedDescription }
    }
  }
  private func reset() {
    excludedRoutines = []
    skippedRoutines = 0
    package = nil
    preview = nil
    update = false
    selection = HistorySelection()
  }
  private func accept(_ incoming: SetlinePack) {
    reset()
    var sorted = incoming
    if routinesOnly {
      guard !incoming.routines.isEmpty else {
        notice =
          "No routines found. Choose a Setline routine file or a Hevy CSV with rows named TEMPLATE - Name - NOT COMPLETED."
        return
      }
      sorted = incoming.routineSubset(into: store.log)
      skippedRoutines = incoming.routines.count - sorted.routines.count
      guard !sorted.routines.isEmpty else {
        notice = "These routines are already saved. Nothing was changed."
        return
      }
    }
    sorted.workouts.sort { $0.start > $1.start }
    package = sorted
    plan(sorted)
  }
  private func makePlan(_ pack: SetlinePack) throws -> ImportPlan? {
    let subset =
      routinesOnly ? pack.routineSubset(into: store.log, excluding: excludedRoutines) : pack
    guard !routinesOnly || !subset.routines.isEmpty else { return nil }
    return try ImportPlan(
      subset, into: store.log, catalog: store.catalog, updateMatches: update, selection: selection)
  }
  private func plan(_ pack: SetlinePack) {
    do {
      preview = try makePlan(pack)
    } catch {
      preview = nil
      notice = error.localizedDescription
    }
  }
  private func apply(_ pack: SetlinePack) {
    do {
      guard let next = try makePlan(pack), next.changes > 0 else { return }
      try store.replaceJournal(next.applying(to: store.log))
      reset()
      pastedText = ""
      let counts = [
        (next.workouts.count, "workout"), (next.routines.count, "routine"),
        (next.exercises.count, "new exercise"), (next.edited.count, "exercise update"),
        (next.pinnedCount, "pinned note"),
      ]
      let added = counts.compactMap { count, name in
        count > 0 ? "\(count) " + name + (count == 1 ? "" : "s") : nil
      }
      notice = "Imported " + added.formatted(.list(type: .and)) + "."
    } catch { notice = error.localizedDescription }
  }
  private func save(_ format: ExportFormat) {
    let journal = store.log
    let scope = exportScope
    var exercises = [Exercise]()
    var routines = [Routine]()
    var workouts = [Session]()
    if let singleRoutine {
      routines = [singleRoutine]
    } else if let singleExercise {
      exercises = [singleExercise]
    } else {
      if scope == .all || scope == .library { exercises = store.library }
      if scope == .changes { exercises = journal.overrides.values.sorted { $0.name < $1.name } }
      if scope == .all || scope == .routines { routines = journal.routines }
      if scope == .all || scope == .history { workouts = journal.history }
    }
    do {
      switch format {
      case .strong:
        let text = try SetlineCSV.strongWorkouts(workouts, includeNotes: includeNotes) {
          store.libraryName($0)
        }
        file = ExportDocument(Data(text.utf8))
      case .csv where !workouts.isEmpty:
        file = ExportDocument(Data(SetlineCSV.workouts(workouts, includeNotes: includeNotes).utf8))
      case .csv, .setline:
        let output = SetlinePack.export(
          journal, exercises: exercises, routines: routines, workouts: workouts,
          includeNotes: includeNotes)
        if format == .csv {
          file = ExportDocument(Data(SetlineCSV.library(output).utf8))
        } else {
          file = ExportDocument(try output.encoded())
        }
      }
      self.format = format
      exporting = true
    } catch { notice = error.localizedDescription }
  }
}

struct ReportView: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @Environment(\.dismiss) var dismiss
  let workouts: [Session]
  @State private var notes = false
  @State private var compare = true
  @State private var copied = false
  @State private var export = false
  @State private var error = ""
  var body: some View {
    let text = store.log.report(for: workouts, includeNotes: notes, compare: compare)
    NavigationStack {
      VStack(spacing: 14) {
        Toggle("Include all notes", isOn: $notes)
        Toggle("Compare previous sets", isOn: $compare)
        Text("Read the report before copying or sharing it with ChatGPT. No automatic uploads.")
          .font(.footnote).foregroundStyle(palette.muted)
        ScrollView {
          Text(text).font(.callout).frame(maxWidth: .infinity, alignment: .leading).textSelection(
            .enabled
          ).card(palette.raised)
        }
        if !error.isEmpty { Text(error).foregroundStyle(.orange) }
        HStack {
          Button(copied ? "Copied" : "Copy", systemImage: "doc.on.doc") {
            UIPasteboard.general.string = text
            copied = true
          }
          Spacer()
          Button("Save", systemImage: "folder") { export = true }
          Spacer()
          ShareLink(item: text)
        }.buttonStyle(.bordered)
      }.padding().navigationTitle("Workout Review").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Close() } }
        .onChange(of: text) { _, _ in copied = false }
        .fileExporter(
          isPresented: $export, document: ExportDocument(Data(text.utf8)), contentType: .plainText,
          defaultFilename: "Setline Workout Review.txt"
        ) { result in
          if case let .failure(issue) = result { error = issue.localizedDescription }
        }
    }
  }
}
