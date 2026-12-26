import ImageIO
import SwiftUI
import UniformTypeIdentifiers

extension ExerciseCollection {
  static func load(_ url: URL, base: [Exercise], local: [String: Exercise]) throws -> (
    Data, ExerciseCollection
  ) {
    guard
      try url.resourceValues(forKeys: [.fileSizeKey]).fileSize.map({ $0 <= Self.byteLimit }) == true
    else {
      throw Issue.invalid
    }
    let data = try Data(contentsOf: url)
    let parsed = try ExerciseCollection(data: data, base: base, local: local)
    for row in parsed.byID.values {
      guard let picture = row.picture else { continue }
      guard let source = CGImageSourceCreateWithData(picture as CFData, nil),
        let type = CGImageSourceGetType(source),
        [UTType.jpeg.identifier, UTType.png.identifier].contains(type as String),
        CGImageSourceGetCount(source) == 1,
        let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
        let width = props[kCGImagePropertyPixelWidth] as? Int,
        let height = props[kCGImagePropertyPixelHeight] as? Int,
        (1...1024).contains(width), (1...1024).contains(height),
        CGImageSourceCreateImageAtIndex(source, 0, nil) != nil
      else { throw Issue.invalidPicture(row.name) }
    }
    return (data, parsed)
  }
}

struct CollectionImport: ViewModifier {
  @Environment(Store.self) private var store
  @Binding var choosing: Bool
  @Binding var removing: Bool
  @Binding var showCollection: Bool
  var refresh: () -> Void
  @State private var pending: Pending?
  @State private var issue: String?
  @State private var reading = false

  private struct Pending: Identifiable {
    let id = UUID()
    let contents: Data
    let collection: ExerciseCollection
  }

  func body(content: Content) -> some View {
    content.disabled(reading)
      .overlay {
        if reading {
          ProgressView("Reading exercises…").padding().background(
            .regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        }
      }
      .fileImporter(isPresented: $choosing, allowedContentTypes: [.json]) { result in
        do {
          let url = try result.get()
          let base = store.base
          let local = store.log.overrides
          reading = true
          Task { @MainActor in
            defer { reading = false }
            do {
              let (bytes, parsed) = try await Task.detached(priority: .userInitiated) {
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                return try ExerciseCollection.load(url, base: base, local: local)
              }.value
              pending = Pending(contents: bytes, collection: parsed)
            } catch { issue = error.localizedDescription }
          }
        } catch { issue = error.localizedDescription }
      }
      .sheet(item: $pending) { item in
        NavigationStack {
          List {
            Section {
              LabeledContent("Exercises", value: String(item.collection.orderedIDs.count))
              LabeledContent(
                "Pictures",
                value: String(item.collection.byID.values.filter { $0.picture != nil }.count))
              LabeledContent(
                "Linked to Setline",
                value: String(item.collection.orderedIDs.count - item.collection.additions.count))
            } footer: {
              Text(
                store.collection == nil
                  ? "This collection stays on this iPhone. Your photos and workouts stay as they are."
                  : "This replaces your current collection. Your own photos and saved workouts stay as they are."
              )
            }
            Section("Preview") {
              ForEach(Array(item.collection.orderedIDs.prefix(5)), id: \.self) { id in
                if let row = item.collection.byID[id] {
                  HStack(spacing: 12) {
                    if let data = row.picture, let image = UIImage(data: data) {
                      Image(uiImage: image).resizable().scaledToFill().frame(width: 44, height: 44)
                        .clipShape(Circle())
                    }
                    Text(row.name)
                  }
                }
              }
            }
          }.navigationTitle("Import Collection").navigationBarTitleDisplayMode(.inline)
            .toolbar {
              ToolbarItem(placement: .cancellationAction) { Button("Cancel") { pending = nil } }
              ToolbarItem(placement: .confirmationAction) {
                Button("Import") {
                  pending = nil
                  do {
                    try store.installCollection(item.collection, data: item.contents)
                    showCollection = true
                    refresh()
                  } catch { issue = error.localizedDescription }
                }
              }
            }
        }
      }
      .alert("Remove collection?", isPresented: $removing) {
        Button("Cancel", role: .cancel) {}
        Button("Remove", role: .destructive) {
          do {
            try store.removeCollection()
            showCollection = false
            refresh()
          } catch { issue = error.localizedDescription }
        }
      } message: {
        Text(
          "The imported list and pictures will be removed from this phone. Saved workouts and personal edits will stay."
        )
      }
      .alert(
        "Exercise Collection",
        isPresented: Binding(get: { issue != nil }, set: { if !$0 { issue = nil } })
      ) {
        Button("OK") { issue = nil }
      } message: {
        Text(issue ?? "")
      }
  }
}
