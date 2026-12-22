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

struct TransferView: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  var singleRoutine: Routine?
  var singleExercise: Exercise?
  @State private var scope = ExportScope.all
  @State private var includeNotes = false
  @State private var importing = false
  @State private var reading = false
  @State private var package: SetlinePack?
  @State private var preview: ImportPlan?
  @State private var update = false
  @State private var notice = ""
  @State private var exporting = false
  @State private var file = ExportDocument(Data())
  @State private var type = UTType.json
  @State private var report = false
  private var single: Bool { singleRoutine != nil || singleExercise != nil }
  private var disabled: Bool {
    if single { return false }
    switch scope {
    case .changes: return store.log.overrides.isEmpty
    case .routines: return store.log.routines.isEmpty
    case .history: return store.log.history.isEmpty
    default: return false
    }
  }
  var body: some View {
    Form {
      if !single {
        Section {
          Button("Choose File", systemImage: "square.and.arrow.down") { importing = true }.disabled(
            reading)
          if reading { ProgressView("Checking file…") }
        } header: {
          Text("Import")
        } footer: {
          Text(
            "Choose a Hevy workout CSV, a Setline export or an exercise spreadsheet saved as CSV or TSV. Review the changes before importing."
          )
        }.listRowBackground(palette.surface)
        if let package {
          Section("Review import") {
            Toggle("Update matching exercise IDs", isOn: $update)
              .onChange(of: update) { _, _ in plan(package) }
            if let preview {
              importSummary(preview)
              Button("Import Changes") { apply(package) }
                .disabled(preview.changes == 0).accessibilityIdentifier("apply-import")
            }
            Button("Cancel", role: .cancel) { reset() }
          }.listRowBackground(palette.surface)
        }
      }
      Section {
        if let item = singleRoutine {
          Text(item.name)
        } else if let item = singleExercise {
          Text(item.name)
        } else {
          Picker("Include", selection: $scope) {
            ForEach(ExportScope.allCases, id: \.self) { Text($0.rawValue).tag($0) }
          }
        }
        Toggle("Include notes & instructions", isOn: $includeNotes)
        Button("Save Setline File", systemImage: "doc.badge.arrow.up") { save(csv: false) }
          .disabled(disabled)
        if singleExercise != nil || (!single && scope.supportsCSV) {
          Button("Save CSV", systemImage: "tablecells") { save(csv: true) }.disabled(disabled)
        }
      } header: {
        Text("Export")
      } footer: {
        Text(
          "Setline JSON preserves sets, exercise links and rest settings. Photos, body measurements and profile details stay private. For a full journal, use Backup and Restore."
        )
      }.listRowBackground(palette.surface)
      if !single {
        Section {
          Button("Prepare Workout Review", systemImage: "text.document") { report = true }.disabled(
            store.log.history.isEmpty)
        } footer: {
          Text("Preview a report for ChatGPT. Nothing is sent automatically.")
        }
      }
    }.pageSurface().navigationTitle(single ? "Export" : "Import & Export")
      .navigationBarTitleDisplayMode(.inline)
      .fileImporter(
        isPresented: $importing,
        allowedContentTypes: [.json, .commaSeparatedText, .tabSeparatedText, .plainText]
      ) { result in
        do { try read(result.get()) } catch { notice = error.localizedDescription }
      }
      .fileExporter(
        isPresented: $exporting, document: file, contentType: type,
        defaultFilename: "Setline "
          + (singleRoutine?.name ?? singleExercise?.name ?? scope.rawValue)
      ) { result in
        if case let .failure(error) = result { notice = error.localizedDescription }
      }
      .sheet(isPresented: $report) { ReportView(workouts: store.log.history) }
      .alert(
        "Setline", isPresented: Binding(get: { !notice.isEmpty }, set: { if !$0 { notice = "" } })
      ) {
        Button("OK") { notice = "" }
      } message: {
        Text(notice)
      }
  }
  @ViewBuilder private func importSummary(_ plan: ImportPlan) -> some View {
    LabeledContent("New exercises", value: "\(plan.exercises.count)")
    LabeledContent("Updated exercises & timers", value: "\(plan.edited.count)")
    LabeledContent("New pinned notes", value: "\(plan.pinnedCount)")
    LabeledContent("Routines", value: "\(plan.routines.count)")
    LabeledContent("Completed workouts", value: "\(plan.workouts.count)")
    LabeledContent("Completed sets", value: "\(plan.workouts.reduce(0){$0 + $1.completed})")
    if !plan.routines.isEmpty || !plan.exercises.isEmpty || !plan.edited.isEmpty
      || !plan.workouts.isEmpty
    {
      DisclosureGroup("Items to import") {
        ForEach(plan.exercises) { Text($0.name) }
        ForEach(plan.edited) { Text($0.name + ($0.restSeconds.map { " · " + clock($0) } ?? "")) }
        ForEach(plan.routines) { Text($0.name + " · \($0.setCount) sets") }
        ForEach(plan.workouts) {
          Text($0.name + " · " + $0.start.formatted(date: .numeric, time: .omitted))
        }
      }
    }
    Text(
      "\(plan.matched) exercises matched. \(plan.skipped) duplicate routines or workouts skipped. Empty cues and rest defaults can be filled. Existing notes stay unchanged."
    ).font(.footnote).foregroundStyle(palette.muted)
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
        package = incoming
        plan(incoming)
      } catch { notice = error.localizedDescription }
    }
  }
  private func reset() {
    package = nil
    preview = nil
    update = false
  }
  private func plan(_ pack: SetlinePack) {
    do {
      preview = try ImportPlan(pack, into: store.log, catalog: store.base, updateMatches: update)
    } catch {
      preview = nil
      notice = error.localizedDescription
    }
  }
  private func apply(_ pack: SetlinePack) {
    do {
      let next = try ImportPlan(pack, into: store.log, catalog: store.base, updateMatches: update)
      try store.replaceJournal(next.applying(to: store.log))
      reset()
      notice =
        "Import complete. Added \(next.workouts.count) workouts, \(next.routines.count) routines and \(next.exercises.count) new exercises."
    } catch { notice = error.localizedDescription }
  }
  private func save(csv: Bool) {
    let journal = store.log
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
    let output = SetlinePack.export(
      journal, exercises: exercises, routines: routines, workouts: workouts,
      includeNotes: includeNotes)
    do {
      if csv {
        let text =
          workouts.isEmpty
          ? SetlineCSV.library(output) : SetlineCSV.workouts(workouts, includeNotes: includeNotes)
        file = ExportDocument(Data(text.utf8))
        type = .commaSeparatedText
      } else {
        file = ExportDocument(try output.encoded())
        type = .json
      }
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
