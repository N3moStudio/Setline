import Charts
import PhotosUI
import SwiftUI

struct MeasurementTile: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  let kind: String
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text(kind).font(.subheadline.bold())
        Spacer()
        Image(systemName: "chevron.right").font(.caption)
      }
      if let item = store.log.measurements.filter({ $0.kind == kind }).max(by: { $0.when < $1.when }
      ) {
        Text(
          display(store.log.settings.options.displayed(item, weight: store.unit)) + " "
            + store.log.settings.options.measurementUnit(kind, weight: store.unit))
      } else {
        Label("Add", systemImage: "plus").foregroundStyle(palette.muted)
      }
    }.frame(minHeight: 75, alignment: .top).card()
  }
}
struct BodyTrend: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  let kind: String
  @State private var add = false
  var body: some View {
    let entries = store.log.measurements.filter { $0.kind == kind }.sorted { $0.when > $1.when }
    List {
      Section("Trend") {
        if entries.isEmpty {
          ContentUnavailableView(
            "No History Yet", systemImage: "chart.xyaxis.line",
            description: Text("Add a measurement to see your trend."))
        } else {
          Chart(entries.reversed()) { m in
            LineMark(
              x: .value("Date", m.when),
              y: .value(kind, store.log.settings.options.displayed(m, weight: store.unit))
            ).symbol(
              .circle
            ).foregroundStyle(palette.accent)
          }.frame(height: 180)
        }
      }.listRowBackground(palette.surface)
      Section("History") {
        if entries.isEmpty { Text("No entries logged yet.").foregroundStyle(palette.muted) }
        ForEach(entries) { m in
          LabeledContent(
            m.when.formatted(date: .abbreviated, time: .shortened),
            value: display(store.log.settings.options.displayed(m, weight: store.unit)) + " "
              + store.log.settings.options.measurementUnit(kind, weight: store.unit))
        }.onDelete { offsets in
          let ids = Set(offsets.map { entries[$0].id })
          store.log.measurements.removeAll { ids.contains($0.id) }
        }
      }.listRowBackground(palette.surface)
    }.pageSurface().navigationTitle(kind).navigationBarTitleDisplayMode(.inline)
      .toolbar { Button("Add measurement", systemImage: "plus") { add = true } }
      .sheet(isPresented: $add) { MeasurementForm(kind: kind) }
  }
}
struct MeasurementForm: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  @Environment(\.dismiss) var dismiss
  let kind: String
  @State private var value: Double?
  @State private var when = Date()
  var body: some View {
    NavigationStack {
      Form {
        HStack {
          TextField("Amount", value: $value, format: .number).keyboardType(.decimalPad)
          Text(store.log.settings.options.measurementUnit(kind, weight: store.unit))
            .foregroundStyle(palette.muted)
        }
        DatePicker("Date", selection: $when, in: ...Date.now)
      }.pageSurface().navigationTitle(kind).navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Close() }
          ToolbarItem(placement: .confirmationAction) {
            Button("Save") {
              guard let value else { return }
              let amount = store.log.settings.options.storedValue(
                value, kind: kind, weight: store.unit)
              store.log.measurements.insert(
                Measurement(when: when, kind: kind, value: amount), at: 0)
              dismiss()
            }.disabled(
              (value ?? 0) <= 0 || !(value ?? 0).isFinite
                || (kind == "Body Fat %" && (value ?? 0) > 100))
          }
        }
    }.presentationDetents([.medium])
  }
}
struct PhotoCard: View {
  @Environment(\.palette) private var palette
  @Environment(Store.self) var store
  let title: String
  let filename: String?
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      RoundedRectangle(cornerRadius: 15).fill(palette.raised).frame(height: 200)
        .overlay {
          if let filename, let image = UIImage(contentsOfFile: store.file(filename).path) {
            Image(uiImage: image).resizable().scaledToFill()
          } else {
            Image(systemName: title == "Then" ? "photo" : "camera.fill").font(.title)
              .foregroundStyle(palette.muted)
          }
        }.clipShape(RoundedRectangle(cornerRadius: 15))
      Text(title).font(.headline)
      if filename == nil { Text("No photo yet").foregroundStyle(palette.muted).font(.caption) }
    }.card(padding: 12)
  }
}
struct PhotoJournal: View {
  @Environment(Store.self) var store
  @State private var selection: PhotosPickerItem?
  @State private var error = false
  var body: some View {
    ScrollView {
      LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())]) {
        ForEach(Array(store.log.photos.enumerated()), id: \.element) { index, filename in
          PhotoCard(title: "Photo \(index+1)", filename: filename)
            .contextMenu {
              Button("Remove Photo", role: .destructive) {
                do {
                  try FileManager.default.removeItem(at: store.file(filename))
                  store.log.photos.removeAll { $0 == filename }
                } catch { self.error = true }
              }
            }
        }
      }
      if store.log.photos.isEmpty {
        ContentUnavailableView("No Photos Yet", systemImage: "photo.on.rectangle")
      }
      PhotosPicker(selection: $selection, matching: .images) {
        Label("Add Photo", systemImage: "plus").blueButton()
      }
    }.pageSurface().padding().navigationTitle("Photos")
      .task(id: selection) {
        guard let selection else { return }
        do {
          guard let data = try await selection.loadTransferable(type: Data.self),
            let image = UIImage(data: data),
            let bytes = image.preparingThumbnail(of: CGSize(width: 1400, height: 1400))?.jpegData(
              compressionQuality: 0.85)
          else { throw CocoaError(.fileReadCorruptFile) }
          let filename = UUID().uuidString + ".jpg"
          try bytes.write(to: store.file(filename), options: [.atomic, .completeFileProtection])
          store.log.photos.append(filename)
        } catch { self.error = true }
        self.selection = nil
      }.alert("Photo could not be updated", isPresented: $error) { Button("OK") {} }
  }
}
