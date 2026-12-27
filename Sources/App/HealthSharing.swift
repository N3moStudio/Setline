import HealthKit
import SwiftUI

@MainActor @Observable
final class HealthSharing {
  private let health = HKHealthStore()
  private let defaults: UserDefaults
  private let workout = HKObjectType.workoutType()
  private let weight = HKQuantityType(.bodyMass)
  private(set) var workouts: Bool
  private(set) var bodyWeight: Bool
  private(set) var requesting = false
  private(set) var issue: String?
  private var lastVersion = 0
  private var pending = [UUID: HealthExport]()

  init(directory: URL) {
    let name = directory.lastPathComponent
    defaults = name == "Setline" ? .standard : UserDefaults(suiteName: name) ?? .standard
    workouts = defaults.bool(forKey: "appleHealth.workouts")
    bodyWeight = defaults.bool(forKey: "appleHealth.weight")
  }

  func enable(workoutType: Bool, _ enabled: Bool) async {
    guard !requesting else { return }
    let type: HKSampleType = workoutType ? workout : weight
    if enabled {
      requesting = true
      defer { requesting = false }
      do {
        try await health.requestAuthorization(toShare: [type], read: [])
        guard health.authorizationStatus(for: type) == .sharingAuthorized else {
          issue = "Allow Setline to write this data in Health to turn on sharing."
          return
        }
      } catch {
        issue = "Apple Health is unavailable. Check permissions and app signing."
        return
      }
    }
    if workoutType {
      defaults.set(enabled, forKey: "appleHealth.workouts")
      workouts = enabled
    } else {
      defaults.set(enabled, forKey: "appleHealth.weight")
      bodyWeight = enabled
    }
    if !enabled {
      pending = pending.filter { _, item in
        if case .bodyMass = item.kind { return workoutType }
        return !workoutType
      }
    }
    if pending.isEmpty { issue = nil }
  }

  func send(_ item: HealthExport?) {
    guard let item else { return }
    let sampleType: HKSampleType
    if case .bodyMass = item.kind {
      guard bodyWeight else { return }
      sampleType = weight
    } else {
      guard workouts else { return }
      sampleType = workout
    }
    guard health.authorizationStatus(for: sampleType) == .sharingAuthorized else {
      issue = "Check Setline permissions in Health. Your log is saved on this iPhone."
      return
    }
    // Stable ID and a newer revision let HealthKit replace the earlier sample on edit.
    lastVersion = max(lastVersion + 1, Int(Date.now.timeIntervalSince1970 * 1000))
    let version = lastVersion
    pending[item.id] = item
    Task {
      do {
        try await write(item, version: version)
        if pending[item.id] == item { pending[item.id] = nil }
        if pending.isEmpty { issue = nil }
      } catch {
        guard pending[item.id] == item else { return }
        issue = "Couldn’t send an update to Health. Your Setline log is saved."
      }
    }
  }

  func retry(in journal: Journal) {
    let ids = Array(pending.keys)
    for id in ids {
      pending[id] = nil
      if let session = journal.history.first(where: { $0.id == id }) {
        send(HealthExport(session))
      } else if let weight = journal.measurements.first(where: { $0.id == id }) {
        send(HealthExport(weight))
      }
    }
  }
  var canRetry: Bool { !pending.isEmpty }

  private func write(_ item: HealthExport, version: Int) async throws {
    let metadata: [String: Any] = [
      HKMetadataKeySyncIdentifier: "studio.n3mo.setline." + item.id.uuidString,
      HKMetadataKeySyncVersion: NSNumber(value: version),
    ]
    let configuration = HKWorkoutConfiguration()
    switch item.kind {
    case .bodyMass(let kg):
      let sample = HKQuantitySample(
        type: weight, quantity: HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: kg),
        start: item.start, end: item.end, metadata: metadata)
      try await health.save(sample)
      return
    case .strength: configuration.activityType = .traditionalStrengthTraining
    case .cardio: configuration.activityType = .mixedCardio
    case .mixed: configuration.activityType = .crossTraining
    }
    let builder = HKWorkoutBuilder(
      healthStore: health, configuration: configuration, device: .local())
    do {
      try await builder.beginCollection(at: item.start)
      try await builder.addMetadata(metadata)
      try await builder.endCollection(at: item.end)
      _ = try await builder.finishWorkout()
    } catch {
      builder.discardWorkout()
      throw error
    }
  }
}

struct HealthPreferences: View {
  @Environment(Store.self) private var store
  @Environment(\.palette) private var palette
  var body: some View {
    let sharing = store.health
    Form {
      if HKHealthStore.isHealthDataAvailable() {
        Section {
          Toggle(
            "Workouts",
            isOn: Binding(
              get: { sharing.workouts },
              set: { enabled in
                Task { await sharing.enable(workoutType: true, enabled) }
              }))
          Toggle(
            "Body weight",
            isOn: Binding(
              get: { sharing.bodyWeight },
              set: { enabled in
                Task { await sharing.enable(workoutType: false, enabled) }
              }))
        } header: {
          SettingsHeading("Send to Apple Health")
        } footer: {
          Text(
            "Shares workouts with a duration and body weights you log from now on. Editing a saved workout sends it again. Notes and photos stay private."
          )
        }.disabled(sharing.requesting).listRowBackground(palette.surface)
        Section {
          Text("To remove a shared entry, delete it in Health too. Setline only writes to Health.")
            .font(.footnote).foregroundStyle(palette.muted)
          if let issue = sharing.issue {
            Text(issue)
            if sharing.canRetry { Button("Retry") { sharing.retry(in: store.log) } }
          }
        }.listRowBackground(palette.surface)
      } else {
        Text("Apple Health isn’t available on this device.")
      }
    }.settingsPage("Apple Health")
  }
}
