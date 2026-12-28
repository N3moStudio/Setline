extension Exercise {
  /// Stable across renames and changes to equipment or aliases. Custom exercises can opt in.
  var defaultsToPerSide: Bool { Self.perSideIDs.contains(id) }

  var usesPerSideReps: Bool {
    metric.repsRequired && (perSideOverride ?? defaultsToPerSide)
  }

  // Follow the bundled movement guide. A rep here is one side's action. Rotations
  // through both sides, simultaneous lifts and changes of stance alone don't qualify.
  private static let perSideIDs: Set<String> = [
    // One arm performs the rep
    "single-arm-bayesian-cable-curl",  // Behind the Back Curl (Cable)
    "seated-dumbbell-concentration-curl",
    "cross-body-dumbbell-hammer-curl",
    "bench-supported-single-arm-dumbbell-row",  // Dumbbell Row
    "single-arm-dumbbell-snatch",
    "local-e9ef7e5e-a4aa-5219-a6e1-2787c1301fae",  // Gorilla Row (Kettlebell)
    "single-arm-kettlebell-clean",  // Kettlebell Clean
    "standing-single-arm-kettlebell-press",  // Kettlebell Shoulder Press
    "single-arm-kettlebell-snatch",  // Kettlebell Snatch
    "kettlebell-turkish-get-up",
    "single-arm-landmine-meadows-row",
    "single-arm-push-up",  // One Arm Push Up
    "local-babface1-d0b1-5473-a5e6-6e7bd07ae490",  // Pinwheel Curl (Dumbbell)
    "alternating-dumbbell-renegade-row",
    "local-72889866-e6ed-53a1-9b0c-452121fdfeaa",  // Reverse Fly Single Arm (Cable)
    "local-b0e647af-3f39-5299-be43-04fdc7458d92",  // Reverse Grip Concentration Curl
    "local-3cc3f2bf-1dab-541f-9091-c9445c311178",  // Single Arm Cable Crossover
    "standing-single-arm-cable-row",
    "local-7f4f4499-ab22-5eb3-ba83-0b48dccf9dca",  // Single Arm Curl (Cable)
    "standing-single-arm-landmine-press",
    "local-7ad74b1f-c105-5c3b-9f26-6534b6a8aba6",  // Single Arm Lat Pulldown
    "single-arm-cable-lateral-raise",
    "single-arm-dumbbell-overhead-triceps-extension",
    "single-arm-cable-triceps-pushdown",
    "local-9b848ffd-2030-593f-a07f-53b282cfcde3",  // Triceps Extension (Cable)
    "single-arm-cable-triceps-kickback",
    "bent-over-dumbbell-triceps-kickback",

    // One leg leads or works independently
    "local-e7512ef2-4c95-5c59-ae03-f4bc2edc03bb",  // Assisted Pistol Squats
    "barbell-bulgarian-split-squat",
    "dumbbell-bulgarian-split-squat",
    "mini-band-clamshell",
    "local-58370ff8-08f4-53b9-966e-5f93812a4ee8",  // Curtsy Lunge (Dumbbell)
    "dumbbell-box-step-up",
    "quadruped-fire-hydrant",
    "machine-glute-kickback",
    "quadruped-donkey-kick",
    "local-60ee6aad-767e-52ec-9dc7-0f0eb8073e5f",  // High Knee Skips
    "standing-cable-hip-abduction",
    "standing-cable-hip-adduction",
    "alternating-jump-lunge",
    "lateral-mini-band-walk",
    "local-c1112eb2-679a-54ef-8324-77776bf74ff1",  // Lateral Leg Raises
    "bodyweight-lateral-lunge",
    "local-62d6dd2c-4a09-5c51-8f4c-95c3716eea99",  // Lateral Squat
    "alternating-bodyweight-forward-lunge",
    "local-418f6326-e931-51cf-83f6-4a6cb07f52a9",  // Lunge (Barbell)
    "dumbbell-forward-lunge",
    "local-58a4761e-7a00-5784-8d5d-ee376cf1ef62",  // Overhead Dumbbell Lunge
    "single-leg-pistol-squat",
    "local-e4380ee6-263f-5769-bd78-217432e21676",  // Rear Kick (Machine)
    "alternating-bodyweight-reverse-lunge",
    "barbell-reverse-lunge",
    "dumbbell-reverse-lunge",
    "single-leg-machine-leg-extension",
    "single-leg-floor-glute-bridge",
    "single-leg-bodyweight-hip-thrust",
    "local-25ea37dd-4163-577f-a8ed-4fc9e5611a1b",  // Single Leg Hip Thrust (Dumbbell)
    "single-leg-sled-leg-press",
    "single-leg-barbell-romanian-deadlift",
    "single-leg-dumbbell-romanian-deadlift",
    "single-leg-bodyweight-calf-raise",
    "local-d53f7bdd-5906-5c52-ac6d-6f01659e710b",  // Single Leg Standing Calf Raise (Barbell)
    "local-6d2742bc-262c-51d7-845f-173c3dcca969",  // Single Leg Standing Calf Raise (Dumbbell)
    "local-d9965ea3-aaef-5204-b789-cddebe55e288",  // Single Leg Standing Calf Raise (Machine)
    "stationary-dumbbell-split-squat",
    "standing-cable-glute-kickback",
    "standing-single-leg-machine-curl",  // Standing Leg Curls
    "bodyweight-box-step-up",
    "bodyweight-walking-lunge",
    "dumbbell-walking-lunge",
    "local-00da9ce1-941f-509a-85f1-5a54f4fe033e",  // Walking Lunge (Sandbag)

    // Alternating and side-specific trunk work
    "alternating-bicycle-crunch",
    "local-db55df64-3e45-569e-8043-47100ee24614",  // Bicycle Crunch Raised Legs
    "alternating-bird-dog",
    "standing-cable-pallof-press",
    "low-to-high-cable-wood-chop",
    "high-to-low-cable-wood-chop",
    "alternating-bodyweight-dead-bug",
    "local-cf3ba627-d084-56ab-b858-ba2f23223de4",  // Elbow to Knee
    "alternating-heel-tap",
    "alternating-mountain-climber",
    "local-02698a63-14ad-571e-a07e-70113136b90e",  // Oblique Crunch
    "high-plank-shoulder-tap",
    "local-435afb72-84d2-5251-bf6f-348e34633b3d",  // Side Bend
    "standing-dumbbell-side-bend",
    "local-817a2f65-cf91-5020-9764-3bd9bb976565",  // Spiderman
    "local-6d8f7290-0d6c-5c91-80c4-9801dd917fd8",  // Torso Rotation
  ]
}
