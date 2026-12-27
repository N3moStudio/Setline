import SwiftUI
import UniformTypeIdentifiers

private struct BackupDocument: FileDocument {
  static var readableContentTypes: [UTType] { [.json] }
  var backup: JournalBackup
  init(log: Journal) { backup = JournalBackup(log) }
  init(configuration: ReadConfiguration) throws {
    guard let data = configuration.file.regularFileContents else {
      throw CocoaError(.fileReadCorruptFile)
    }
    backup = try JournalBackup.read(data)
  }
  func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
    FileWrapper(regularFileWithContents: try backup.encoded())
  }
}

struct BackupScreen: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @State private var exporting = false
  @State private var importing = false
  @State private var choosingFolder = false
  @State private var opening = false
  @State private var confirming = false
  @State private var pending: JournalBackup?
  @State private var message = ""

  var body: some View {
    let automatic = store.automaticBackup
    Form {
      Section {
        LabeledContent("Workouts", value: String(store.log.history.count))
        LabeledContent("Measurements", value: String(store.log.measurements.count))
      } header: {
        SettingsHeading("On this iPhone")
      } footer: {
        Text("Backups include readable personal data. Photos stay on this iPhone.")
      }.listRowBackground(palette.surface)
      Section {
        if let folder = automatic.folder {
          LabeledContent("Folder", value: folder)
          if automatic.saving {
            ProgressView("Saving backup…")
          } else if let saved = automatic.saved {
            LabeledContent(
              "Last backup", value: saved.formatted(date: .abbreviated, time: .shortened))
          }
          Button("Back Up Now") { automatic.schedule(store.log, immediately: true) }
            .disabled(!store.canSave || automatic.saving)
          if automatic.saved != nil {
            Menu("Restore Backup") {
              Button("Latest") { open { try await automatic.snapshot(previous: false) } }
              Button("Previous") { open { try await automatic.snapshot(previous: true) } }
            }.disabled(!store.canSave || opening)
          }
          Button("Change Folder") { choosingFolder = true }.disabled(!store.canSave)
          Button("Turn Off Automatic Backups", role: .destructive) { automatic.disable() }
        } else {
          Button("Choose Private Folder", systemImage: "folder.badge.plus") {
            choosingFolder = true
          }.disabled(!store.canSave).accessibilityIdentifier("choose-backup-folder")
        }
        if let issue = automatic.issue {
          Label(issue, systemImage: "exclamationmark.triangle").font(.footnote)
        }
      } header: {
        SettingsHeading("Automatic backups")
      } footer: {
        if automatic.folder == nil {
          Text("Choose a folder in iCloud Drive or Files to turn on backups after changes.")
        } else {
          Text("Keeps the latest two versions. Turning this off leaves saved files in place.")
        }
      }.listRowBackground(palette.surface)
      Section {
        Button("Save Backup to Files") { exporting = true }.disabled(!store.canSave)
        Button("Restore from Files") { importing = true }.disabled(!store.canSave || opening)
      } header: {
        SettingsHeading("Manual backup")
      } footer: {
        Text("Restoring replaces your journal and any active workout.")
      }.listRowBackground(palette.surface)
      if opening { ProgressView("Opening backup…") }
      if !message.isEmpty { Text(message).foregroundStyle(palette.muted) }
    }.settingsPage("Backup & Restore")
      .fileExporter(
        isPresented: $exporting, document: BackupDocument(log: store.log),
        contentType: .json, defaultFilename: "Setline Backup.json"
      ) { result in
        switch result {
        case .success: message = "Backup saved."
        case .failure(let error): message = error.localizedDescription
        }
      }
      .fileImporter(isPresented: $choosingFolder, allowedContentTypes: [.folder]) { result in
        guard case .success(let folder) = result, store.canSave else { return }
        automatic.enable(folder: folder, journal: store.log)
      }
      .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
        if case .success(let file) = result {
          open { try await automatic.imported(file) }
        }
      }
      .alert("Replace the current journal?", isPresented: $confirming, presenting: pending) {
        backup in
        Button("Replace Journal", role: .destructive) {
          do {
            try store.restore(backup)
            message = "Journal restored."
          } catch { message = "Restore failed. Your current journal is unchanged." }
          pending = nil
        }
        Button("Cancel", role: .cancel) { pending = nil }
      } message: { backup in
        Text(
          "This backup from \(backup.created.formatted()) contains \(backup.journal.history.count) workouts and \(backup.journal.measurements.count) measurements. Your current journal will be replaced."
        )
      }
  }

  private func open(_ read: @escaping () async throws -> JournalBackup) {
    guard !opening else { return }
    message = ""
    opening = true
    Task {
      defer { opening = false }
      do {
        pending = try await read()
        confirming = true
      } catch {
        message = "Couldn’t open this backup. Your journal is unchanged."
      }
    }
  }
}
