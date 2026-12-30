import SwiftUI
import UIKit
import UniformTypeIdentifiers

private struct ExportDocument: FileDocument {
  static var readableContentTypes: [UTType] {
    [
      .json, .commaSeparatedText, .plainText,
      UTType(filenameExtension: "md", conformingTo: .plainText) ?? .plainText,
    ]
  }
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

/// Files providers may advertise a CSV or JSON as generic data. Ask for local
/// copies, then let the Setline parser validate the content, regardless of UTI.
private struct ImportPicker: UIViewControllerRepresentable {
  let finish: ([URL]) -> Void

  func makeCoordinator() -> Coordinator { Coordinator(finish) }

  func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.data], asCopy: true)
    picker.allowsMultipleSelection = true
    picker.delegate = context.coordinator
    return picker
  }

  func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {}

  final class Coordinator: NSObject, UIDocumentPickerDelegate {
    let finish: ([URL]) -> Void
    init(_ finish: @escaping ([URL]) -> Void) { self.finish = finish }
    func documentPicker(
      _ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]
    ) {
      finish(urls)
    }
    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { finish([]) }
  }
}

private enum TransferPage: Hashable {
  case direction, sources, destinations, examples, categories, authorize, items, exportReview,
    importReview, mixed, units, receipt
}

struct TransferView: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @Environment(\.dismiss) private var dismiss
  var singleRoutine: Routine?
  var singleExercise: Exercise?
  var routinesOnly = false

  @State private var path = [TransferPage]()
  @State private var target = TransferTarget.setline
  @State private var batch = TransferBatch(.routines)
  @State private var period = 0
  @State private var receipt: TransferReceipt?
  @State private var pending: TransferReceipt?
  @State private var output = TransferFile("Setline.json", Data())
  @State private var exporting = false
  @State private var importing = false
  @State private var pasting = false
  @State private var pastedText = ""
  @State private var report = false
  @State private var notice = ""
  @State private var busy = false
  @State private var staged: ImportFiles?
  @State private var strongUnits = [Int: Unit]()
  @State private var filenames = [String]()
  @State private var fileError: String?
  @State private var hevyKey = ""
  @State private var client: HevyClient?
  @State private var fromHevy = false
  @State private var confirmSend = false

  @State private var excludedRoutines = Set<UUID>()
  @State private var skippedRoutines = 0
  @State private var selection = HistorySelection()
  @State private var inspecting: Session?
  @State private var package: SetlinePack?
  @State private var mixed: SetlinePack?
  @State private var remaining: SetlinePack?
  @State private var preview: ImportPlan?
  @State private var update = false
  @State private var routineImport = false

  private var single: Bool { singleRoutine != nil || singleExercise != nil }
  private var page: TransferPage { path.last ?? (single ? .destinations : .direction) }
  private var title: String {
    switch page {
    case .direction: return routinesOnly ? "Import & Export Routines" : "Import & Export"
    case .sources: return "Import from"
    case .destinations: return singleRoutine != nil ? "Export Routine" : "Export to"
    case .examples: return "Sample Files"
    case .categories: return fromHevy ? "Import from Hevy" : "Export to " + target.rawValue
    case .authorize: return "Connect Hevy"
    case .items: return batch.part.rawValue
    case .exportReview: return target == .codex ? "History for Codex" : "Review Export"
    case .importReview: return routineImport ? "Review Routines" : "Review Import"
    case .units: return "Strong weight units"
    case .mixed: return "Choose what to import"
    case .receipt: return receipt?.incoming == true ? "Import Complete" : "Export Complete"
    }
  }

  var body: some View {
    Form {
      if let fileError {
        Section {
          Label("Nothing imported", systemImage: "exclamationmark.triangle").font(.headline)
          Text(fileError)
          Button("Choose Files Again") { chooseFiles() }
        }.listRowBackground(palette.surface)
      }
      if filenames.count > 1 && (page == .mixed || page == .importReview) {
        Section {
          DisclosureGroup("\(filenames.count) files selected") {
            ForEach(filenames.indices, id: \.self) { Text(filenames[$0]) }
          }
        }.listRowBackground(palette.surface)
      }
      content
    }
    .id(page)
    .settingsPage(title)
    .scrollDismissesKeyboard(.interactively)
    .navigationBarBackButtonHidden(!path.isEmpty)
    .toolbar(path.isEmpty ? .automatic : .hidden, for: .tabBar)
    .toolbar {
      if !path.isEmpty && page != .receipt {
        ToolbarItem(placement: .topBarLeading) {
          Button {
            back()
          } label: {
            Image(systemName: "chevron.left")
          }
          .accessibilityLabel("Back").accessibilityIdentifier("transfer-back").disabled(busy)
        }
      }
    }
    .disabled(busy)
    .safeAreaInset(edge: .bottom, spacing: 0) {
      if busy {
        ProgressView("Working…").padding().frame(maxWidth: .infinity).background(palette.canvas)
      } else {
        controls
      }
    }
    .interactiveDismissDisabled(busy)
    .onChange(of: selection) { _, value in
      if let package {
        if !value.excluded.isEmpty { update = false }
        plan(package)
      }
    }
    .sheet(isPresented: $importing) {
      ImportPicker { urls in
        importing = false
        if !urls.isEmpty { read(urls) }
      }.ignoresSafeArea()
    }
    .fileExporter(
      isPresented: $exporting, document: ExportDocument(output.data),
      contentType: outputType, defaultFilename: (output.filename as NSString).deletingPathExtension
    ) { result in
      defer { pending = nil }
      switch result {
      case .success:
        if let pending { complete(pending) } else { notice = "Saved " + output.filename }
      case .failure(let error):
        if (error as NSError).code != NSUserCancelledError { notice = error.localizedDescription }
      }
    }
    .sheet(item: $inspecting) { item in
      WorkoutDateReview(workout: item, start: selection.starts[item.id] ?? item.start) { date in
        selection.starts[item.id] = date
      }
    }
    .sheet(isPresented: $report) { ReportView(workouts: store.log.history) }
    .sheet(isPresented: $pasting) { PasteWorkoutHistory(text: $pastedText) { accept($0) } }
    .alert(
      "Setline", isPresented: Binding(get: { !notice.isEmpty }, set: { if !$0 { notice = "" } })
    ) {
      Button("OK") { notice = "" }
    } message: {
      Text(notice)
    }
    .alert("Send to Hevy?", isPresented: $confirmSend) {
      Button("Cancel", role: .cancel) {}
      Button("Send") { sendHevy() }
    } message: {
      Text(
        "Create " + batch.summary + " in your Hevy account. "
          + (batch.part == .history
            ? "Workouts are private." : "Routine visibility follows your Hevy settings."))
    }
  }

  private var outputType: UTType {
    switch (output.filename as NSString).pathExtension {
    case "json": return .json
    case "csv": return .commaSeparatedText
    case "md": return UTType(filenameExtension: "md", conformingTo: .plainText) ?? .plainText
    default: return .plainText
    }
  }

  @ViewBuilder private var content: some View {
    switch page {
    case .direction:
      Section {
        route("Import", "Bring data into Setline", "arrow.down.left", "transfer-import") {
          path.append(.sources)
        }
        route("Export", "Send data from Setline", "arrow.up.right", "transfer-export") {
          path.append(.destinations)
        }
      } header: {
        SettingsHeading("Import or export?")
      }
      .listRowBackground(palette.surface)
    case .sources: sources
    case .destinations: destinations
    case .examples: examples
    case .categories: categories
    case .authorize: authorization
    case .items: items
    case .exportReview: exportReview
    case .units:
      if let staged {
        Section {
          ForEach(staged.strongIndices, id: \.self) { i in
            Picker(staged.files[i].filename, selection: $strongUnits[i]) {
              Text("Choose").tag(nil as Unit?)
              Text("lb").tag(Unit.lb as Unit?)
              Text("kg").tag(Unit.kg as Unit?)
            }
          }
        } header: {
          SettingsHeading("Weight unit for each Strong file")
        } footer: {
          Text("Unlabelled distances are in km.")
        }
        .listRowBackground(palette.surface)
      }
    case .mixed:
      if let mixed {
        Section {
          route(
            "Routines", TransferPart.routines.count(mixed.routines.count), "square.stack",
            "mixed-routines"
          ) { accept(mixed, onlyRoutines: true) }
          route(
            "Workout history", TransferPart.history.count(mixed.workouts.count), "calendar",
            "mixed-history"
          ) { accept(mixed.onlyWorkouts()) }
          route("Everything", "Include exercises and notes", "doc", "mixed-all") {
            accept(mixed, all: true)
          }
        }.listRowBackground(palette.surface)
      }
    case .importReview: if let package { review(package) }
    case .receipt: if let receipt { completion(receipt) }
    }
  }

  private func route(
    _ name: String, _ detail: String, _ symbol: String, _ identifier: String,
    disabled: Bool = false, action: @escaping () -> Void
  ) -> some View {
    Button(action: action) {
      HStack(spacing: 12) {
        Image(systemName: symbol).font(.title3).frame(width: 26).foregroundStyle(palette.accent)
        VStack(alignment: .leading, spacing: 4) {
          Text(name).font(.body.weight(.medium)).foregroundStyle(palette.text)
          if !detail.isEmpty {
            Text(detail).font(.subheadline).foregroundStyle(palette.muted).fixedSize(
              horizontal: false, vertical: true)
          }
        }.multilineTextAlignment(.leading)
        Spacer(minLength: 2)
        Image(systemName: "chevron.right").font(.caption).foregroundStyle(palette.muted)
      }.padding(.vertical, 7).frame(minHeight: 48).contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityIdentifier(identifier).disabled(disabled).opacity(
      disabled ? 0.5 : 1)
  }

  private var sources: some View {
    Group {
      Section {
        route("Choose Files", "Select one or more JSON, CSV or TSV files", "folder", "import-file")
        {
          fromHevy = false
          target = .setline
          chooseFiles()
        }
        if !routinesOnly {
          route(
            "Paste workout history", "From ChatGPT or copied text", "doc.on.clipboard",
            "paste-workout-history"
          ) {
            fromHevy = false
            target = .setline
            resetFiles()
            pasting = true
          }
        }
        route(
          "Hevy", routinesOnly ? "Saved routines" : "Routines or workout history",
          "arrow.left.arrow.right", "transfer-hevy"
        ) {
          resetFiles()
          fromHevy = true
          target = .hevy
          if routinesOnly { start(.routines) } else { path.append(.categories) }
        }
      }.listRowBackground(palette.surface)
      Section {
        route(
          "Sample files", "Download templates and AI instructions", "arrow.down.doc",
          "transfer-samples"
        ) {
          resetFiles()
          path.append(.examples)
        }
      }.listRowBackground(palette.surface)
    }
  }
  private var examples: some View {
    Section {
      ForEach(ImportExample.allCases) { example in
        route(example.title, example.filename, "arrow.down.doc", "sample-" + example.rawValue) {
          write(TransferFile(example.filename, example.data), outcome: nil)
        }
      }
      Button("Copy AI instructions", systemImage: "doc.on.doc") {
        UIPasteboard.general.string = ImportExample.instructions.text
        notice = "Instructions copied."
      }
    } header: {
      SettingsHeading("Download a template")
    } footer: {
      Text(
        "Give the template and instructions to your AI. Choose the file it returns under Import and review it before saving. Samples contain fictional data."
      )
    }
    .listRowBackground(palette.surface)
  }
  private var destinations: some View {
    Section {
      destination(.setline, "doc", "Save a Setline file")
      if singleExercise == nil {
        destination(.hevy, "arrow.left.arrow.right", "Personal Hevy Pro connection")
        if !routinesOnly && singleRoutine == nil {
          destination(.codex, "doc.text", "Workout history as Markdown")
        }
        destination(.chat, "bubble.left", "Copy or save a training summary")
      }
      if !routinesOnly && singleRoutine == nil {
        destination(.csv, "tablecells", "CSV for Numbers, Excel or Sheets")
      }
    }.listRowBackground(palette.surface)
  }
  private func destination(_ value: TransferTarget, _ icon: String, _ detail: String) -> some View {
    route(value.rawValue, detail, icon, "transfer-" + value.rawValue.lowercased()) {
      target = value
      fromHevy = false
      if singleRoutine != nil || routinesOnly {
        start(.routines)
      } else if singleExercise != nil {
        start(.library)
      } else if value == .codex {
        start(.history)
      } else {
        path.append(.categories)
      }
    }
  }
  @ViewBuilder private var categories: some View {
    Section {
      ForEach(target.parts, id: \.self) { part in
        let count = size(part)
        route(
          part.rawValue, fromHevy ? "" : part.count(count),
          part == .history ? "calendar" : (part == .routines ? "square.stack" : "doc"),
          "transfer-" + (part == .history ? "history" : part.rawValue.lowercased()),
          disabled: !fromHevy && count == 0
        ) { start(part) }
      }
    } header: {
      SettingsHeading(
        fromHevy ? "What would you like to import?" : "What would you like to export?")
    }
    .listRowBackground(palette.surface)
    if target == .hevy {
      Section {
        if fromHevy {
          route("Choose Hevy CSV", "One or more workout files", "doc", "import-hevy-csv") {
            chooseFiles()
          }
        } else {
          route(
            "Strong CSV for Hevy", "Workout history only", "tablecells", "strong-csv",
            disabled: store.log.history.isEmpty
          ) {
            target = .strong
            start(.history)
          }
        }
      } header: {
        SettingsHeading("Without a connection")
      } footer: {
        if !fromHevy {
          Text("Hevy only supports original Strong files. It may reject a converted CSV.")
        }
      }
      .listRowBackground(palette.surface)
    }
    if target == .chat {
      Section {
        Button("Prepare Workout Review", systemImage: "text.document") { report = true }.disabled(
          store.log.history.isEmpty)
      }.listRowBackground(palette.surface)
    }
  }
  private func size(_ part: TransferPart) -> Int {
    switch part {
    case .history: return store.log.history.count
    case .routines: return store.log.routines.count
    case .changes: return store.log.overrides.count
    case .library: return store.library.count
    case .all: return store.library.count + store.log.history.count + store.log.routines.count
    }
  }
  private var authorization: some View {
    Section {
      SecureField("Personal API key", text: $hevyKey)
        .textInputAutocapitalization(.never).autocorrectionDisabled().privacySensitive()
        .accessibilityIdentifier("hevy-key")
      if let url = URL(string: "https://developers.hevy.com/api-key") {
        Link("Get my Hevy Pro key", destination: url)
      }
    } header: {
      SettingsHeading("Your Hevy account")
    } footer: {
      Text(
        "Use your own key. It goes directly to Hevy and is kept in memory until you leave this transfer. Never share it in files or messages."
      )
    }
    .listRowBackground(palette.surface)
  }
  private var visibleIDs: Set<UUID> {
    if batch.part == .routines { return Set(batch.routines.map(\.id)) }
    return Set(batch.visibleWorkouts(days: period).map(\.id))
  }
  @ViewBuilder private var items: some View {
    if batch.part == .history && batch.workouts.count > 1 {
      Picker("Dates", selection: $period) {
        Text("All dates").tag(0)
        Text("7 days").tag(7)
        Text("30 days").tag(30)
      }.pickerStyle(.segmented).listRowBackground(Color.clear)
    }
    let visible = visibleIDs
    Section {
      if batch.part == .routines {
        ForEach(batch.routines) { r in item(r.id, r.name, r.countSummary) }
      } else {
        ForEach(batch.workouts.filter { visible.contains($0.id) }) { session in
          item(
            session.id, session.displayName,
            session.start.formatted(date: .abbreviated, time: .shortened))
        }
      }
      if visible.isEmpty { Text("No workouts in this period.").foregroundStyle(palette.muted) }
    } header: {
      HStack {
        Text("\(batch.selected.count) selected").foregroundStyle(palette.text)
        Spacer()
        Button(visible.isSubset(of: batch.selected) ? "Deselect All" : "Select All") {
          batch.toggle(visible)
        }
        .disabled(visible.isEmpty).frame(minHeight: 44).accessibilityIdentifier("select-all")
      }.font(.subheadline.weight(.medium)).textCase(nil)
    } footer: {
      let hidden = batch.selected.subtracting(visible).count
      if hidden > 0 { Text("\(hidden) selected outside these dates.") }
    }.listRowBackground(palette.surface)
  }
  private func item(_ id: UUID, _ label: String, _ info: String) -> some View {
    let selected = batch.selected.contains(id)
    return Button {
      batch.toggle([id])
    } label: {
      HStack(spacing: 12) {
        Image(systemName: selected ? "checkmark.circle.fill" : "circle").font(.title3)
          .foregroundStyle(selected ? palette.accent : palette.muted)
        VStack(alignment: .leading, spacing: 4) {
          Text(label).font(.headline)
          Text(info).font(.subheadline).foregroundStyle(palette.muted)
        }.multilineTextAlignment(.leading)
      }.frame(maxWidth: .infinity, minHeight: 48, alignment: .leading).contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
  }

  @ViewBuilder private var exportReview: some View {
    Section {
      if !single || receipt != nil {
        if batch.part == .routines || batch.part == .history {
          route(batch.summary, summaryNames, "checklist", "edit-transfer-selection") {
            period = 0
            path.append(.items)
          }
        } else {
          Text(batch.summary)
        }
      } else {
        Text(singleRoutine?.name ?? singleExercise?.name ?? batch.summary)
      }
      Toggle("Include notes", isOn: $batch.includeNotes).accessibilityIdentifier("transfer-notes")
    } header: {
      SettingsHeading(target == .codex ? "Markdown file" : target.rawValue)
    } footer: {
      if target == .hevy || target == .strong {
        Text(
          "Weights use kg. 10 reps per side becomes 20 total. "
            + (target == .strong
              ? "Superset groups won’t transfer. Hevy may reject this file."
              : "Custom exercises must match a Hevy exercise."))
      } else if target == .codex || target == .chat {
        Text("Save or copy your selection. Nothing uploads automatically.")
      } else {
        Text("Photos and measurements stay on this device.")
      }
    }.listRowBackground(palette.surface)
    if target == .codex || target == .chat {
      Section {
        Button("Copy text", systemImage: "doc.on.doc") {
          UIPasteboard.general.string = batch.markdown(store.log)
          complete(exportReceipt())
        }
        DisclosureGroup("Preview text") {
          Text(batch.markdown(store.log)).font(.callout).textSelection(.enabled)
        }
      }.listRowBackground(palette.surface)
    }
  }
  private var summaryNames: String {
    let names = batch.chosenRoutines.map(\.name) + batch.chosenWorkouts.map(\.displayName)
    let shown = names.prefix(4).joined(separator: " · ")
    return names.count > 4 ? shown + " · +\(names.count - 4)" : shown
  }

  @ViewBuilder private func completion(_ result: TransferReceipt) -> some View {
    Section {
      Label(result.summary, systemImage: "checkmark.circle.fill").font(.headline).foregroundStyle(
        palette.text
      ).padding(.vertical, 8)
    }.listRowBackground(palette.surface)
    if let next = result.next(hasHistory: !store.log.history.isEmpty) {
      Section {
        VStack(alignment: .leading, spacing: 10) {
          Text(next.title).font(.headline)
          Text(nextDetail(next, result)).foregroundStyle(palette.muted).font(.subheadline)
          Button(nextTitle(next)) { follow(next, result) }
            .buttonStyle(.bordered).frame(minHeight: 44).accessibilityIdentifier("transfer-next")
        }.padding(.vertical, 8)
      } header: {
        SettingsHeading("Next")
      }.listRowBackground(palette.surface)
    }
  }
  private func nextTitle(_ next: TransferFollowUp) -> String {
    switch next {
    case .codex: return "Review file"
    case .importHistory where remaining == nil && client == nil: return "Choose Files"
    default: return "Review history"
    }
  }
  private func nextDetail(_ next: TransferFollowUp, _ result: TransferReceipt) -> String {
    switch next {
    case .codex: return TransferPart.history.count(result.workouts.count) + " · Markdown file"
    case .exportHistory(let channel):
      return TransferPart.history.count(store.log.history.count) + " · " + channel.rawValue
    case .importHistory:
      if let remaining {
        return TransferPart.history.count(remaining.workouts.count) + " in this file"
      }
      return client == nil
        ? "Choose one or more workout files." : "Review completed workouts from Hevy."
    }
  }
  private func primary(
    _ label: String, _ id: String, _ enabled: Bool = true, action: @escaping () -> Void
  ) -> some View {
    Button(action: action) { Text(label).frame(maxWidth: .infinity).blueButton() }
      .disabled(!enabled).opacity(enabled ? 1 : 0.45).accessibilityIdentifier(id)
      .padding(.horizontal, 20).padding(.vertical, 10).background(palette.canvas)
  }
  @ViewBuilder private var controls: some View {
    switch page {
    case .units:
      if let staged {
        primary(
          "Review Files", "review-files", staged.strongIndices.allSatisfy { strongUnits[$0] != nil }
        ) {
          parse(staged)
        }
      }
    case .authorize:
      primary("Continue", "hevy-continue", hevyKey.nonBlank != nil) { authorize() }
    case .items:
      primary(
        batch.count == 0 ? "Review selection" : "Review " + batch.summary, "review-export",
        batch.count > 0
      ) {
        if path.dropLast().last == .exportReview {
          path.removeLast()
        } else {
          path.append(.exportReview)
        }
      }
    case .exportReview:
      if target == .hevy {
        primary("Send to Hevy", "send-hevy", client != nil && batch.count > 0) {
          confirmSend = true
        }
      } else {
        primary(saveTitle, saveID, batch.count > 0) { save() }
      }
    case .receipt: primary("Done", "transfer-done") { done() }
    case .importReview:
      if let package {
        primary(actionTitle, "apply-import", (preview?.changes ?? 0) > 0) { apply(package) }
      }
    default: EmptyView()
    }
  }
  private var saveTitle: String {
    switch target {
    case .setline: return "Save Setline File"
    case .codex, .chat: return "Save Markdown File"
    default: return "Save CSV"
    }
  }
  private var saveID: String {
    switch target {
    case .setline: return "save-setline"
    case .codex, .chat: return "save-markdown"
    default: return "save-csv"
    }
  }

  private var actionTitle: String {
    if routineImport {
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
    if routineImport {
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
      routineImport ? pack.routineSubset(into: store.log, excluding: excludedRoutines) : pack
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
      if (!routineImport && !preview.routines.isEmpty) || !preview.exercises.isEmpty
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
          if !routineImport && !preview.routines.isEmpty {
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
  private func back() {
    guard !busy, !path.isEmpty else { return }
    let old = page
    fileError = nil
    if old == .units {
      staged = nil
      strongUnits = [:]
    }
    if old == .items && path.dropLast().last == .exportReview && batch.count == 0 {
      // Return to the previous step, never to a review with no items.
      path.removeLast()
    }
    path.removeLast()
    if old == .importReview { clearReview() }
    if page != .mixed { filenames = [] }
    if old == .mixed { mixed = nil }
    if page == .categories && target == .strong { target = .hevy }
    if page == .sources || page == .destinations || page == .direction || page == .categories {
      hevyKey = ""
      client = nil
      if page != .categories { fromHevy = false }
    }
    if page == .receipt { target = receipt?.target ?? .setline }
    if page == .authorize { client = nil }
  }

  private func done() {
    resetFiles()
    hevyKey = ""
    client = nil
    receipt = nil
    remaining = nil
    mixed = nil
    batch = TransferBatch(.routines)
    pending = nil
    output = TransferFile("Setline.json", Data())
    pastedText = ""
    clearReview()
    path = []
    fromHevy = false
    if single { dismiss() }
  }

  private func start(_ part: TransferPart) {
    period = 0
    let exercises: [Exercise]
    if let singleExercise {
      exercises = [singleExercise]
    } else if part == .changes {
      exercises = store.log.overrides.values.sorted { $0.name < $1.name }
    } else {
      exercises = part == .library || part == .all ? store.library : []
    }
    batch = TransferBatch(
      part, routines: singleRoutine.map { [$0] } ?? store.log.routines,
      workouts: store.log.history, exercises: exercises, selectAll: single)
    if target == .hevy { path.append(.authorize) } else { chooseItems() }
  }
  private func chooseItems() {
    if single || (batch.part != .history && batch.part != .routines) {
      path.append(.exportReview)
    } else {
      path.append(.items)
    }
  }
  private func authorize() {
    do {
      let connection = try HevyClient(apiKey: hevyKey)
      hevyKey = ""
      client = connection
      if fromHevy { downloadHevy(connection, part: batch.part) } else { chooseItems() }
    } catch { notice = error.localizedDescription }
  }
  private func downloadHevy(_ connection: HevyClient, part: TransferPart) {
    guard !busy else { return }
    busy = true
    let library = store.library
    Task {
      defer { busy = false }
      do {
        let incoming = try await connection.download(
          part == .routines ? .routines : .workouts, library: library)
        accept(incoming, onlyRoutines: part == .routines)
      } catch { notice = error.localizedDescription }
    }
  }
  private func sendHevy() {
    guard !busy, let client, target == .hevy, page == .exportReview else { return }
    let pack = batch.pack(store.log)
    let library = store.library
    busy = true
    Task {
      defer { busy = false }
      do {
        let result = try await client.upload(pack, library: library)
        guard result.created > 0 else {
          notice = "All selected items are already in Hevy. Nothing was sent."
          return
        }
        let skipped = result.skipped == 0 ? "" : " · \(result.skipped) skipped"
        let outcome = TransferReceipt(
          target: .hevy, incoming: false,
          summary: batch.part.count(result.created) + " sent to Hevy" + skipped,
          routines: batch.part == .routines ? result.created : 0,
          workouts: batch.chosenWorkouts.filter { result.createdWorkoutIDs.contains($0.id) })
        complete(outcome)
      } catch { notice = error.localizedDescription }
    }
  }

  private func exportReceipt() -> TransferReceipt {
    TransferReceipt(
      target: target, incoming: false, summary: batch.summary + " exported",
      routines: batch.chosenRoutines.count, workouts: batch.chosenWorkouts)
  }

  private func write(_ file: TransferFile, outcome: TransferReceipt?) {
    pending = outcome
    output = file
    exporting = true
  }
  private func save() {
    do {
      let file = try batch.file(target, journal: store.log) { store.libraryName($0) }
      write(file, outcome: exportReceipt())
    } catch { notice = error.localizedDescription }
  }

  private func complete(_ result: TransferReceipt) {
    if result.target != .hevy || result.routines == 0 { client = nil }
    hevyKey = ""
    resetFiles()
    receipt = result
    path = [.receipt]
    mixed = nil
    batch = TransferBatch(.routines)
    if !result.incoming || result.routines == 0 { remaining = nil }
  }

  private func follow(_ next: TransferFollowUp, _ prior: TransferReceipt) {
    period = 0
    switch next {
    case .codex:
      target = .codex
      batch = prior.codexBatch()
      path.append(.exportReview)
    case .exportHistory(let channel):
      target = channel
      batch = TransferBatch(.history, workouts: store.log.history, selectAll: true)
      path.append(.exportReview)
    case .importHistory:
      fileError = nil
      if let remaining {
        accept(remaining)
      } else if let client {
        downloadHevy(client, part: .history)
      } else {
        chooseFiles()
      }
    }
  }

  private func resetFiles() {
    staged = nil
    strongUnits = [:]
    fileError = nil
    filenames = []
  }

  private func chooseFiles() {
    guard !busy else { return }
    if page == .units { path.removeLast() }
    resetFiles()
    importing = true
  }

  private func read(_ urls: [URL]) {
    busy = true
    Task {
      do {
        let files = try await Task.detached(priority: .userInitiated) {
          try ImportFiles(urls: urls)
        }.value
        if files.strongIndices.isEmpty {
          parse(files)
        } else {
          busy = false
          staged = files
          path.append(.units)
        }
      } catch {
        busy = false
        fileError = error.localizedDescription
      }
    }
  }

  private func parse(_ files: ImportFiles) {
    let library = store.library
    let units = strongUnits
    fileError = nil
    busy = true
    Task {
      defer { busy = false }
      do {
        let incoming = try await Task.detached(priority: .userInitiated) {
          try files.combined(library: library, units: units)
        }.value
        if routinesOnly && receipt == nil && incoming.routines.isEmpty {
          throw TransferError("Choose a file containing routines. Use Profile for workout history.")
        }
        filenames = files.files.map(\.filename)
        if receipt != nil {
          guard !incoming.workouts.isEmpty else {
            throw TransferError("Choose files with completed workouts.")
          }
          accept(incoming.onlyWorkouts())
        } else {
          let referenced = Set(incoming.routines.flatMap { $0.blocks.map(\.exercise.id) })
          let hasLibrary = incoming.exercises.contains { !referenced.contains($0.id) }
          let includeLibrary = !routinesOnly && incoming.workouts.isEmpty && hasLibrary
          accept(incoming, onlyRoutines: routinesOnly, all: includeLibrary)
        }
      } catch { fileError = error.localizedDescription }
    }
  }

  private func clearReview() {
    excludedRoutines = []
    skippedRoutines = 0
    routineImport = false
    package = nil
    preview = nil
    update = false
    selection = HistorySelection()
  }
  private func accept(_ incoming: SetlinePack, onlyRoutines: Bool = false, all: Bool = false) {
    clearReview()
    if !onlyRoutines && !all && !incoming.routines.isEmpty && !incoming.workouts.isEmpty {
      mixed = incoming
      path.append(.mixed)
      return
    }
    routineImport =
      onlyRoutines || (!all && !incoming.routines.isEmpty && incoming.workouts.isEmpty)
    var sorted = incoming
    if routineImport {
      guard !incoming.routines.isEmpty else {
        notice = "No routines found. Choose a Setline routine file or use the Hevy connection."
        return
      }
      remaining = incoming.workouts.isEmpty ? nil : incoming.onlyWorkouts()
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
    path.append(.importReview)
  }

  private func makePlan(_ pack: SetlinePack) throws -> ImportPlan? {
    let subset =
      routineImport ? pack.routineSubset(into: store.log, excluding: excludedRoutines) : pack
    guard !routineImport || !subset.routines.isEmpty else { return nil }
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
      clearReview()
      pastedText = ""
      let counts = [
        (next.workouts.count, "workout"), (next.routines.count, "routine"),
        (next.exercises.count, "new exercise"), (next.edited.count, "exercise update"),
        (next.pinnedCount, "pinned note"),
      ]
      let added = counts.compactMap { count, name in
        count > 0 ? "\(count) " + name + (count == 1 ? "" : "s") : nil
      }
      let summary = "Imported " + added.formatted(.list(type: .and)) + "."
      complete(
        TransferReceipt(
          target: target, incoming: true, summary: summary, routines: next.routines.count,
          workouts: next.workouts))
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
