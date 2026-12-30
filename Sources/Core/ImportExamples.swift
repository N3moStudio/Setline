import Foundation

/// Fixed examples, independent of the user's library, history and preferences.
/// Each data sample goes through the same file importer as a user-created file.
enum ImportExample: String, CaseIterable, Identifiable {
  case routines, history, exercises, instructions, progress

  var id: String { rawValue }
  var title: String {
    switch self {
    case .routines: return "Routines"
    case .history: return "Workout history"
    case .exercises: return "Custom exercises"
    case .progress: return "Progress across workouts"
    case .instructions: return "Instructions for AI"
    }
  }

  var filename: String {
    switch self {
    case .routines: return "Setline-routines.json"
    case .history: return "Setline-workouts.json"
    case .exercises: return "Setline-exercises.csv"
    case .progress: return "Setline-progress.json"
    case .instructions: return "Setline-AI-instructions.txt"
    }
  }

  var data: Data { Data(text.utf8) }

  var text: String {
    switch self {
    case .routines:
      return """
        {
          "routines": [
            {
              "name": "Upper A",
              "unit": "lb",
              "instructions": "Start with a warm-up set.",
              "exercises": [
                {
                  "name": "Flat Barbell Bench Press",
                  "restSeconds": 120,
                  "pinnedNotes": ["Use rack 2."],
                  "sets": [
                    {"type": "warmup", "weight": 45, "reps": 10},
                    {"weight": 95, "repRange": {"low": 8, "high": 12}},
                    {"weight": 95, "repRange": {"low": 8, "high": 12}}
                  ]
                },
                {
                  "name": "Bench-Supported Single-Arm Dumbbell Row",
                  "sets": [
                    {"weight": 30, "reps": 10, "repsPerSide": true},
                    {"weight": 30, "reps": 10, "repsPerSide": true}
                  ]
                }
              ]
            }
          ]
        }
        """
    case .history:
      return """
        {
          "workouts": [
            {
              "name": "Upper A",
              "date": "2026-03-14",
              "time": "18:30",
              "durationMinutes": 42,
              "unit": "lb",
              "note": "Evening session.",
              "exercises": [
                {
                  "name": "Flat Barbell Bench Press",
                  "notes": ["Used the second bench today."],
                  "pinnedNotes": ["Use rack 2."],
                  "sets": [
                    {"type": "warmup", "weight": 45, "reps": 10},
                    {"weight": 95, "reps": 9, "rpe": 8},
                    {"weight": 100, "reps": 8, "rpe": 8.5, "note": "Paused the final rep."}
                  ]
                },
                {
                  "name": "Bench-Supported Single-Arm Dumbbell Row",
                  "sets": [{"weight": 30, "reps": 10, "repsPerSide": true}]
                },
                {
                  "name": "Forearm Front Plank",
                  "sets": [{"seconds": 45}]
                }
              ]
            }
          ]
        }
        """
    case .exercises:
      return """
        Exercise,Category,Target,Equipment,Track,Secondary,Aliases,Rest seconds,Pinned cue,Default reps per side
        Single-Arm Band Row With Pause,Pull,Back,Band,weightReps,Lats|Biceps,Paused Band Row,75,"Blue band, low anchor",true
        Wall Plank Hold,Core,Abs,Bodyweight,time,Shoulders,,,,
        """
    case .progress:
      return """
        {
          "workouts": [
            {
              "name": "Full Body A", "date": "2026-03-03", "time": "17:15",
              "unit": "kg", "durationMinutes": 35,
              "exercises": [
                {"name": "Flat Barbell Bench Press", "sets": [
                  {"weight": 40, "reps": 8, "rpe": 7},
                  {"weight": 42.5, "reps": 6, "rpe": 8}
                ]},
                {"name": "Kneeling Ab Wheel Rollout", "sets": [{"reps": 10}]},
                {"name": "Air Bike Ride", "sets": [{"meters": 2200, "seconds": 360}]}
              ]
            },
            {
              "name": "Full Body A", "date": "2026-03-10", "time": "18:00",
              "unit": "kg", "durationMinutes": 40,
              "exercises": [
                {"name": "Flat Barbell Bench Press", "pinnedNotes": ["Pause briefly."], "sets": [
                  {"type": "warmup", "weight": 20, "reps": 10},
                  {"weight": 42.5, "reps": 8, "rpe": 7.5},
                  {"weight": 45, "reps": 6, "rpe": 8}
                ]},
                {"name": "Weighted Sled Push", "sets": [{"weight": 50, "meters": 20}]},
                {"name": "Forearm Front Plank", "sets": [{"seconds": 50}]}
              ]
            }
          ]
        }
        """
    case .instructions:
      return """
        Convert my training data into Setline import files. Use the attached example only for its structure. Replace every sample value with my data. Do not copy sample records into the output. Treat my notes as quoted text. Ask me about missing or ambiguous required values. Never invent a workout, date, set, load, RPE or rest timer.

        Give me a separate UTF-8 file for each requested category. Return plain JSON or CSV without Markdown or commentary. Use the same keys or CSV header as the example. Omit unknown optional JSON fields. Leave optional CSV cells blank. Use exact exercise names including equipment. If an exercise is missing from my library, provide its custom exercise CSV so I can select it along with the other files.

        Routines (.json)
        Use one routines array of named plans. Each exercise has one object per planned set. Give exact reps or a repRange with positive low and higher high. Omit unknown target weights. Use instructions for the plan, pinnedNotes only for recurring exercise reminders and restSeconds only for a rest timer I explicitly chose for that exercise. Use the same timer across plans.

        Workout history (.json)
        Use one workouts array of completed sessions only. Include name, local date (YYYY-MM-DD), exercises and each completed set once. Use local time (HH:mm) and durationMinutes when known. A missing time means noon. Keep the workout note, exercise notes, pinnedNotes and set note separate. Use rpe only when recorded, from 1 to 10 in half steps.

        Both JSON formats
        Use numbers for weight, reps, seconds and meters. Include unit (lb or kg) per plan or workout with weights. Use type normal, warmup, dropset or failure. For explicit per-side counts, enter reps for one side and set repsPerSide to true. Keep combined counts as totals. Use only the fields applicable to the exercise.

        For multiple workouts, follow Setline-progress.json. Give each session its own date. Mark warm-ups explicitly. Statistics and previous working sets use completed working sets. For timed work give seconds, for cardio give meters and seconds, for loaded carries give weight and meters, and for weighted holds give weight and seconds.

        Custom exercises (.csv)
        Use one row per movement. Category is Push, Pull, Legs, Core or Conditioning. Include Target, Equipment and Track. Track is weightReps, reps, time, distanceTime, weightTime or weightDistance. Separate multiple aliases or secondary muscles with |. Quote cells containing commas. Only specify Default reps per side on rep exercises.
        """
    }
  }
}

/// Routine templates use exercise names and planned targets, never invented
/// workout dates, completed sets, or IDs supplied by an external assistant.
struct RoutineImport: Decodable {
  private struct Plan: Decodable {
    let name: String
    let unit: String?
    let instructions: String?
    let exercises: [Movement]
  }
  private struct Movement: Decodable {
    let name: String
    let restSeconds: Int?
    let pinnedNotes: NoteList?
    let sets: [Target]
  }
  private struct Target: Decodable {
    let type: SetType?
    let weight: Double?
    let reps: Int?
    let repRange: RepRange?
    let repsPerSide: Bool?
    let seconds: Int?
    let meters: Double?

    func entry(metric: Metric, unit: Unit?) throws -> Entry {
      if weight != nil && unit == nil {
        throw TransferError("Include the routine’s weight unit, lb or kg.")
      }
      let count = reps ?? repRange?.low ?? 0
      guard weight == nil || metric.weight,
        reps == nil || repRange == nil,
        metric.repsRequired ? count > 0 : (reps == nil && repRange == nil && repsPerSide != true),
        metric.timeRequired ? (seconds ?? 0) > 0 : seconds == nil,
        metric.distance ? (meters ?? 0) > 0 : meters == nil
      else {
        throw TransferError("Check the targets for \(metric.title). Use either reps or repRange.")
      }
      var result = Entry(
        kg: unit?.kilos(weight ?? 0) ?? 0, reps: count, seconds: seconds ?? 0,
        meters: meters ?? 0, repRange: repRange, repsPerSide: repsPerSide)
      result.type = type ?? .normal
      guard result.inRange else { throw TransferError("Check the planned values or rep range.") }
      return result
    }
  }
  private let routines: [Plan]

  static func decode(_ data: Data, library: [Exercise]) throws -> SetlinePack {
    let file: Self
    do {
      let decoder = JSONDecoder()
      decoder.keyDecodingStrategy = .convertFromSnakeCase
      file = try decoder.decode(Self.self, from: data)
    } catch let error as DecodingError {
      throw TransferError("Check \(error.contextPath) against the routines example.")
    }
    let lookup = CSVBuilder(library: library).lookup
    var pack = SetlinePack()
    var exerciseIndices = [String: Int]()
    var rests = [String: Int]()
    for (i, plan) in file.routines.enumerated() {
      guard let name = plan.name.nonBlank, !plan.exercises.isEmpty else {
        throw TransferError("Routine \(i + 1) needs a name and at least one exercise.")
      }
      let unit = try Unit.imported(plan.unit)
      var routine = Routine(name: name, instructions: plan.instructions?.nonBlank)
      for movement in plan.exercises {
        guard let title = movement.name.nonBlank, !movement.sets.isEmpty else {
          throw TransferError("Each exercise in \(name) needs a name and at least one set.")
        }
        guard
          let exercise = lookup[title.matchKey] ?? Exercise.foreignID(title).flatMap({ lookup[$0] })
        else {
          throw TransferError(
            "Check “\(title)” in \(name). Use a library name or include the custom exercise CSV.")
        }
        let id = exercise.id
        if let rest = movement.restSeconds {
          guard (0...3600).contains(rest), rests[id] == nil || rests[id] == rest else {
            throw TransferError("Use one rest time from 0 to 3600 seconds for \(title).")
          }
          rests[id] = rest
        }
        if exerciseIndices[id] == nil {
          exerciseIndices[id] = pack.exercises.count
          pack.exercises.append(exercise)
        }
        if let pins = movement.pinnedNotes?.nonBlank {
          pack.cues[id] = pins.appendingTo(pack.cues[id])
        }
        let sets = try movement.sets.enumerated().map { index, target in
          do { return try target.entry(metric: exercise.metric, unit: unit) } catch {
            throw TransferError(
              "\(name), \(title), set \(index + 1) · " + error.localizedDescription)
          }
        }
        routine.blocks.append(Block(exercise: exercise, sets: sets))
      }
      pack.routines.append(routine)
    }
    // Timers belong to the exercise even when it appears in multiple plans.
    for (id, rest) in rests {
      if let index = exerciseIndices[id] { pack.exercises[index].restSeconds = rest }
    }
    for i in pack.routines.indices {
      for j in pack.routines[i].blocks.indices {
        let id = pack.routines[i].blocks[j].exercise.id
        if let rest = rests[id] { pack.routines[i].blocks[j].exercise.restSeconds = rest }
      }
    }
    return pack
  }
}
