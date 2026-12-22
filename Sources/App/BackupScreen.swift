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
  @State private var confirming = false
  @State private var pending: JournalBackup?
  @State private var message = ""
  var body: some View {
    Form {
      Section {
        LabeledContent("Workouts", value: String(store.log.history.count))
        LabeledContent("Measurements", value: String(store.log.measurements.count))
      } header: {
        Text("On this iPhone")
      } footer: {
        Text(
          "Save your journal to Files or iCloud Drive. It includes your measurements, workouts, exercise edits, notes and settings. Choose a private location. The JSON file is readable by anyone who can open it."
        )
      }.listRowBackground(palette.surface)
      Section {
        Button("Save Backup to Files") { exporting = true }
        Button("Restore from Files") { importing = true }
      } footer: {
        Text(
          "Restoring a Setline backup replaces your journal, including any workout in progress. Photos stay on this device and are excluded from backups."
        )
      }.listRowBackground(palette.surface)
      if !message.isEmpty { Text(message).foregroundStyle(palette.muted) }
    }.pageSurface()
      .navigationTitle("Backup and Restore")
      .fileExporter(
        isPresented: $exporting, document: BackupDocument(log: store.log),
        contentType: .json, defaultFilename: "Setline Backup.json"
      ) { result in
        switch result {
        case .success: message = "Backup saved."
        case .failure(let error): message = error.localizedDescription
        }
      }
      .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
        do {
          let url = try result.get()
          let access = url.startAccessingSecurityScopedResource()
          defer { if access { url.stopAccessingSecurityScopedResource() } }
          let data = try Data(contentsOf: url, options: .mappedIfSafe)
          pending = try JournalBackup.read(data)
          confirming = true
        } catch {
          message = "Could not open this Setline backup. Your journal is unchanged."
        }
      }
      .confirmationDialog(
        "Replace the current journal?", isPresented: $confirming,
        titleVisibility: .visible, presenting: pending
      ) { backup in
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
}
