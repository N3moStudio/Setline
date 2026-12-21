<p align="center"><img alt="Setline" src="Resources/Assets.xcassets/AppIcon.appiconset/Icon.png" width="108" /></p>

# Setline

An iPhone workout log with two tabs, Workout and Progress. Start a session, add exercises in the order you want, and check off sets as you go. Repeat a completed session from history. Setline works without an account.

## Design previews

These are design mockups. The exercise illustrations and names come from the bundled library. The simulator renders system controls using the installed iOS version.

| Workout and Progress | Exercise library and notes |
| --- | --- |
| ![Workout and Progress design previews](Design/Workout.png) | ![Exercise picker and details](Design/Library.png) |

## Run

Open [Setline.xcodeproj](Setline.xcodeproj) in Xcode 16 or newer. Select the **Setline** scheme and an iPhone simulator running iOS 17 or newer. For a physical iPhone, choose your development team and an available bundle identifier in Signing & Capabilities.

The repository includes compiled exercise artwork and the library JSON. The iPhone target uses Apple frameworks and has no external package dependencies. The Swift package in the root is for testing the platform-independent model.

## Features in this build

- Browse 507 illustrated movements by name, muscle, equipment, category or alias. Add an exercise or edit its name, illustration, notes and tracking defaults. Try searching for RDL.
- Track reps, weight and reps, time, distance and time, weight and distance, or weight and time. Set separate warm-up and working rest durations. Tap a set number to adjust values, mark it as a warm-up or remove it. For timed sets, enter a target or start with a blank field to count up. Check off a completed set and use Finish to save.
- Minimize and resume the current session. Schedule a named workout, view monthly history, or start another copy of a past workout. Scheduled items appear in Calendar.
- Customize six Progress sections. Review estimated one-rep max, volume by exercise or target, sets by muscle group, and personal records from 1 to 20 reps. Record body measurements and compare photos selected from the photo library.
- Choose pounds or kilograms and inches or centimeters. Distances are in meters. Each saved workout keeps its weight unit when you change the display setting.
- Add a gym under Settings → Equipment. Select its bar and available plate sizes. See plates per side for your next barbell set or use the plate calculator in the exercise menu.
- Turn on optional local notifications for rest and scheduled workouts. Notifications require permission. Setline requests it only when you turn on a reminder.
- Save a manual journal backup to Files, restore a Setline backup with confirmation, or export completed sets to CSV.

## Calculation and storage choices

Completed working sets count toward charts. Weight-based volume sums load multiplied by reps. The estimated max uses the logged load for a single rep and the Epley estimate for multiple reps. Muscle totals count the primary target once per working set. A streak extends through the previous week when the current week has no completed session yet.

The journal and selected photo copies live in the application’s private storage. Keep a backup before removing the app. The JSON backup includes measurements, workouts and notes in readable form. Save it to a private location, such as your own iCloud Drive. The app validates the backup before a confirmed restore replaces the journal. Photos and notification preferences stay on the current device. CSV weights use kilograms.

This version has no Health integration, automatic iCloud sync, third-party history import, Live Activities or program builder. The timers use timestamps so time spent outside the app counts. Notification delivery depends on iPhone settings.

## Verify

Run from the repository root.

```sh
python3 Tools/check.py
swift test
xcodebuild -project Setline.xcodeproj -scheme Setline -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

The first two checks work on Linux with Python 3 and Swift 5.9 or newer. The last step uses Xcode on macOS. The [workflow](.github/workflows/verify.yml) also builds and launches the iPhone app, checks tab navigation, exercise selection, logging a set, saving a workout and opening gym settings, and saves simulator screenshots as an artifact.

## Resources

[Tools/catalog.txt](Tools/catalog.txt) defines the exercise names, aliases, categories, targets, equipment and illustrations. [Tools/illustrate.py](Tools/illustrate.py) draws the pictograms. To regenerate them with Python and CairoSVG installed, run `python3 Tools/build.py` followed by `python3 Tools/check.py`. Bundled IDs are derived from the display names at generation time. Preserve existing IDs when migrating a released library. In-app edits retain the original IDs.

The mockups use [Lucide](Design/Lucide-LICENSE.txt) and [Inter](Design/Inter-LICENSE.txt). The native app uses SF Symbols and system text.
