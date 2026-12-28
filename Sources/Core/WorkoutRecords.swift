import Foundation

struct WorkoutRecord: Identifiable, Equatable {
  let exercise: Exercise
  let measure: ExerciseMeasure
  let prior: Double
  let current: Double
  let unit: Unit
  var repsPerSide = false
  var id: String { exercise.id + "/" + measure.rawValue }
}

extension Journal {
  /// A first session establishes a baseline. Compare only work done before this
  /// workout, including when viewing a corrected or backdated session.
  func achievements(in session: Session, for exerciseID: String? = nil) -> [WorkoutRecord] {
    let past = history.filter { $0.id != session.id && $0.start < session.start }
    guard !past.isEmpty else { return [] }
    var result = [WorkoutRecord]()
    var seen = Set<String>()
    for block in session.blocks where exerciseID == nil || block.exercise.id == exerciseID {
      let ex = block.exercise
      guard seen.insert(ex.id).inserted else { continue }
      let entries = session.blocks.filter {
        $0.exercise.id == ex.id && $0.exercise.metric == ex.metric
      }.flatMap(\.work)
      guard !entries.isEmpty else { continue }
      let former = ExerciseProgress(exercise: ex, history: past, measurements: measurements)
      guard let best = former.records.first?.values else { continue }
      let unit = block.loggedWeightUnit ?? session.loggedUnit ?? settings.weightUnit(for: ex)
      let perSide = entries.contains(where: \.countsPerSide)
      for key in former.measures {
        if key.dependsOnRepBasis && former.hasPerSideReps != perSide { continue }
        guard let previous = best[key], previous > 0 else { continue }
        let value = key.value(
          perSide && key.dependsOnRepBasis ? entries.filter(\.countsPerSide) : entries,
          resistance: ex.resistance, bodyweight: bodyweight(for: session))
        // Changes smaller than displayed precision are not visible improvements.
        guard
          (key.displayValue(value, unit: unit) * 100).rounded()
            > (key.displayValue(previous, unit: unit) * 100).rounded()
        else { continue }
        result.append(
          WorkoutRecord(
            exercise: ex, measure: key, prior: previous, current: value, unit: unit,
            repsPerSide: perSide && key == .reps))
      }
    }
    return result
  }

  func newRecord(in session: Session, versus before: Session, for id: String) -> WorkoutRecord? {
    guard session.id == before.id, session.completed > before.completed else { return nil }
    let current = achievements(in: session, for: id)
    guard !current.isEmpty else { return nil }
    let previous = achievements(in: before, for: id)
    return current.first { record in
      !previous.contains { $0.id == record.id && $0.current >= record.current }
    }
  }
}
