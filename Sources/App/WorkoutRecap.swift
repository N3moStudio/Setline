import SwiftUI

extension WorkoutRecord {
  fileprivate func amount(_ number: Double) -> String {
    let value = display(measure.displayValue(number, unit: unit))
    switch measure {
    case .heaviest, .max, .setVolume, .volume: return value + " " + unit.rawValue
    case .duration, .totalTime: return clock(Int(number))
    case .distance, .totalDistance: return value + " m"
    case .totalReps, .reps:
      let reps = value + (number == 1 ? " rep" : " reps")
      return measure == .reps && repsPerSide ? reps + " per side" : reps
    }
  }
}

struct RecordBadge: View {
  @Environment(\.palette) private var palette
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var bounce = false
  let record: WorkoutRecord
  var body: some View {
    HStack {
      Image(systemName: "trophy.fill").foregroundStyle(palette.accent)
        .symbolEffect(.bounce, value: bounce)
        .onAppear { if !reduceMotion { bounce = true } }
      VStack(alignment: .leading, spacing: 2) {
        Text("New record · " + record.measure.rawValue).font(.subheadline.bold())
        Text(record.amount(record.current) + "  ·  Previous " + record.amount(record.prior))
          .font(.footnote.monospacedDigit())
      }
      Spacer(minLength: 0)
    }.padding(10).background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
      .accessibilityElement(children: .combine)
  }
}

struct WorkoutRecords: View {
  @Environment(Store.self) private var store
  @Environment(\.palette) private var palette
  let session: Session
  var body: some View {
    let results = store.log.achievements(in: session)
    if !results.isEmpty {
      VStack(alignment: .leading, spacing: 12) {
        Label("Personal records", systemImage: "trophy").font(.headline)
          .foregroundStyle(palette.accent).accessibilityAddTraits(.isHeader)
        ForEach(results) { record in
          VStack(alignment: .leading, spacing: 4) {
            Text(store.libraryName(record.exercise)).font(.subheadline.bold())
            Text(record.measure.rawValue).font(.caption).foregroundStyle(palette.muted)
            Text(record.amount(record.prior) + " → " + record.amount(record.current))
              .font(.subheadline.monospacedDigit())
          }.accessibilityElement(children: .combine)
        }
      }.frame(maxWidth: .infinity, alignment: .leading).card()
    }
  }
}

struct WorkoutRecap: View {
  @Environment(Store.self) private var store
  @Environment(\.palette) private var palette
  let session: Session
  let done: () -> Void
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        Label("Workout saved", systemImage: "checkmark.circle.fill").foregroundStyle(palette.accent)
          .accessibilityIdentifier("workout-saved")
        Text(session.displayName).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
        WorkoutMetrics(session: session)
        if !session.muscles.isEmpty {
          MuscleMap(muscles: session.muscles).frame(height: 200).frame(maxWidth: .infinity)
            .accessibilityHidden(true)
          Text(session.muscles.sorted().joined(separator: " · ")).font(.subheadline)
            .foregroundStyle(palette.muted)
        }
        WorkoutRecords(session: session)
        ForEach(session.blocks) { block in
          HStack {
            Text(store.libraryName(block.exercise))
            Spacer()
            Text(setCountLabel(block.completedSets.count)).foregroundStyle(palette.muted)
          }.font(.subheadline)
        }
      }.padding()
    }.pageSurface().navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("Done", action: done).accessibilityIdentifier("close-recap")
        }
      }
  }
}

struct WorkoutOrder: View {
  @Environment(Store.self) private var store
  @Environment(\.dismiss) private var dismiss
  @Binding var blocks: [Block]
  var body: some View {
    NavigationStack {
      List {
        ForEach(blocks) { item in
          HStack {
            Art(exercise: item.exercise, size: 38)
            Text(store.libraryName(item.exercise))
          }
        }.onMove { indices, destination in
          blocks.move(fromOffsets: indices, toOffset: destination)
        }
      }.environment(\.editMode, .constant(.active))
        .navigationTitle("Reorder Exercises").navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
        }
    }
  }
}
