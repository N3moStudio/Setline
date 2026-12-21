import SwiftUI
import UniformTypeIdentifiers

struct Preferences: View {
  @Environment(Store.self) var store
  @State private var export = false
  var body: some View {
    @Bindable var store = store
    let settings = $store.log.settings
    NavigationStack {
      List {
        Section("Training") {
          NavigationLink {
            Form {
              Section("Calendar") { Toggle("Start weeks on Monday", isOn: settings.monday) }
              Section("During a workout") {
                Toggle("Show exercise notes", isOn: settings.showNotes)
              }
            }.navigationTitle("Workouts")
          } label: {
            Label("Workouts", systemImage: "calendar")
          }
          NavigationLink {
            PlateCalculator()
          } label: {
            Label("Plate Calculator", systemImage: "dumbbell.fill")
          }
          NavigationLink {
            Form {
              Section("Weight") {
                Picker("Weight unit", selection: settings.unit) {
                  Text("Pounds").tag(Unit.lb)
                  Text("Kilograms").tag(Unit.kg)
                }
              }
              Section("Body Measurements") { Text("Circumferences use centimeters.") }
            }.navigationTitle("Units")
          } label: {
            Label("Units", systemImage: "ruler.fill")
          }
          NavigationLink {
            Form {
              Section("Rest timer") {
                Toggle("Show rest timer", isOn: settings.timer)
                Toggle("Start rest after each set", isOn: settings.startRest)
                Toggle("Close the timer when rest ends", isOn: settings.autoClose)
              }
              Section("Default rest") {
                Stepper(
                  "Warm-up sets   " + clock(store.log.settings.warmup), value: settings.warmup,
                  in: 15...900, step: 15)
                Stepper(
                  "Working sets   " + clock(store.log.settings.rest), value: settings.rest,
                  in: 15...900, step: 15)
              }
            }.navigationTitle("Timers")
          } label: {
            Label("Timers", systemImage: "timer")
          }
        }
        Section {
          Button("Export Workouts as CSV", systemImage: "square.and.arrow.up") { export = true }
            .disabled(store.log.history.isEmpty)
        } header: {
          Text("Data")
        } footer: {
          Text(
            "Workout history and photos are stored on this device. CSV includes completed sets in kilograms, seconds and meters."
          )
        }
        Section("About") {
          LabeledContent(
            "Setline",
            value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
              ?? "1.0")
        }
      }
      .navigationTitle("Settings").toolbar {
        ToolbarItem(placement: .cancellationAction) { Close() }
      }
      .fileExporter(
        isPresented: $export, document: CSVDocument(bytes: Data(store.log.csv.utf8)),
        contentType: .commaSeparatedText, defaultFilename: "Setline Workouts.csv"
      ) { result in
        if case let .failure(error) = result { store.message = error.localizedDescription }
      }
    }
  }
}
private struct CSVDocument: FileDocument {
  static var readableContentTypes: [UTType] { [.commaSeparatedText] }
  var bytes: Data
  init(bytes: Data) { self.bytes = bytes }
  init(configuration: ReadConfiguration) throws {
    bytes = configuration.file.regularFileContents ?? Data()
  }
  func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
    FileWrapper(regularFileWithContents: bytes)
  }
}
struct PlateCalculator: View {
  @Environment(Store.self) var store
  @State private var bar = 0.0
  @State private var weight = 0.0
  var body: some View {
    let unit = store.unit
    let result = PlateLoad.calculate(total: weight, bar: bar, unit: unit)
    Form {
      Section {
        LabeledContent("Target (\(unit.rawValue))") {
          TextField("Weight", value: $weight, format: .number).multilineTextAlignment(.trailing)
            .keyboardType(.decimalPad)
        }
        LabeledContent("Bar (\(unit.rawValue))") {
          TextField("Bar", value: $bar, format: .number).multilineTextAlignment(.trailing)
            .keyboardType(.decimalPad)
        }
      } footer: {
        Text("Assumes matching plates on both sides and an unlimited supply of standard plates.")
      }
      Section("Plates per side") {
        if let result {
          ForEach(result.plates.keys.sorted(by: >), id: \.self) { size in
            LabeledContent(
              display(size) + " " + unit.rawValue, value: "× \(result.plates[size] ?? 0)")
          }
          if result.plates.isEmpty { Text("Bar only") }
          if result.unloaded > 0.001 {
            Text(display(result.unloaded) + " " + unit.rawValue + " remains unloaded.")
              .foregroundStyle(.orange)
          }
        } else {
          Text("Enter a target at or above the weight of your bar.")
        }
      }
    }.onAppear {
      bar = unit == .kg ? 20 : 45
      weight = unit == .kg ? 60 : 135
    }.navigationTitle("Plate Calculator")
  }
}
