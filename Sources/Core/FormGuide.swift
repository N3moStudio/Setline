/// Original movement cues for the built-in catalog. Pair guides by the stable ID,
/// never by a search term, shared illustration, or the order of the catalog.
/// Verify the exercise still matches its original definition before presenting.
///
/// Technique references include the following collections and examples.
/// https://www.mayoclinic.org/healthy-lifestyle/fitness/in-depth/strength-training/art-20046031
/// https://www.acefitness.org/resources/everyone/exercise-library/
/// https://www.acefitness.org/resources/everyone/blog/3714/beginner-strength-training-workout/
/// https://www.acefitness.org/certifiednewsarticle/2884/ace-sponsored-research-top-3-most-effective-chest-exercises/
/// https://www.nsca.com/contentassets/116c55d64e1343d2b264e05aaf158a91/basics_of_strength_and_conditioning_manual.pdf
/// https://www.crossfit.com/essentials/the-clean-and-jerk
/// https://www.crossfit.com/essentials/the-power-snatch
/// https://www.concept2.com/training/rowing-technique
/// https://www.redcross.org/get-help/how-to-prepare-for-emergencies/types-of-emergencies/water-safety/swim-safety.html
enum FormGuide {
  static func steps(for exercise: Exercise) -> [String] {
    switch exercise.id {
    case "flat-barbell-bench-press":
      return [
        "Set the bench flat. Arrange a spotter and set the rack safeties before loading the bar.",
        "Lie with your eyes beneath the bar, feet planted and shoulder blades settled against the pad.",
        "Wrap your thumbs around the bar just outside shoulder width. Lift it clear and steady it above your shoulders.",
        "Lower toward the middle of your chest with your wrists over your elbows. Keep your hips on the pad.",
        "Press up and slightly back over your shoulders without bouncing the bar.",
        "After the last rep, guide the bar into both hooks before letting go.",
      ]
    case "close-grip-barbell-bench-press", "wide-grip-barbell-bench-press",
      "reverse-grip-barbell-bench-press":
      return [
        "Set the rack safeties and ask a trained spotter to help with lift-off and re-racking.",
        "Lie flat with your feet planted. Use the specified grip only if you can wrap your thumbs and keep your wrists steady.",
        "Guide the bar toward your chest with both arms moving together.",
        "Press to a stable position over your shoulders. Return the bar to both hooks.",
      ]
    case "paused-flat-barbell-bench-press":
      return [
        "Use a spotter and rack safeties. Plant your feet and settle your shoulders into the bench.",
        "Take a closed grip and lift the bar out above your shoulders.",
        "Lower to your chest and hold it still briefly, maintaining tension.",
        "Press the bar back up without bouncing. Check both hooks when you re-rack.",
      ]
    case "incline-barbell-bench-press-30", "low-incline-barbell-bench-press-15",
      "high-incline-barbell-bench-press-45":
      return [
        "Lock the bench at the stated incline, set the safeties and arrange a spotter.",
        "Keep your feet planted and your back against the pad. Take a closed grip and lift the bar clear.",
        "Bring the bar toward your upper chest with wrists stacked over elbows.",
        "Press over your shoulders. Guide the bar back into both hooks after the set.",
      ]
    case "decline-barbell-bench-press":
      return [
        "Lock the decline bench, secure your legs and arrange a spotter and safeties.",
        "Settle your shoulders into the pad and take a closed grip. Have the spotter assist your lift-off.",
        "Lower the bar toward the lower chest with your forearms upright.",
        "Press up over your shoulders and re-rack with help.",
      ]
    case "flat-barbell-floor-press":
      return [
        "Set the rack for a floor press with safeties and a spotter. Lie with your knees bent.",
        "Take a closed grip and lift the bar above your shoulders.",
        "Bend your elbows until your upper arms rest lightly on the floor.",
        "Press the bar up from a brief pause, then re-rack after your last rep.",
      ]
    case "flat-dumbbell-bench-press", "incline-dumbbell-bench-press",
      "decline-dumbbell-bench-press", "neutral-grip-dumbbell-bench-press",
      "single-arm-dumbbell-bench-press", "alternating-dumbbell-bench-press",
      "double-kettlebell-bench-press":
      return [
        "Lock the bench in position and secure your feet or legs. Get help bringing the weights into position if needed.",
        "Start with the load above your shoulders, wrists straight and upper back on the pad.",
        "Lower the working arm or arms beside your chest. Keep both shoulders against the bench.",
        "Press back up smoothly, keeping the weight balanced over each elbow.",
      ]
    case "flat-dumbbell-floor-press", "single-arm-kettlebell-floor-press":
      return [
        "Lie on your back with knees bent and feet flat. Position the weight over your shoulder.",
        "Bend the working elbow or elbows until your upper arms gently meet the floor.",
        "Pause without relaxing your grip. Press straight up and keep your torso still.",
      ]
    case "dumbbell-squeeze-press":
      return [
        "Lie back on a stable bench holding two flat-sided dumbbells together above your chest.",
        "Press the weights into each other as you bend both elbows toward your sides.",
        "Keep that inward pressure while pressing up over your chest.",
      ]
    case "flat-smith-machine-bench-press", "incline-smith-machine-bench-press",
      "decline-smith-machine-bench-press", "close-grip-smith-machine-bench-press":
      return [
        "Lock the bench in place. Set the machine stops and test the bar path with a light load.",
        "Position yourself so your forearms are upright near the bottom. Secure your feet or legs.",
        "Release the hooks and lower the bar toward your chest under control.",
        "Press along the rails. Check both hooks are engaged before releasing your grip.",
      ]
    case "flat-cable-bench-press", "incline-cable-bench-press":
      return [
        "Center a locked bench between low pulleys. Position a handle beside each shoulder.",
        "Brace your feet and keep your shoulder blades on the bench.",
        "Press the handles up over your chest, then return until your forearms are upright.",
      ]
    case "standing-cable-chest-press", "split-stance-single-arm-cable-chest-press",
      "standing-resistance-band-chest-press":
      return [
        "Use a secure anchor behind you at chest height. Take a staggered stance.",
        "Start with the working hand or hands beside your chest and wrists straight.",
        "Press forward without turning your torso, then ease back against the tension.",
      ]
    case "seated-machine-chest-press", "incline-machine-chest-press", "decline-machine-chest-press",
      "single-arm-machine-chest-press":
      return [
        "Adjust the seat so the handles line up with your chest. Keep your back against the pad.",
        "Press the handles away, letting the machine guide the path.",
        "Bend your elbows slowly until you reach a comfortable stretch. Keep the stack from dropping.",
      ]
    case "standing-mid-cable-chest-fly", "high-to-low-cable-chest-fly",
      "low-to-high-cable-chest-fly", "standing-resistance-band-fly":
      return [
        "Stand between the pulleys or in front of a secure band anchor. Step forward into a balanced stance.",
        "With a soft bend in your elbows, sweep your hands together in front of your chest along the line of resistance.",
        "Open your arms slowly, stopping before your shoulders roll forward.",
      ]
    case "suspension-ring-chest-fly":
      return [
        "Secure the rings at equal height. Begin nearly upright with your hands together and arms in front.",
        "Keep elbows softly bent as you let your hands spread and your chest move forward a short distance.",
        "Bring the rings together to return, keeping your body straight.",
      ]
    case "flat-dumbbell-chest-fly", "incline-dumbbell-chest-fly", "decline-dumbbell-chest-fly",
      "flat-bench-cable-fly", "incline-bench-cable-fly":
      return [
        "Lie on a locked bench with your hands above your chest, palms facing each other.",
        "Hold a slight bend in your elbows as your arms open in a wide arc. Stop at a comfortable stretch.",
        "Trace the same arc back over your chest without changing the elbow angle.",
      ]
    case "seated-pec-deck-chest-fly":
      return [
        "Adjust the seat to place the handles or pads near chest height.",
        "Keep your back supported and bring both arms together in front of you.",
        "Ease the arms open until you feel a mild stretch, keeping your shoulders down.",
      ]
    case "seated-dumbbell-arnold-press", "standing-dumbbell-arnold-press":
      return [
        "Hold the dumbbells in front of your shoulders, palms facing you.",
        "Open your elbows and turn your palms forward as you press overhead.",
        "Reverse the turn as you lower, keeping your rib cage steady.",
      ]
    case "seated-machine-shoulder-press", "seated-smith-machine-shoulder-press":
      return [
        "Adjust the seat and the machine stops for a comfortable starting height.",
        "Support your back against the pad. Press up with your wrists above your elbows.",
        "Lower slowly toward shoulder level. Secure the machine before standing.",
      ]
    case "standing-barbell-overhead-press", "seated-barbell-shoulder-press",
      "seated-barbell-z-press":
      return [
        "Set the bar at shoulder level in a rack. Take a closed grip just outside your shoulders.",
        "Brace your trunk and move your chin just enough to let the bar pass.",
        "Press the bar overhead without leaning back. Let your head return between your arms.",
        "Lower the bar in front of your face to your shoulders.",
      ]
    case "seated-dumbbell-overhead-shoulder-press", "standing-dumbbell-shoulder-press",
      "standing-single-arm-dumbbell-press", "half-kneeling-dumbbell-shoulder-press",
      "standing-single-arm-kettlebell-press", "double-kettlebell-strict-press",
      "standing-resistance-band-shoulder-press", "single-arm-cable-shoulder-press":
      return [
        "Establish a steady base with the weight or handle at shoulder height. Secure any band or cable first.",
        "Keep the working forearm upright and press overhead without tipping to one side.",
        "Lower slowly to the shoulder while keeping your ribs steady.",
      ]
    case "half-kneeling-bottoms-up-kettlebell-press":
      return [
        "Learn this balance drill with a coach and a very light bell. Clear space around you.",
        "From a stable half-kneeling position, balance the bell base up with the handle over your elbow.",
        "Press only as far as you can keep the bell upright. Lower under control and reset.",
      ]
    case "barbell-push-press", "standing-dumbbell-push-press", "single-arm-kettlebell-push-press":
      return [
        "Start standing with the load supported at shoulder height.",
        "Bend your knees slightly, keeping your torso upright and heels down.",
        "Drive through your legs, then press the load overhead as you stand tall.",
        "Bring the weight back to your shoulders and reset before the next dip.",
      ]
    case "standing-single-arm-landmine-press", "half-kneeling-single-arm-landmine-press",
      "standing-two-hand-landmine-press":
      return [
        "Secure the landmine pivot. Hold the free end close to your shoulder or upper chest.",
        "Brace your trunk and press forward and upward along the bar’s arc.",
        "Let the bar return slowly without rotating or arching your back.",
      ]
    case "standing-dumbbell-lateral-raise", "seated-dumbbell-lateral-raise",
      "single-arm-cable-lateral-raise", "behind-the-back-cable-lateral-raise",
      "seated-machine-lateral-raise", "resistance-band-lateral-raise":
      return [
        "Start with your shoulders relaxed and a slight bend in your elbows.",
        "Lift your upper arms out to the sides and slightly forward, stopping at or below shoulder height.",
        "Ease your arms down without shrugging or swinging your torso.",
      ]
    case "alternating-dumbbell-front-raise", "two-hand-plate-front-raise", "barbell-front-raise",
      "single-arm-cable-front-raise":
      return [
        "Stand tall with the load in front of your thighs and elbows softly bent.",
        "Raise the weight in front of you to a comfortable height, no higher than your shoulders.",
        "Lower along the same path while keeping your trunk still.",
      ]
    case "bent-over-dumbbell-rear-delt-fly", "chest-supported-dumbbell-reverse-fly":
      return [
        "Position your torso at a forward angle with the dumbbells hanging below your shoulders.",
        "Maintain a small bend in your elbows and open your arms out to the sides.",
        "Pause with your shoulders down, then return slowly.",
      ]
    case "reverse-pec-deck-fly", "standing-cable-reverse-fly", "resistance-band-pull-apart":
      return [
        "Start with arms reaching forward near shoulder level. Keep your ribs steady.",
        "Spread the arms apart in a wide arc, drawing your shoulder blades together.",
        "Return slowly until your hands are in front of you again.",
      ]
    case "single-arm-cable-external-rotation", "resistance-band-external-rotation":
      return [
        "Set the resistance at elbow height. Stand with your working side away from the anchor.",
        "Bend your elbow to a right angle and keep it beside your ribs.",
        "Turn your forearm outward through a comfortable arc. Ease it back without twisting your trunk.",
      ]
    case "resistance-band-internal-rotation":
      return [
        "Secure the band at elbow height and stand with the working side nearest the anchor.",
        "Keep your bent elbow against your side and rotate your forearm toward your abdomen.",
        "Resist the pull of the band as you return slowly.",
      ]
    case "close-grip-barbell-upright-row", "wide-grip-cable-upright-row", "dumbbell-upright-row":
      return [
        "Stand with a light load in front of your thighs and wrists relaxed.",
        "Lift your elbows out to the sides, guiding the weight close to your torso.",
        "Stop before your elbows reach shoulder level or sooner if uncomfortable. Slowly lower the weight.",
      ]
    case "standing-dumbbell-shrug", "standing-barbell-shrug", "trap-bar-shrug", "low-cable-shrug":
      return [
        "Stand upright with the weight hanging at arm’s length.",
        "Lift your shoulders straight toward your ears without rolling them.",
        "Pause, then let your shoulders settle slowly back down.",
      ]
    case "rope-cable-face-pull", "resistance-band-face-pull":
      return [
        "Secure the rope or band around face height. Step back until you feel light tension.",
        "Draw your hands toward the sides of your face, letting your elbows spread.",
        "Keep your neck relaxed as you slowly extend your arms again.",
      ]
    case "wide-grip-cable-lat-pulldown":
      return [
        "Fit the long bar to the overhead cable. Adjust the pad so your thighs stay in place with both feet flat.",
        "Take an overhand grip a little wider than your shoulders, thumbs wrapped around the bar.",
        "Sit tall with a slight backward lean. Let your arms reach overhead while keeping tension on the cable.",
        "Drive your elbows down toward your sides, bringing the bar in front of your face toward your upper chest.",
        "Pause without rocking back. Let your arms lengthen slowly until you reach the starting position.",
      ]
    case "close-grip-cable-lat-pulldown", "neutral-grip-cable-lat-pulldown",
      "underhand-cable-lat-pulldown":
      return [
        "Fit the attachment for your chosen grip and adjust the thigh pad. Sit with both feet planted.",
        "Start with arms reaching overhead and your chest lifted.",
        "Draw your elbows down beside your ribs until the attachment nears your upper chest.",
        "Keep your trunk steady as the cable draws your arms back up.",
      ]
    case "kneeling-single-arm-cable-pulldown", "kneeling-resistance-band-lat-pulldown":
      return [
        "Use a secure high anchor. Kneel far enough back to reach up with light tension.",
        "Keep your ribs over your hips. Pull the working elbow or elbows down toward your sides.",
        "Allow a controlled reach back up without losing your balance.",
      ]
    case "plate-loaded-machine-lat-pulldown":
      return [
        "Adjust the seat and thigh pad so you can reach the handles while securely supported.",
        "Draw your elbows down toward your ribs without swinging backward.",
        "Let the handles rise slowly to a comfortable overhead reach.",
      ]
    case "straight-arm-cable-pulldown", "straight-arm-resistance-band-pulldown":
      return [
        "Stand facing a secure high anchor. Reach forward and up, then hinge slightly at your hips.",
        "Keep the same small bend in your elbows as you sweep your hands toward your thighs.",
        "Let the resistance draw your arms back up slowly, keeping your torso still.",
      ]
    case "flat-bench-dumbbell-pullover", "flat-bench-cable-pullover", "flat-bench-barbell-pullover":
      return [
        "Support your head and back on a bench. Begin with a light load over your chest.",
        "Keep your elbows softly bent as you move your arms back toward your ears. Stop before your back arches.",
        "Sweep your arms back above your chest in the same arc.",
      ]
    case "seated-machine-pullover":
      return [
        "Adjust the seat to align your shoulders with the pivot. Rest your arms on the pads.",
        "Keep your back against the seat as you sweep your elbows down in front of you.",
        "Ease back to a comfortable overhead position.",
      ]
    case "overhand-bent-over-barbell-row", "close-grip-landmine-t-bar-row",
      "underhand-bent-over-barbell-row", "two-dumbbell-bent-over-row", "single-arm-kettlebell-row",
      "double-kettlebell-bent-over-row", "single-arm-landmine-meadows-row",
      "bent-over-resistance-band-row", "bent-over-smith-machine-row", "bent-over-backpack-row":
      return [
        "Stand securely and hinge at the hips with knees slightly bent. Let the load hang below your shoulders.",
        "Keep your back steady and pull the working elbow or elbows toward your ribs.",
        "Lower the weight until your arms lengthen without rounding your back.",
      ]
    case "bench-supported-single-arm-dumbbell-row":
      return [
        "Brace one hand on a sturdy bench. Set your feet for balance and hinge until your back is nearly level.",
        "Let the dumbbell hang under your free shoulder. Draw your elbow back toward your hip.",
        "Lower until your arm is long again without rolling your torso. Switch sides.",
      ]
    case "barbell-pendlay-row":
      return [
        "Start each rep with the bar resting on the floor. Hinge until your torso is nearly parallel to the ground.",
        "Brace your trunk, pull the bar toward your lower chest and keep your torso angle steady.",
        "Return the bar to the floor and reset your position between reps.",
      ]
    case "standing-single-arm-cable-row":
      return [
        "Face a cable set around waist height and take a staggered stance.",
        "Reach forward with one hand, then draw your elbow back beside your ribs.",
        "Resist rotation as you let the handle travel forward. Switch sides.",
      ]
    case "chest-supported-dumbbell-row", "flat-bench-barbell-seal-row",
      "chest-supported-t-bar-machine-row":
      return [
        "Position your chest against the support with your feet braced and arms hanging freely.",
        "Draw your elbows back toward your sides, keeping your chest on the pad.",
        "Pause, then lower until your arms are long without shrugging.",
      ]
    case "seated-machine-row", "single-arm-machine-high-row", "plate-loaded-machine-low-row":
      return [
        "Adjust the seat so you can reach the handles without rounding your back.",
        "Keep your chest steady. Draw the working elbow or elbows back along the machine’s path.",
        "Ease the handles forward until your arms lengthen.",
      ]
    case "close-grip-seated-cable-row", "seated-single-arm-cable-row", "wide-grip-seated-cable-row",
      "underhand-seated-cable-row", "seated-resistance-band-row":
      return [
        "Sit facing the anchored resistance with your feet braced and knees slightly bent.",
        "Start with long arms and a tall torso. Lead with your elbows to bring the handle toward your ribs.",
        "Reach forward again slowly without rocking your trunk.",
      ]
    case "bodyweight-inverted-bar-row", "suspension-ring-row", "feet-elevated-inverted-row":
      return [
        "Secure the bar or rings and choose an angle that lets you keep a straight body line.",
        "Start with arms long. Pull your chest toward the grips by driving your elbows back.",
        "Lower your body as a unit until your arms straighten.",
      ]
    case "alternating-dumbbell-renegade-row", "kettlebell-renegade-row":
      return [
        "Use stable, non-rolling weights on a firm floor. Start in a high plank with your feet spread for balance.",
        "Brace through one hand and draw the other weight toward your ribs, keeping your hips level.",
        "Set it down gently before changing sides.",
      ]
    case "underhand-bodyweight-chin-up", "overhand-bodyweight-pull-up",
      "wide-grip-bodyweight-pull-up", "neutral-grip-bodyweight-pull-up",
      "close-grip-bodyweight-pull-up", "chest-to-bar-pull-up", "weighted-overhand-pull-up",
      "weighted-underhand-chin-up", "band-assisted-pull-up", "band-assisted-chin-up",
      "machine-assisted-pull-up", "machine-assisted-chin-up", "gymnastic-ring-pull-up":
      return [
        "Secure any added weight or assistance and use a stable step to reach the grips.",
        "Start with long arms and active shoulders. Draw your elbows down to lift your chest toward the grips.",
        "Rise as far as you can without kicking or craning your neck.",
        "Lower smoothly to the starting position and use the step to dismount.",
      ]
    case "scapular-pull-up":
      return [
        "Hang from a secure bar with straight arms. Use a step for support if needed.",
        "Keeping your elbows straight, draw your shoulders away from your ears to lift your body slightly.",
        "Ease back into the starting hang without swinging.",
      ]
    case "eccentric-pull-up":
      return [
        "Place a stable step below the bar. Use it to start with your chin above the bar.",
        "Take your weight through your arms and lower as slowly as you can control.",
        "Use the step to regain the top position for the next rep.",
      ]
    case "feet-elevated-rack-chin-up":
      return [
        "Set a secure low bar and support your heels on a stable raised surface.",
        "Take an underhand grip, straighten your body and pull your upper chest toward the bar.",
        "Lower slowly while keeping your hips in line with your torso.",
      ]
    case "straight-arm-dead-hang", "single-arm-dead-hang":
      return [
        "Use a step to reach a secure bar. Wrap your thumb around it for a full grip.",
        "Gradually transfer your weight to your grip, keeping your arms long and body quiet.",
        "Step back onto the support before your grip tires.",
      ]
    case "straight-bar-muscle-up", "gymnastic-ring-muscle-up":
      return [
        "Learn this transition with a coach, starting low with foot support.",
        "Pull your chest high and close to the bar or rings.",
        "Shift your shoulders forward over your hands and press into a supported position above the grips.",
        "Lower under control using the assisted progression you practiced.",
      ]
    case "standing-barbell-biceps-curl", "standing-dumbbell-biceps-curl",
      "standing-cable-biceps-curl", "standing-ez-bar-biceps-curl",
      "alternating-dumbbell-hammer-curl", "overhand-barbell-reverse-curl", "wide-grip-barbell-curl",
      "close-grip-ez-bar-curl", "reverse-grip-ez-bar-curl", "seated-alternating-dumbbell-curl",
      "cross-body-dumbbell-hammer-curl", "rope-cable-hammer-curl", "standing-resistance-band-curl",
      "two-hand-kettlebell-horn-curl":
      return [
        "Start with the weight low, your chosen grip secure and upper arms near your ribs.",
        "Bend your elbows to bring the load toward your shoulders, keeping your torso still.",
        "Lower smoothly until the elbows straighten comfortably.",
      ]
    case "barbell-drag-curl":
      return [
        "Take an underhand grip and hold the bar close to your thighs.",
        "Move your elbows slightly back as you curl, drawing the bar up close to your torso.",
        "Reverse that path slowly until your elbows straighten.",
      ]
    case "standing-dumbbell-zottman-curl":
      return [
        "Start with a dumbbell in each hand and palms facing forward.",
        "Curl both weights up. At the top, rotate your palms to face down.",
        "Lower slowly with the overhand grip, then turn your palms forward to reset.",
      ]
    case "single-arm-bayesian-cable-curl":
      return [
        "Stand facing away from a low cable with the handle just behind your side.",
        "Keep your upper arm still as you curl the handle toward your shoulder.",
        "Let your elbow straighten gradually and repeat on the other side.",
      ]
    case "double-high-cable-curl":
      return [
        "Stand between two high cables with your arms out at shoulder level.",
        "Keep your upper arms steady as you bend both elbows and draw the handles toward your head.",
        "Ease your hands outward to reset without dropping the weights.",
      ]
    case "seated-dumbbell-concentration-curl":
      return [
        "Sit with your feet apart. Brace your working upper arm against your inner thigh.",
        "Curl the dumbbell toward your shoulder without shifting your upper arm.",
        "Lower under control and repeat on the other side.",
      ]
    case "ez-bar-preacher-curl", "single-arm-dumbbell-preacher-curl", "machine-preacher-curl":
      return [
        "Set your upper arms on the sloped pad with your elbows supported.",
        "Curl the load toward your shoulders while keeping the upper arms against the pad.",
        "Extend your elbows slowly, stopping short of forcing them straight.",
      ]
    case "incline-bench-dumbbell-biceps-curl", "incline-dumbbell-hammer-curl":
      return [
        "Lean back against an incline bench with the weights hanging below your shoulders.",
        "Keep your upper arms still and bend your elbows to curl the dumbbells.",
        "Lower slowly without letting your shoulders roll forward.",
      ]
    case "chest-supported-dumbbell-spider-curl":
      return [
        "Lie facing the incline bench with your chest supported and arms hanging toward the floor.",
        "Hold the upper arms still and curl the dumbbells toward your shoulders.",
        "Lower them slowly, keeping your chest against the bench.",
      ]
    case "suspension-ring-biceps-curl":
      return [
        "Secure the rings and lean back slightly with arms extended at shoulder height, palms facing up.",
        "Hold your elbows high as you bend them, bringing your hands toward your temples.",
        "Straighten your arms slowly while keeping your body aligned.",
      ]
    case "seated-barbell-wrist-curl", "seated-dumbbell-wrist-curl", "reverse-dumbbell-wrist-curl":
      return [
        "Rest your forearms on your thighs with your wrists just beyond your knees.",
        "Move only at your wrists to curl the light weight upward through a small arc.",
        "Lower to a comfortable stretch while keeping your forearms supported.",
      ]
    case "single-arm-cable-triceps-kickback", "bent-over-dumbbell-triceps-kickback":
      return [
        "Hinge forward and hold your upper arm close to your torso with the elbow bent.",
        "Extend your elbow to move the weight behind you without swinging your shoulder.",
        "Bend the elbow slowly to return. Work both arms.",
      ]
    case "two-hand-dumbbell-overhead-triceps-extension", "overhead-rope-cable-triceps-extension",
      "overhead-band-triceps-extension", "single-arm-dumbbell-overhead-triceps-extension",
      "seated-ez-bar-overhead-triceps-extension":
      return [
        "Use a manageable load. Raise your working arm or arms overhead with the elbows bent.",
        "Brace your torso, hold the upper arms steady and extend the elbows.",
        "Guide the load behind your head again through a comfortable range.",
      ]
    case "lying-ez-bar-skull-crusher", "lying-dumbbell-triceps-extension",
      "lying-barbell-triceps-extension":
      return [
        "Lie on a stable bench with a light load held over your shoulders. Arrange spotting assistance.",
        "Keep the upper arms steady and bend your elbows, guiding the weight just beyond the crown of your head.",
        "Extend your elbows to bring the weight back above your shoulders.",
      ]
    case "rope-cable-triceps-pushdown", "straight-bar-cable-triceps-pushdown",
      "reverse-grip-cable-triceps-pushdown", "single-arm-cable-triceps-pushdown",
      "resistance-band-triceps-pushdown":
      return [
        "Face a secure high anchor with your upper arms close to your sides.",
        "Extend the working elbow or elbows until your hands reach your thighs.",
        "Ease back up, keeping your upper arms still.",
      ]
    case "floor-bodyweight-triceps-extension":
      return [
        "Start in a high plank with hands slightly ahead of your shoulders. Use your knees for support if needed.",
        "Keep your trunk straight and bend your elbows to lower your forearms toward the floor.",
        "Press through your palms to straighten your arms.",
      ]
    case "bodyweight-parallel-bar-dip", "weighted-chest-dip", "machine-assisted-chest-dip",
      "forward-leaning-chest-dip", "gymnastic-ring-dip":
      return [
        "Secure any assistance or added weight. Start supported above the grips with shoulders down.",
        "Bend your elbows and lower only as far as your shoulders remain comfortable and stable.",
        "Press down into the grips to raise yourself, then dismount with support.",
      ]
    case "seated-machine-triceps-dip":
      return [
        "Set the seat and restraint so the handles are beside your torso and feet planted.",
        "Press the handles down, keeping your elbows close to your ribs.",
        "Slowly let the handles rise without lifting your shoulders.",
      ]
    case "bodyweight-bench-dip":
      return [
        "Sit at the edge of a sturdy bench, hands beside your hips and feet close to you.",
        "Slide just clear of the bench. Bend your elbows slightly, keeping your back near the edge.",
        "Press through your hands to rise. Use a shallow range that feels comfortable at your shoulders.",
      ]
    case "standard-floor-push-up", "wide-grip-push-up", "kneeling-floor-push-up",
      "feet-elevated-decline-push-up", "hands-elevated-incline-push-up", "standing-wall-push-up",
      "single-arm-push-up", "gymnastic-ring-push-up", "band-resisted-push-up",
      "weighted-backpack-push-up", "diamond-push-up", "close-grip-push-up":
      return [
        "Choose a stable support for your hands and feet or knees. Brace your trunk into a straight line.",
        "Bend your elbows back at a comfortable angle, lowering your chest and hips together.",
        "Push the support away to straighten your arms without letting your hips sag.",
      ]
    case "archer-push-up":
      return [
        "Start in a wide high plank with your hands farther apart than your shoulders.",
        "Shift your chest toward one hand as that elbow bends and the opposite arm lengthens.",
        "Press back to center and repeat on the other side.",
      ]
    case "clapping-push-up":
      return [
        "Practice only after mastering explosive push-ups. Use a clear, non-slip surface.",
        "Lower your chest, then push hard enough for both hands to leave the floor.",
        "Clap only if you can return both hands in time to absorb the landing with bent elbows.",
      ]
    case "hand-release-push-up":
      return [
        "Start in a high plank with your hands just outside shoulder width.",
        "Lower your torso to the floor and lift both hands briefly.",
        "Replace your palms and press back up, lifting your shoulders and hips together.",
      ]
    case "floor-pike-push-up", "feet-elevated-pike-push-up":
      return [
        "Place your hands on the floor and lift your hips into an inverted V. Secure any foot support.",
        "Bend your elbows to bring your head toward a point just in front of your hands.",
        "Press through your palms before your head touches down, keeping your hips high.",
      ]
    case "wall-supported-handstand-push-up", "wall-supported-handstand-hold":
      return [
        "Practice with a qualified spotter and a clear exit path. Learn the dismount first.",
        "Enter a wall-supported handstand with your coach. Press the floor away and keep your ribs tucked.",
        "For a hold, maintain that line. For a push-up, bend your elbows a little and press up without putting weight on your head.",
        "Dismount with help before your arms tire.",
      ]
    case "45-bench-back-extension", "weighted-bench-back-extension":
      return [
        "Set the upper edge of the pad just below your hip crease. Secure your feet against the supports.",
        "Cross your arms or hold a light weight close to your chest. Start with your head, torso and legs aligned.",
        "Fold at the hips, keeping your spine steady. Stop before your back rounds.",
        "Squeeze your glutes to return to a straight body line. Stop there without arching back.",
      ]
    case "barbell-good-morning", "resistance-band-good-morning":
      return [
        "Secure the resistance across your upper back, clear of your neck. Stand with knees softly bent.",
        "Brace and send your hips back, letting your torso tilt forward as a unit.",
        "Stop when your hamstrings feel tension. Bring your hips forward to stand tall.",
      ]
    case "rope-cable-pull-through":
      return [
        "Stand facing away from a low pulley with the rope between your legs. Step forward until it is taut.",
        "Let your hands move back between your legs as you hinge at the hips.",
        "Press through your feet and extend your hips, keeping your arms long.",
      ]
    case "bench-supported-barbell-hip-thrust", "bodyweight-bench-hip-thrust",
      "dumbbell-bench-hip-thrust", "single-leg-bodyweight-hip-thrust", "smith-machine-hip-thrust",
      "hip-thrust-machine":
      return [
        "Secure the bench or back pad beneath your shoulder blades. Center any padded load across your hip crease.",
        "Plant the working foot or feet so your shins are close to vertical at the top.",
        "Drive through your feet to lift your hips until your torso and thighs align.",
        "Keep your ribs down and lower your hips under control.",
      ]
    case "bodyweight-floor-glute-bridge", "single-leg-floor-glute-bridge", "mini-band-glute-bridge",
      "barbell-floor-glute-bridge":
      return [
        "Lie on your back, bend your knees and plant the working foot or feet.",
        "Tighten your glutes and lift your hips until your shoulders, hips and working knee line up.",
        "Lower slowly while keeping your pelvis level.",
      ]
    case "machine-belt-squat", "sled-machine-hack-squat", "smith-machine-back-squat",
      "smith-machine-front-squat", "pendulum-squat-machine":
      return [
        "Adjust the machine and its safety stops. Secure the belt or shoulder supports and test the path with a light load.",
        "Plant your feet fully before releasing the catch. Bend your hips and knees together.",
        "Keep your knees in line with your feet as you press back up. Re-engage the catch to finish.",
      ]
    case "barbell-box-squat":
      return [
        "Position a stable box behind you in a rack with safeties. Set the bar securely across your upper back.",
        "Bend your knees and hips until you sit lightly on the box. Keep your feet planted and torso braced.",
        "Stand without rocking forward. Walk the bar back into the rack.",
      ]
    case "paused-barbell-back-squat", "safety-squat-bar-back-squat", "high-bar-barbell-back-squat",
      "low-bar-barbell-back-squat", "heel-elevated-barbell-back-squat":
      return [
        "Set rack safeties and arrange spotting assistance. Rest the bar on your upper back, clear of your neck.",
        "Step back and settle your stance. Bend your hips and knees with your knees following your toes.",
        "At a controlled depth, hold briefly for the paused version. Keep your whole foot supported.",
        "Drive up so your hips and shoulders rise together. Re-rack securely.",
      ]
    case "barbell-front-squat", "paused-barbell-front-squat", "double-dumbbell-front-squat",
      "double-kettlebell-front-squat", "single-arm-kettlebell-front-squat":
      return [
        "Support the load at the front of your shoulders. Use rack safeties and spotting help for a barbell.",
        "Bend your knees and hips as you sit down between your feet, keeping your torso tall.",
        "Stay braced at the bottom. Hold briefly for the paused version.",
        "Press through your whole foot to stand without letting the load tip you forward.",
      ]
    case "kettlebell-goblet-squat", "dumbbell-goblet-squat", "bear-hug-sandbag-squat",
      "two-hand-landmine-squat", "barbell-zercher-squat":
      return [
        "Secure the load close to your chest. For a Zercher squat, cradle the bar in your elbow creases using rack safeties.",
        "Sit down between your feet, keeping the load close and knees tracking over your toes.",
        "Stand by extending your knees and hips together.",
      ]
    case "barbell-overhead-squat":
      return [
        "Practice with a coach and a dowel first. Establish a wide grip and steady overhead position.",
        "Keep the dowel over the middle of your feet as you bend at the hips and knees.",
        "Stop before you lose overhead alignment and push through your feet to stand.",
      ]
    case "bodyweight-air-squat", "banded-bodyweight-squat", "loaded-backpack-squat":
      return [
        "Plant both feet at a comfortable width and brace your trunk. Secure any band or backpack.",
        "Bend at your hips and knees as if sitting down, keeping your heels planted.",
        "Press through both feet to stand tall, keeping your knees aligned with your toes.",
      ]
    case "bodyweight-sumo-squat", "dumbbell-sumo-squat", "kettlebell-sumo-squat":
      return [
        "Take a comfortable wide stance with toes angled outward. Let any weight hang between your legs.",
        "Sit down between your hips and guide your knees in the same direction as your feet.",
        "Press evenly through both feet to stand.",
      ]
    case "bodyweight-jump-squat":
      return [
        "Stand on a clear, non-slip surface. Lower into a shallow squat.",
        "Drive through your legs to jump straight up.",
        "Land quietly with your knees and hips bending together. Regain balance before repeating.",
      ]
    case "chair-sit-to-stand":
      return [
        "Use a sturdy chair against a wall. Sit near the front with your feet under your knees.",
        "Lean forward slightly and press through your feet to stand.",
        "Reach your hips back and sit down slowly.",
      ]
    case "bodyweight-wall-sit":
      return [
        "Stand with your back against a wall and feet a short step forward.",
        "Slide down into a comfortable squat with knees aligned over your feet.",
        "Breathe steadily as you hold. Press through your feet and slide back up.",
      ]
    case "single-leg-pistol-squat", "single-leg-box-squat":
      return [
        "Stand on one leg near a sturdy support. Extend the free foot forward.",
        "Bend the standing knee and sit your hips back toward the box or a manageable depth.",
        "Keep your heel grounded and push through the standing foot to rise. Change sides.",
      ]
    case "bodyweight-cossack-squat", "bodyweight-lateral-lunge", "dumbbell-lateral-lunge":
      return [
        "Start with enough room to take a wide stance.",
        "Shift your hips back over one foot and bend that knee as the opposite leg lengthens.",
        "Press through the bent leg to return to center. Repeat on the other side.",
      ]
    case "dumbbell-bulgarian-split-squat", "bodyweight-bulgarian-split-squat",
      "barbell-bulgarian-split-squat", "smith-machine-bulgarian-split-squat":
      return [
        "Place the top of one foot on a low stable bench behind you. Use a rack and safety stops for a bar.",
        "Keep the front foot planted and lower your rear knee toward the floor.",
        "Push through the front leg to stand. Complete the movement on both sides.",
      ]
    case "stationary-bodyweight-split-squat", "stationary-dumbbell-split-squat":
      return [
        "Stagger your feet on two parallel tracks and lift your rear heel.",
        "Bend both knees, letting the back knee move toward the floor.",
        "Drive through your front foot to rise without moving your stance. Switch legs.",
      ]
    case "alternating-bodyweight-forward-lunge", "dumbbell-forward-lunge",
      "bodyweight-walking-lunge", "barbell-walking-lunge", "dumbbell-walking-lunge":
      return [
        "Stand tall with a clear path ahead. Step forward far enough to plant your whole foot.",
        "Bend both knees until the back knee nears the floor. Keep the lead knee aligned with your foot.",
        "Press through the lead foot to return to standing or step through for a walking lunge.",
      ]
    case "alternating-bodyweight-reverse-lunge", "barbell-reverse-lunge", "dumbbell-reverse-lunge",
      "goblet-kettlebell-reverse-lunge":
      return [
        "Stand tall with room behind you. Step one foot back and land on the ball of that foot.",
        "Bend both knees, keeping the front heel planted.",
        "Press through the front leg and bring the rear foot forward. Repeat on the other side.",
      ]
    case "alternating-jump-lunge":
      return [
        "Begin in a short split stance on a clear surface. Lower by bending both knees.",
        "Jump straight up and switch your feet in the air.",
        "Land with your knees soft, absorb the impact and steady yourself before repeating.",
      ]
    case "bodyweight-curtsy-lunge":
      return [
        "Stand tall and step one foot slightly behind and across the other.",
        "Lower a short distance while keeping your front knee aligned with its foot.",
        "Press through the front leg to stand and alternate sides.",
      ]
    case "dumbbell-box-step-up", "bodyweight-box-step-up", "bodyweight-lateral-step-up",
      "barbell-box-step-up":
      return [
        "Use a stable step low enough to keep your pelvis level. Place your entire lead foot on it.",
        "Press into the step to stand through the lead leg, using as little push from the trailing foot as possible.",
        "Lower the trailing foot slowly to the floor. Switch sides.",
      ]
    case "conventional-barbell-deadlift", "barbell-deficit-deadlift",
      "below-knee-barbell-rack-pull", "sumo-barbell-deadlift",
      "paused-conventional-barbell-deadlift", "snatch-grip-barbell-deadlift":
      return [
        "Stand with the bar over your midfoot. Choose a secure stance and grip. For a rack pull, set both supports evenly.",
        "Bend your hips and knees to reach the bar. Brace your trunk and take up the slack.",
        "Push through your feet and keep the bar close as your hips and shoulders rise together.",
        "Stand tall without leaning back. Hinge first, then bend your knees to set the bar down under control.",
      ]
    case "high-handle-trap-bar-deadlift", "low-handle-trap-bar-deadlift":
      return [
        "Stand centered inside the trap bar. Hinge and bend your knees until you can reach both handles evenly.",
        "Brace and press the floor away, keeping the frame level as you stand.",
        "Send your hips back and bend your knees to lower the frame evenly.",
      ]
    case "single-kettlebell-deadlift", "two-dumbbell-deadlift", "dumbbell-sumo-deadlift":
      return [
        "Stand with the load close to your feet. Bend your knees and hinge to take a secure grip.",
        "Push through your feet and extend your hips, keeping the load close to you.",
        "Reverse the motion to return the weight gently to the floor.",
      ]
    case "barbell-romanian-deadlift", "barbell-stiff-leg-deadlift", "dumbbell-romanian-deadlift",
      "double-kettlebell-romanian-deadlift", "smith-machine-romanian-deadlift",
      "resistance-band-romanian-deadlift":
      return [
        "Start standing with the resistance close to your thighs. Keep a small bend in your knees.",
        "Push your hips back, keeping your spine steady as your hands travel close to your legs.",
        "Stop when your hamstrings feel a stretch, before your back rounds.",
        "Push through your feet and bring your hips forward to stand.",
      ]
    case "single-leg-dumbbell-romanian-deadlift", "single-leg-barbell-romanian-deadlift",
      "bodyweight-single-leg-hip-hinge", "single-leg-kettlebell-romanian-deadlift":
      return [
        "Balance on one foot with the knee slightly bent. Use support while learning.",
        "Reach your free leg back as your torso tips forward. Keep both hips facing the ground.",
        "Stop before your pelvis twists, then press through the standing foot to rise. Change sides.",
      ]
    case "two-hand-kettlebell-swing", "single-arm-kettlebell-swing", "two-hand-dumbbell-swing":
      return [
        "Clear space in front and behind you. Use a weight with a secure grip and learn the hinge first.",
        "Hinge at the hips and guide the weight back between your thighs.",
        "Drive your hips forward and let the weight float up, keeping your arms relaxed.",
        "Wait for the weight to fall before hinging again. Set it down with control.",
      ]
    case "lying-machine-leg-curl", "seated-machine-leg-curl", "single-leg-lying-machine-curl",
      "standing-single-leg-machine-curl", "prone-resistance-band-leg-curl":
      return [
        "Position the resistance just above the back of your ankle. Align your knee with the machine pivot or secure the band low.",
        "Bend the working knee or knees to draw your heels toward the back of your thighs.",
        "Keep your hips steady as you straighten your legs slowly.",
      ]
    case "seated-machine-leg-extension", "single-leg-machine-leg-extension",
      "seated-band-leg-extension":
      return [
        "Sit with your back supported and the resistance just above the front of your ankle. Align your knee with any machine pivot.",
        "Straighten your working leg or legs without lifting your thighs off the seat.",
        "Ease your feet back down, keeping the resistance under control.",
      ]
    case "45-sled-leg-press", "horizontal-seated-leg-press", "single-leg-sled-leg-press",
      "narrow-stance-sled-leg-press", "high-foot-sled-leg-press":
      return [
        "Set the safety stops. Keep your hips and back against the pad and your working foot or feet fully on the platform.",
        "Bend your knees toward your torso, stopping before your pelvis rolls off the pad.",
        "Push through your feet along the machine’s path without snapping your knees straight.",
        "Engage the safety catches before getting out.",
      ]
    case "bodyweight-standing-calf-raise", "machine-donkey-calf-raise",
      "standing-machine-calf-raise", "single-leg-bodyweight-calf-raise",
      "standing-dumbbell-calf-raise", "smith-machine-standing-calf-raise",
      "sled-leg-press-calf-raise":
      return [
        "Place the balls of your feet securely on a stable surface. Use support and set any machine safeties.",
        "Keep your knees steady as you press through the forefoot to raise your heels.",
        "Pause briefly, then lower your heels through a comfortable range.",
      ]
    case "seated-machine-calf-raise", "seated-dumbbell-calf-raise":
      return [
        "Sit with your knees bent and forefeet supported. Position the pad or weights on your thighs just above your knees.",
        "Lift your heels as high as you comfortably can without rolling your ankles outward.",
        "Lower your heels slowly while keeping the load stable.",
      ]
    case "glute-ham-developer-raise", "bodyweight-nordic-hamstring-curl":
      return [
        "Secure your ankles in the equipment or with a trained partner. Use knee padding and assistance while learning.",
        "Keep hips in line with your torso as you lean forward from the knees.",
        "Resist the descent with your hamstrings. Use your hands or assistance to return before losing control.",
      ]
    case "quadruped-donkey-kick", "quadruped-fire-hydrant":
      return [
        "Start on hands and knees with your back level and one knee bent.",
        "For a kick, lift your heel behind you. For a fire hydrant, move your knee out to the side.",
        "Keep your pelvis facing the floor. Lower gently and train both sides.",
      ]
    case "standing-cable-glute-kickback", "machine-glute-kickback", "standing-band-glute-kickback":
      return [
        "Stand supported with the resistance attached securely to the working leg.",
        "Move your thigh back a short distance while keeping your hips square and lower back still.",
        "Return your leg slowly and switch sides.",
      ]
    case "side-lying-clamshell", "mini-band-clamshell":
      return [
        "Lie on your side with hips stacked, knees bent and feet together. Position any band above your knees.",
        "Open the upper knee while keeping your heels together and pelvis still.",
        "Lower slowly. Roll over to train the other side.",
      ]
    case "lateral-mini-band-walk", "forward-monster-walk":
      return [
        "Loop the band above your knees and settle into a shallow squat with feet apart.",
        "Take short steps sideways for a lateral walk or diagonally forward for a monster walk.",
        "Maintain light band tension as the other foot follows. Lead with both legs.",
      ]
    case "standing-cable-hip-abduction", "standing-cable-hip-adduction":
      return [
        "Fasten the low cable to your ankle and hold a stable support.",
        "For abduction, move the far leg out to the side. For adduction, draw the near leg inward.",
        "Keep your trunk steady, return slowly and switch legs.",
      ]
    case "seated-machine-hip-abduction", "seated-machine-hip-adduction":
      return [
        "Sit back against the machine. Set the pads outside your knees for abduction or inside for adduction.",
        "Move your thighs apart for abduction or together for adduction through a comfortable range.",
        "Reverse slowly, keeping both hips against the seat.",
      ]
    case "stability-ball-hamstring-curl", "sliding-floor-hamstring-curl":
      return [
        "Lie on your back with heels on the ball or sliders and arms resting beside you.",
        "Lift your hips and draw your heels toward you by bending your knees.",
        "Extend your legs slowly with hips level, then lower to rest.",
      ]
    case "prone-superman-raise":
      return [
        "Lie face down with arms reaching forward and eyes toward the floor.",
        "Tighten your glutes and lift your arms and legs slightly, keeping your neck long.",
        "Hold briefly and lower gently without forcing an arch.",
      ]
    case "reverse-hyperextension-machine":
      return [
        "Follow the machine setup for the strap and pad. Rest your torso on the support and hold the grips.",
        "Lift your legs from the hips without swinging or arching your lower back.",
        "Stop at body level or sooner, then lower slowly.",
      ]
    case "wall-supported-tibialis-raise":
      return [
        "Rest your back against a wall with your feet slightly forward.",
        "Keep your heels planted and draw the fronts of your feet up toward your shins.",
        "Lower your toes slowly and repeat without rocking.",
      ]
    case "two-dumbbell-farmers-walk", "bear-hug-sandbag-carry", "single-kettlebell-suitcase-carry",
      "double-kettlebell-farmers-walk", "single-dumbbell-suitcase-carry", "trap-bar-farmers-walk",
      "double-dumbbell-front-rack-carry":
      return [
        "Clear a walking lane. Brace and stand with the load secured in the indicated position.",
        "Take short, even steps with shoulders level and torso upright. Resist leaning toward a one-sided load.",
        "Stop before your grip slips. Bend your hips and knees to put the load down.",
      ]
    case "single-arm-overhead-kettlebell-carry":
      return [
        "Clear the lane and overhead space. Start with a light kettlebell held steadily overhead.",
        "Walk slowly, keeping the bell balanced over your shoulder and hips level.",
        "Stop before fatigue affects control. Lower to your shoulder with assistance and switch sides.",
      ]
    case "loaded-yoke-walk":
      return [
        "Set a manageable yoke height and load with an experienced coach. Clear a short lane.",
        "Brace under the crossbar and straighten your legs just enough to clear the feet of the yoke.",
        "Take short, steady steps. Stop and bend your knees to set the yoke down evenly.",
      ]
    case "plate-pinch-hold", "two-dumbbell-static-hold":
      return [
        "Clear the floor around your feet. Take a secure grip, pinching the plate faces for the plate hold.",
        "Stand tall with arms long and shoulders level. Breathe steadily throughout the hold.",
        "Put the load down under control before your grip begins to slip.",
      ]
    case "barbell-high-pull-from-hang":
      return [
        "Practice the hang position with a coach and a light bar. Hinge with arms long and the bar at your thighs.",
        "Extend your legs and hips rapidly, guiding the bar upward close to you.",
        "Let your elbows rise outward, then guide the bar back down to reset.",
      ]
    case "barbell-hang-clean", "barbell-power-clean-from-floor", "barbell-squat-clean",
      "barbell-hang-power-clean":
      return [
        "Learn with a coach and a training bar. Begin at the thighs for a hang clean or over midfoot for a floor start.",
        "Push through the floor and extend your hips, keeping the bar close.",
        "Move under the bar and turn your elbows forward to receive it across your shoulders. Use a partial squat for the power version.",
        "Once stable, stand up and reset with your coach.",
      ]
    case "double-dumbbell-clean", "single-arm-kettlebell-clean", "sandbag-clean-to-shoulder":
      return [
        "Use a light load and practice the receiving position with a coach first.",
        "Hinge, then extend your knees and hips to lift the weight close to your body.",
        "Move under the load to receive it softly at shoulder level. Stand tall and reset.",
      ]
    case "barbell-power-snatch", "barbell-squat-snatch", "barbell-hang-snatch":
      return [
        "Practice with a coach and a dowel. Begin with a wide grip in the assigned floor or hang position.",
        "Drive through your legs and extend your hips, keeping the dowel close.",
        "Move beneath it into a stable overhead squat. Receive higher for the power version.",
        "Stand with the dowel balanced over your feet before resetting.",
      ]
    case "single-arm-dumbbell-snatch", "single-arm-kettlebell-snatch":
      return [
        "Learn with a coach using a light weight. Begin with your hips back and working arm long.",
        "Use your legs and hips to drive the weight upward close to your body.",
        "Guide your hand under the weight and stabilize overhead. Stand tall and return with control.",
      ]
    case "barbell-push-jerk", "barbell-clean-and-jerk", "barbell-split-jerk":
      return [
        "Learn the footwork with a coach and a training bar. Start at your shoulders, completing the clean first for a clean and jerk.",
        "Dip straight down slightly, then drive upward through your feet.",
        "Move under the bar into a partial squat or the practiced split stance with arms extended.",
        "Stabilize overhead before recovering your feet under your hips.",
      ]
    case "kettlebell-clean-and-press":
      return [
        "Practice with a coach and a light bell. Hinge, then use hip drive to bring the bell close to you.",
        "Guide the handle around your hand to settle the bell softly at your shoulder.",
        "Brace, press overhead, then lower to the shoulder and reset before changing sides.",
      ]
    case "barbell-thruster", "double-dumbbell-thruster", "double-kettlebell-thruster":
      return [
        "Start with the load supported at your shoulders and your feet in a squat stance.",
        "Bend at your knees and hips, keeping your chest up and feet planted.",
        "Drive upward through both legs and continue into an overhead press.",
        "Return to your shoulders before starting another squat.",
      ]
    case "kettlebell-turkish-get-up":
      return [
        "Learn each transition with a coach and an empty hand first. Lie on your back, one arm vertical and the same-side foot planted.",
        "Roll toward your opposite elbow and press onto that hand, keeping the raised arm vertical.",
        "Lift your hips, sweep the straight leg under you and settle into half-kneeling.",
        "Straighten your trunk and stand. Reverse the sequence slowly before switching sides.",
      ]
    case "standing-kettlebell-windmill":
      return [
        "Practice unloaded with a coach first. Start with one arm vertical and turn both feet slightly away from it.",
        "Shift your hips toward the raised arm as the other hand reaches down the opposite leg.",
        "Stop before you lose alignment, then drive through your feet to stand and change sides.",
      ]
    case "standing-kettlebell-halo":
      return [
        "Hold a light bell by the sides of its handle just in front of your chest.",
        "Guide it slowly beside your head, behind it and around the other side with ample clearance.",
        "Keep your trunk still. Pause in front and reverse direction.",
      ]
    case "kneeling-ab-wheel-rollout", "stability-ball-rollout", "kneeling-barbell-rollout":
      return [
        "Start kneeling on a padded surface. Place hands on the wheel or bar, or forearms on the ball.",
        "Brace your trunk and roll forward only as far as you can keep your lower back from sagging.",
        "Draw the support back toward you, keeping your shoulders and hips moving together.",
      ]
    case "kneeling-cable-crunch", "seated-machine-ab-crunch":
      return [
        "Settle into the machine or kneel facing a high cable with the rope beside your head.",
        "Keep the resistance steady as you curl your ribs toward your pelvis.",
        "Uncurl slowly without pulling on your neck.",
      ]
    case "bodyweight-floor-crunch", "stability-ball-crunch":
      return [
        "Lie back on the support with knees bent and feet planted.",
        "Draw your ribs toward your hips to lift your shoulder blades, keeping your neck relaxed.",
        "Pause briefly and slowly lower your shoulders.",
      ]
    case "reverse-floor-crunch":
      return [
        "Lie on your back with knees bent above your hips and arms resting beside you.",
        "Gently curl your pelvis toward your ribs until your hips just clear the floor.",
        "Lower your hips without swinging your legs.",
      ]
    case "bodyweight-floor-sit-up", "weighted-plate-sit-up":
      return [
        "Lie on your back with knees bent and feet planted. Keep any plate close to your chest.",
        "Curl your shoulders up and continue to a seated position without throwing your arms forward.",
        "Lower slowly until your back meets the floor.",
      ]
    case "alternating-bodyweight-dead-bug", "alternating-heel-tap":
      return [
        "Lie on your back with knees bent over your hips. Reach your arms toward the ceiling.",
        "Lower one heel toward the floor. For the dead bug, extend the opposite arm back as the leg reaches away.",
        "Stop before your lower back lifts, return to center and alternate sides.",
      ]
    case "alternating-bicycle-crunch":
      return [
        "Lie on your back with knees raised and fingertips lightly supporting your head.",
        "Turn one shoulder toward the opposite knee as the other leg reaches away.",
        "Return through center and alternate without pulling your neck.",
      ]
    case "bodyweight-v-up":
      return [
        "Lie on your back with legs together and arms reaching overhead.",
        "Lift your torso and legs together, reaching your hands toward your shins.",
        "Lower under control and bend your knees if needed to keep your back supported.",
      ]
    case "lying-straight-leg-raise", "alternating-flutter-kick":
      return [
        "Lie on your back with arms beside you and legs raised.",
        "Keep your lower back supported. Lower and raise both legs together for a straight-leg raise or alternate small kicks for flutter kicks.",
        "Limit the range before your back arches and bend your knees to rest.",
      ]
    case "hollow-body-hold", "hollow-body-rock":
      return [
        "Lie on your back and gently press your lower back to the floor.",
        "Lift your shoulders and legs, bending your knees as needed to maintain contact.",
        "Hold and breathe steadily. For rocks, roll a little forward and back without changing your shape.",
      ]
    case "alternating-bird-dog":
      return [
        "Start on hands and knees with wrists under shoulders and knees under hips.",
        "Reach one arm forward and the opposite leg back, keeping hips level.",
        "Pause with your spine steady, return to all fours and alternate sides.",
      ]
    case "bear-plank-hold", "forward-bear-crawl":
      return [
        "Place your hands under your shoulders and knees under your hips. Tuck your toes.",
        "Hover your knees just off the floor with your back level.",
        "Hold still for the plank. To crawl, move one hand and the opposite foot forward in short alternating steps.",
      ]
    case "forearm-front-plank", "high-plank-hold", "weighted-forearm-plank":
      return [
        "Set your elbows or hands under your shoulders. Use a partner to secure and remove any added load.",
        "Step back onto your toes and brace to form a straight line from shoulders to heels.",
        "Breathe steadily. Lower your knees before your hips sag or lift.",
      ]
    case "high-plank-shoulder-tap", "plank-up-down":
      return [
        "Start in a high plank with feet apart and wrists below your shoulders.",
        "For taps, touch your opposite shoulder and replace your hand. For up-downs, lower one forearm at a time, then press back to your palms.",
        "Keep your hips steady and alternate the leading hand.",
      ]
    case "forearm-side-plank", "straight-arm-side-plank", "copenhagen-side-plank":
      return [
        "Lie on your side with the supporting elbow or hand below your shoulder. For Copenhagen holds, support your upper knee on a low stable bench.",
        "Lift your hips until your trunk and thighs form a straight line. Keep your hips stacked.",
        "Breathe steadily, then lower slowly and repeat on the other side.",
      ]
    case "side-plank-hip-dip":
      return [
        "Support yourself on one forearm in a side plank with your elbow below your shoulder.",
        "Lower your hips a short way toward the floor without twisting.",
        "Press through your forearm and feet to lift back to a straight line. Switch sides.",
      ]
    case "straight-leg-hanging-raise", "hanging-bent-knee-raise", "hanging-toes-to-bar",
      "captains-chair-knee-raise":
      return [
        "Use a step to take a secure grip or support your forearms in the captain’s chair. Settle any swing.",
        "Curl your pelvis up as you raise your legs or bent knees. Reach for the bar only if you have the range and control.",
        "Lower slowly. Let your body settle before the next rep.",
      ]
    case "parallel-bar-l-sit-hold":
      return [
        "Support yourself on stable parallel bars with arms straight and shoulders away from your ears.",
        "Draw your knees toward your chest. Extend your legs forward only as far as you can keep your torso upright.",
        "Hold briefly, then bend your knees and place your feet down gently.",
      ]
    case "standing-cable-pallof-press", "standing-band-pallof-press":
      return [
        "Face sideways to a secure chest-height anchor. Hold the handle against your chest in both hands.",
        "Press straight forward while resisting the pull to turn toward the anchor.",
        "Pause, draw your hands back in and turn around to work the other side.",
      ]
    case "high-to-low-cable-wood-chop", "low-to-high-cable-wood-chop", "standing-landmine-rotation":
      return [
        "Use a light load and secure the anchor. Hold the handle or free end with both hands.",
        "Guide it across your body in the chosen arc, allowing your hips and feet to turn with your chest.",
        "Control the return along the same path. Work in both directions.",
      ]
    case "standing-dumbbell-side-bend":
      return [
        "Stand tall holding one dumbbell at your side and keep your hips level.",
        "Slide the weight a short way down the outside of your thigh, bending only to the side.",
        "Bring your torso back upright. Repeat with the other hand.",
      ]
    case "seated-bodyweight-russian-twist", "medicine-ball-russian-twist":
      return [
        "Sit with knees bent and feet down. Lean back slightly with a tall spine.",
        "Turn your chest and hands together a short way to one side, keeping your hips still.",
        "Return through center and turn to the other side without rushing.",
      ]
    case "alternating-mountain-climber", "cross-body-mountain-climber":
      return [
        "Start in a high plank with wrists under shoulders and feet extended behind you.",
        "Draw one knee toward your chest or toward the opposite elbow for the cross-body version.",
        "Return the foot and switch sides, keeping your shoulders above your hands.",
      ]
    case "air-bike-ride", "air-bike-sprint-intervals":
      return [
        "Adjust the seat so your knee remains slightly bent at the farthest pedal position.",
        "Pedal easily while pushing and pulling the moving handles in rhythm.",
        "Build speed smoothly. For intervals, alternate faster efforts with easy pedaling. Let the handles stop before getting off.",
      ]
    case "stationary-bike-intervals", "easy-stationary-bike-ride", "steady-stationary-bike-ride",
      "recumbent-stationary-bike-ride":
      return [
        "Adjust the seat for a slight knee bend when the pedal is farthest away. Secure your feet.",
        "Begin with easy resistance. Pedal smoothly with your hips steady against the seat.",
        "Settle into a steady effort or alternate harder and easier sections for intervals. Ease off gradually to finish.",
      ]
    case "outdoor-road-cycling", "mountain-bike-ride":
      return [
        "Check your brakes and tires, fasten your helmet and pick a suitable route.",
        "Look ahead, keep a relaxed grip and shift gears to pedal smoothly over changing terrain.",
        "Reduce speed before turns and use both brakes progressively to stop.",
      ]
    case "easy-rowing-machine-session", "rowing-machine-intervals", "steady-rowing-machine-session":
      return [
        "Secure your feet and slide forward with arms long and shins near vertical.",
        "Drive through your legs, swing your body slightly back, then draw the handle to your lower ribs.",
        "Reach the arms forward, tip forward from the hips and bend your knees to slide back.",
      ]
    case "ski-ergometer-intervals":
      return [
        "Face the machine with feet planted and handles held near forehead level.",
        "Hinge forward with a soft knee bend. Draw both handles down, finishing with your hands near your thighs.",
        "Rise and reach up smoothly. Alternate brisk pulls with easier recovery periods.",
      ]
    case "elliptical-trainer-session":
      return [
        "Hold the fixed rails to step onto the pedals. Start at low resistance.",
        "Stand tall with feet supported and move the pedals through a smooth oval path.",
        "Use the moving handles once steady. Slow to a complete stop before stepping off.",
      ]
    case "outdoor-trail-hike", "weighted-backpack-ruck-walk", "uphill-trail-hike":
      return [
        "Check the trail and secure any pack close to your back.",
        "Take short, deliberate steps over uneven ground, shortening your stride on climbs.",
        "Look ahead for firm footing and slow down on descents.",
      ]
    case "outdoor-walking-session", "outdoor-tempo-run", "outdoor-easy-run", "outdoor-distance-run",
      "outdoor-run-walk-intervals":
      return [
        "Choose a clear route and begin at a relaxed walk.",
        "Keep your eyes ahead and shoulders loose. Take natural steps at your planned pace.",
        "For run-walk intervals, switch between easy running and walking. Walk slowly to finish.",
      ]
    case "incline-treadmill-walk", "flat-treadmill-walk", "treadmill-distance-run",
      "treadmill-sprint-intervals":
      return [
        "Attach the safety clip and locate the stop button. Begin walking at low speed.",
        "Stay centered and adjust pace or incline gradually. Keep steps under your body.",
        "For intervals, slow the belt between efforts. Walk to cool down and wait for the belt to stop before stepping off.",
      ]
    case "uphill-sprint-intervals", "flat-ground-running-sprints", "shuttle-run-intervals":
      return [
        "Warm up gradually and check the running surface and stopping space.",
        "Build speed with short, quick strides and relaxed shoulders. For shuttles, slow down before changing direction.",
        "Decelerate gradually and recover at a walk before starting again.",
      ]
    case "stair-climber-machine-session", "outdoor-stair-climb":
      return [
        "Choose a clear stairway or a slow machine setting. Keep a rail within reach.",
        "Place each foot securely on the step and push through the leading leg.",
        "Keep your torso tall and your pace even. Slow down before stopping.",
      ]
    case "freestyle-lap-swim":
      return [
        "Swim with a buddy in a supervised pool. Start face down with your body long.",
        "Alternate reaching forward and pulling water toward your hip, using a light flutter kick.",
        "Roll to the side for a breath and breathe out into the water as you turn back.",
      ]
    case "backstroke-lap-swim":
      return [
        "Use a supervised pool with a buddy. Check your lane and locate the backstroke flags.",
        "Float face up with hips near the surface. Alternate overhead arm strokes with a steady flutter kick.",
        "Breathe normally and use the flags to judge your approach to the wall.",
      ]
    case "breaststroke-lap-swim":
      return [
        "Swim with a buddy in a supervised pool. Start with arms extended and legs together.",
        "Sweep your hands out and back toward your chest to breathe. Draw your heels up.",
        "Reach forward as your feet turn outward, sweep back and come together. Glide briefly.",
      ]
    case "butterfly-lap-swim":
      return [
        "Practice with a swim coach in a supervised pool. Begin with both arms reaching forward.",
        "Pull both arms together and time your breath as your shoulders rise.",
        "Return your face to the water as both arms recover forward. Keep your legs together for the dolphin kick.",
      ]
    case "treading-water":
      return [
        "Practice with a buddy in a supervised pool within easy reach of the wall.",
        "Stay upright, sweeping your hands gently out and in while kicking steadily.",
        "Keep breathing normally and take hold of the wall before tiring.",
      ]
    case "alternating-battle-rope-waves", "double-arm-battle-rope-slams":
      return [
        "Check that the rope is firmly anchored. Take one end in each hand and soften your knees.",
        "Move your hands up and down in turn for alternating waves. For slams, lift and drive both ends down together.",
        "Keep a steady base and bring the rope to rest before releasing it.",
      ]
    case "weighted-sled-push", "low-handle-sled-push":
      return [
        "Check the lane ahead and take a secure grip on the sled handles.",
        "Lean forward with a straight line from your shoulders through your hips.",
        "Push the ground away in short alternating steps. Slow down before reaching the end of the lane.",
      ]
    case "backward-weighted-sled-drag", "forward-sled-harness-drag":
      return [
        "Secure the straps or harness and check the entire lane. Use a guide for backward travel.",
        "Take up the slack gradually and walk with short, controlled steps in the direction of travel.",
        "Keep the pull steady. Stop the sled fully before removing the straps.",
      ]
    case "speed-rope-jump-intervals", "jump-rope-double-under", "alternating-foot-jump-rope":
      return [
        "Clear space overhead and around you. Hold the handles near your hips with elbows close.",
        "Turn the rope with your wrists and hop just high enough for it to pass. For alternating steps, change landing feet.",
        "For a double-under, use a slightly higher jump and two quick turns. Land softly.",
      ]
    case "bodyweight-burpee-intervals", "full-burpee-with-push-up", "step-back-burpee":
      return [
        "Bend your knees and plant your hands on the floor. Step or hop your feet back to a high plank.",
        "Keep your body in line. For the full push-up version, lower your chest and press back up.",
        "Bring your feet forward and stand tall. Add a small jump only if you can land softly.",
      ]
    case "bodyweight-jumping-jacks", "low-impact-step-jacks":
      return [
        "Stand with feet together and arms at your sides.",
        "Jump your feet apart as you lift your arms, or step one foot sideways for the low-impact version.",
        "Return your feet and arms together. Change sides on each step jack.",
      ]
    case "running-high-knees-in-place", "marching-in-place":
      return [
        "Stand tall with room to swing your arms.",
        "Lift one knee and swing the opposite arm forward. Place the foot back under your hip.",
        "Alternate sides at a march or quicken to a light run, keeping landings quiet.",
      ]
    case "jogging-in-place", "alternating-butt-kicks":
      return [
        "Start with quick, easy steps in place and relaxed shoulders.",
        "Lift your heels behind you, reaching toward your glutes for butt kicks.",
        "Keep your knees soft as you land and swing your arms naturally.",
      ]
    case "crab-walk":
      return [
        "Sit with your knees bent and hands planted just behind you. Choose a comfortable wrist angle.",
        "Lift your hips slightly and balance on your palms and feet.",
        "Move one hand and the opposite foot at a time, using short steps. Lower your hips to rest.",
      ]
    case "shadow-boxing", "heavy-bag-boxing-rounds":
      return [
        "Clear the area and take a balanced staggered stance. Use wraps and gloves for bag work.",
        "Keep hands near your face. Practice light straight punches, turning your hips and keeping your wrists aligned.",
        "Bring each hand back to guard without snapping the elbow straight. Step to reset between combinations.",
      ]
    case "two-foot-box-jump":
      return [
        "Use a low, stable box on a clear surface. Stand close enough to land near its center.",
        "Dip at the knees and hips, swing your arms and jump with both feet.",
        "Land softly with both feet fully supported. Steady yourself, stand and step down.",
      ]
    case "standing-broad-jump":
      return [
        "Choose a clear, level landing area. Bend your hips and knees and sweep your arms back.",
        "Swing your arms forward as you jump from both feet.",
        "Land on both feet, bending your hips and knees. Balance before resetting.",
      ]
    case "bodyweight-tuck-jump":
      return [
        "Stand on a clear, level surface and bend into a shallow squat.",
        "Jump straight up and bring your knees toward your torso in midair.",
        "Bring your feet back under you and land softly. Regain balance before repeating.",
      ]
    case "lateral-skater-jump", "single-leg-forward-hop":
      return [
        "Balance on one foot on a clear, level surface. Bend your hip and knee slightly.",
        "For skaters, jump sideways onto the opposite foot. For a forward hop, land on the same foot.",
        "Absorb the landing with a soft knee. Pause until balanced and train both legs.",
      ]
    case "overhead-medicine-ball-slam":
      return [
        "Use a non-bouncing slam ball on a clear, suitable floor. Check overhead clearance.",
        "Raise the ball overhead, then bend your hips and knees as you drive it into the floor just ahead of you.",
        "Let the ball settle. Bend your hips and knees to pick it up for the next rep.",
      ]
    case "medicine-ball-wall-throw":
      return [
        "Use a suitable training wall and a light ball designed for wall throws. Clear the area.",
        "Hold the ball near your chest, brace your trunk and push it toward the target with both hands.",
        "Receive a manageable rebound with bent elbows or let the ball settle before retrieving it.",
      ]
    case "bodyweight-inchworm-walkout":
      return [
        "Stand with clear space ahead. Bend your knees and fold at the hips to place both hands on the floor.",
        "Walk your hands out to a high plank, keeping your hips steady.",
        "Walk your hands back toward your feet, then bend your knees and stand.",
      ]
    default:
      return []
    }
  }
}
