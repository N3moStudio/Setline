<p align="center"><img alt="Setline" src="Resources/Assets.xcassets/AppIcon.appiconset/Icon.png" width="108" /></p>

# Setline

An iPhone training journal that works without an account. **Home** starts a quick workout, **Routines** saves repeatable sessions, and **Profile** keeps your stats, measurements and workout history together.

## First run

Choose an optional name and photo, select pounds or kilograms, then pick your colors and choose whether to allow rest alerts. Setline’s original sky blue and black are the default. Under **Settings → Appearance**, try any of nine additional themes in light or dark mode. The seven-position size slider starts at Ultra compact. Reset to Ultra compact restores the starting size without changing colors. Tap any of the ten theme swatches to apply it immediately. System accessibility categories pass through unchanged.

## Run

Open [Setline.xcodeproj](Setline.xcodeproj) in Xcode 26 or newer. Select the **Setline** scheme and an iPhone simulator running iOS 17 or newer. For a physical iPhone, sign the Setline app and its embedded SetlineLive widget with the same development team. Keep the app bundle identifier as the prefix of the widget’s identifier.

The repository includes compiled exercise artwork and the library JSON. The iPhone target uses Apple frameworks and has no external package dependencies. The Swift package in the root is for testing the platform-independent model.

## Import and export in 0.7.0

Open **Profile → Import & Export**. Choose a direction, then a source or destination. For single routines, hold a routine card and choose **Export**. Review the selected items and notes before saving.

- **Import → Sample files** saves examples for routines, dated workouts, multi-session progress and custom exercises. Give the relevant example and the AI instructions to your assistant. Use **Choose Files** to select one or more JSON, CSV or TSV files (32 MB combined). Select a custom exercise CSV alongside the plans that use it. Setline reads the library first. Review the selection and confirm once. If a file fails validation, nothing is saved.
- Completed workouts contribute to the calendar, charts, exercise history and previous working sets on their recorded dates. Saved plans stay separate. Select **All time** to see older history.
- After a successful routine transfer, Setline offers a separate history transfer. After history, you can review a Markdown file for Codex containing just the sessions transferred. Notes start off each time. You can choose **Done** after any step. Nothing goes to an AI service automatically.
- For personal Hevy transfers, choose **Hevy** and use [your own Hevy Pro API key](https://developers.hevy.com/api-key) on your device. Setline keeps the key in memory for this flow. It makes direct requests to Hevy, with no background sync. Sharing a file or using a public OAuth integration is separate from this personal connection. See [Hevy authentication](https://developers.hevy.com/authentication) and [developer terms](https://developers.hevy.com/terms).
- Hevy uploads create new items. Matching routine names and matching workout titles with the same start time are skipped. Unsupported sets or missing exercise matches can stop a batch. After a connection error, check Hevy before retrying because some items may already have been saved. Use a Setline file for a lossless transfer between devices.
- The file picker also accepts Hevy workout exports and English Strong CSVs. Confirm the weight unit for each Strong file. The Strong conversion for Hevy is experimental and only carries workout history.

## Workout changes in 0.6.0

- **Reps/side** means enter reps for one side. A 40 lb dumbbell row for 10 reps on each arm counts as one working set, 20 total reps and 800 lb of volume. Rep records and estimated 1RM use 10 reps. Warm-ups stay out of working totals. Tap the explanation above the set to see how it works.
- For unequal reps at one weight, tap the set number, choose **Adjust Values → Total** and enter the combined count. For different weights, use separate Total rows. Change the default for a movement in **Edit Exercise → Reps per side**. Existing logged sets and saved targets keep their original meaning.
- Setline files preserve per-side counts. Older workouts and Hevy imports keep the recorded reps. Setline can reuse the weight without copying a combined count into a per-side field. Once a movement has per-side records, only comparable sets contribute to most reps and estimated 1RM.
- **Import & Export → Export → Hevy → Strong CSV for Hevy** writes kilograms and combined reps. Hevy may count those reps as a longer single set. [Hevy officially supports direct Strong exports only](https://help.hevyapp.com/hc/en-us/articles/35687878672663-Importing-Strong-Data-into-Hevy), so acceptance of this conversion is uncertain. Use Setline files to preserve all set details.

- **History → Edit Workout** changes the time, duration, exercises, sets, RPE and notes in a draft. Save commits that session. Cancel keeps the original. Use **Calendar → Log Workout** for days you missed.
- Tap the duration to pause and resume. Timed sets freeze, and a separately started rest timer keeps counting down. Swipe a set toward the leading edge to delete it and tap Undo to restore it. Use **Exercise options → Reorder Exercises** to drag exercises.
- **Add Warm-up Sets** previews 40% × 5, 60% × 5 and 80% × 3 of the working weight. Edit these in **Settings → Workouts → Warm-up Calculator**. The selected gym supplies the bar and available plate pairs. Change the dumbbell and other rounding steps separately. The calculator skips repeated weights and preserves completed sets.
- A first session establishes a baseline. A subsequent record shows the prior and new results while you log. The save screen summarizes training time, volume, muscles worked and records. Turn off live records in Workout settings.
- For supported bodyweight exercises, Setline uses the latest body weight recorded by the workout date and time. Weighted movements add external resistance. Assisted ones subtract assistance, never below zero, and use rep records only. Without a body weight, assisted volume is zero. Added weight still counts for weighted exercises.
- **My Routines** lists all saved routines in order. Hold a routine to edit, duplicate, export or delete it.
- **Settings → Backup & Restore → Choose Private Folder** turns on optional backups to a folder in Files, including iCloud Drive. The latest two versions are readable JSON. Check the folder is private. Restore requires confirmation. Photos and Apple Health permissions stay on the device.
- **Settings → Apple Health** can send workouts with a duration and body weight entries separately. Both start off. HealthKit requires a signing profile with the HealthKit entitlement. This integration writes only. It skips bulk imports and restored backups. Updating a session uses its existing sync identifier. Deleting a session in Setline leaves its Health copy in place.

## Features in this build

- Swipe right on any onboarding step after the first to go back. Your name, photo, weight unit and color choices stay in place.
- Adjust a profile photo in setup or by tapping the profile header. Drag to move the image, pinch or use the slider to zoom, and tap Done. Save Changes commits the crop. The image and framing stay on this device and are excluded from journal backups.
- **Profile → Statistics** shows sets per muscle, side-by-side weekly comparisons in radar or bar form, a blue muscle heat map, main exercises, personal records and monthly reports. Comparisons use the primary target for each set. The heat map also includes supporting muscles.
- **Profile → Measures** shows a separate chart and dated history for each measurement. Tap + to log any combination of 17 measurements on one date, with an optional progress photo. Only entered values are saved. Photos stay on this iPhone.
- **Settings** groups profile and notifications under Personal, workout preferences, timers, equipment and units under Training, and transfers and backups under Data.
- **Start Quick Workout** opens an empty workout. Complete at least one set to enable Finish. You can leave the title as Quick Workout or rename one saved entry with the pencil. Calendar highlights workout days and lists the names and times below the selected day.
- Start Upper Day or Full Body A, edit set targets and exercise order, or choose from 37 customizable sample sessions. These are single-session examples with no automatic weekly progression. Save a finished workout as a routine or schedule a routine from Calendar.
- Browse 451 illustrated movements by name, muscle, equipment, category or alias. Add an exercise or edit its name, illustration, notes and tracking defaults. Search favors exact exercise names, primary muscle and equipment matches, lifts used in more of your saved workouts, then recently used lifts and a curated list of common movements. Try searching for RDL or bench press.
- **Profile → Exercises** shows up to 15 recent movements above the full 451-exercise list. Personal exercises appear under **My Exercises**. Workout pickers show each exercise once. Older exercise IDs stay available in previous workouts and routines so notes, photos and timers remain linked.
- Edit a routine and tap a set to choose an exact rep target or a range. When the previous session for this routine reached the top of the range on every matching working set or fell short on every set, a short suggestion can appear. Setline leaves the weight and rep targets under your control.
- Link exercises with the chain icon in a routine or **••• → Add to Superset** in a workout. Checking a set moves to the next partner. Each exercise keeps its own timer. Turn off automatic movement under **Settings → Workouts → Smart superset scrolling**. The Live Activity follows the next unfinished round.
- **Exercise Details** has Summary, History and How To tabs. Tap the matching exercise picture on Summary or How To to enlarge it. Review each session, compare all-time and yearly records, check set records by rep count, or pin reminders for later workouts. Summary charts and records exclude warm-ups.
- **Exercise Details → How To** pairs each offline animation with three to six steps. Expand **Common mistakes** for two more cues. Tap the animation to play at full or half speed. Drag the slider to pause on a frame. VoiceOver can step through one frame at a time. Reduce Motion keeps the preview still until you choose to play.
- Custom exercises support personal videos. A clip and its preview stay on the iPhone, separate from journal exports. Removing an existing personal video restores the bundled illustration if available.
- Track reps, weight and reps, time, distance and time, weight and distance, or weight and time. Rest starts off. Tap **Rest** on an exercise, turn the wheel and tap **Done** to save its duration across workouts. The sliders button opens timer settings and quick choices. The toolbar timer lists the exercises in your current workout. Tap a set number to adjust values, mark it as a warm-up or remove it. For timed sets, enter a target or start with a blank field to count up. Check off a completed set and use Finish to save.
- Use **••• → Replace Exercise** during a workout or tap the swap icon in the routine editor. Where a close match exists, up to four alternatives appear above the list. Filters narrow the choices. Each replacement uses its own history and pinned notes.
- If you change the set count, edit the exercise list or change supersets during a routine, **Finish** offers **Update Routine & Save** and **Keep Routine & Save**. Review the proposed exercise and set counts before choosing. Updating keeps the targets for surviving sets and removes exercises left with no sets. Changing a weight, reps or RPE alone leaves the plan unchanged. Both choices put only completed sets into history.
- Under **Settings → Workouts → Previous column**, choose **Any workout** (default) or **Same routine**. For example, compare your bench press with your last Upper Day even if you benched again on Full Body A. A dash means there’s no matching set yet. Quick workouts always compare across workouts. Tap a previous set to copy it or open **••• → Previous workout** to see the date and all the matching working sets.
- **Autofill previous sets** is independent of that comparison. It uses the latest matching weight, reps and RPE across workouts. The fields stay editable until checked. Warm-ups and incomplete sets don’t count. Routines keep their planned set count. Quick workouts start with up to three matching sets and **Add Set** recalls the next one. Turn off autofill in **Settings → Workouts** to start with the original plan or empty fields.
- Tap the muscle figures in a workout, then tap either figure for a larger view. Switch between Front and Back, pinch to zoom and drag to pan.
- In **Exercises → Exercise Details → Edit**, choose your own photo or switch back to an illustration. Exercise photos stay on the device and are excluded from exports and backups.
- Tap **Note** beside Rest to choose Pinned Exercise Note or Workout Note. Type in the field that opens under the exercise. Repeat to create additional notes, tap the icon beside a field to move that note between types, or edit a note and use its trash button to remove it. Pinned notes return next time. Workout notes stay with that exercise in that session. Finish saves a snapshot of the pinned notes. The toolbar note button adds a note for the entire workout.
- Drag the RPE slider in half steps, then tap Done or Clear. One value above the slider shows the current RPE. The saved rating appears on the set, in previous results and in exports. VoiceOver announces the selected value.
- Tap the front and back figures to inspect the worked muscles. Blue regions reflect completed working sets and include any secondary muscles. The logged set count remains independent of the number of highlighted areas.
- Minimize and resume the current session. Schedule a named workout, view monthly history, or start another copy of a past workout. Scheduled items appear in Calendar.
- Open Profile → Statistics for a weekly muscle map, distribution charts, main lifts and a monthly report. Customize six additional sections. Review estimated one-rep max, volume by exercise or target, sets by muscle group, and personal records from 1 to 20 reps. Record body measurements and compare photos selected from the photo library.
- Choose pounds or kilograms and inches or centimeters. Distances are in meters. Tap **LB** or **KG** above the weight column, beside an editable target, or under **Exercise Details → Defaults** to choose a unit just for that exercise. **Use default** follows Settings again. Unit changes convert the display without changing the load. Workout totals use the main unit. Saved workouts and ChatGPT reviews keep the units used at finish.
- Add a gym under Settings → Equipment. Select its bar and available plate sizes. Workout rows show total weight. Open **Plate Calculator** from the exercise menu to check plate pairs.
- Choose **Enable Notifications** during setup for rest alerts, or **Not Now** to skip the iOS prompt. Manage rest alerts and optional calendar reminders separately in **Settings → Notifications**. Each exercise still needs its own rest duration.
- Live Activities start with a workout by default when allowed by iOS. The Lock Screen and expanded Dynamic Island show the next set. Tap the checkmark to log a set with valid values. A pencil opens Setline if you still need to fill in the set. During rest, adjust the countdown by 15 seconds or skip it. When no sets remain, **Add an exercise** opens the picker for that workout. Tap the activity itself to return to the session. Finishing or discarding ends the activity. Disable it in **Settings → Notifications**.
- Save a manual journal backup to Files, restore a Setline backup with confirmation, or export completed sets to CSV.

## Import and sharing

### Workouts logged in ChatGPT

1. Open **Profile → Import & Export → Import → Paste workout history**. Tap **Copy ChatGPT Prompt**. Paste it into the conversation where you recorded your workouts and add the dates you want.
2. Paste the JSON reply into Setline and tap **Review**. You can also use **Choose Files** for a saved JSON or CSV file. Setline reads the text locally and never requests access to your conversations.
3. Use the circles to select sessions in **Review Import**. Tap a workout to edit its date and time and check its sets and notes. Choosing a subset leaves unrelated library items and routines out of the import. Moving a session preserves its duration.
4. **Show pinned notes next time** adds distinct pinned reminders to the exercise without deleting existing ones. Turn it off to keep pins in the imported history only. Workout notes stay with the session. Exercise notes stay with that exercise on that day. Set comments appear as exercise notes labeled with the set number.
5. Tap the import button at the bottom of the review. Find the workouts under **Profile → Calendar** or in your workout history. The importer skips existing workout IDs and sessions with the same name and start time. Give same-name workouts on one date different times in the review.

Dates use `YYYY-MM-DD` in local time. A missing time defaults to noon. A missing duration adds zero training minutes. A time with a UTC offset in the original Setline CSV keeps its absolute timestamp. Optional fields can be omitted. The following example contains fictional data.

```json
{
  "workouts": [{
    "date": "2026-03-14",
    "time": "18:30",
    "durationMinutes": 45,
    "name": "Upper Day",
    "unit": "lb",
    "note": "Trained after work.",
    "exercises": [{
      "name": "Flat Barbell Bench Press",
      "notes": ["Last set felt heavy."],
      "pinnedNotes": ["Keep shoulder blades together."],
      "sets": [
        {"weight": 95, "reps": 8, "type": "warmup"},
        {"weight": 115, "reps": 6, "rpe": 9.5, "note": "Paused the last rep."}
      ]
    }]
  }]
}
```

For a dated CSV, use one row per completed set. Use Date, Workout, Exercise and the appropriate numeric fields from Weight, Unit, Reps, Seconds and Meters. Specify lb or kg with Weight. Optional columns include Time, Duration minutes, Set, Set type, RPE, Workout note, Exercise note, Pinned note and Set note. Repeat the same workout, date and time on its rows.

### Routine files

Touch and hold a routine card for **Edit**, **Duplicate**, **Export** or **Delete**. Tap the title to see your routine, set targets and progress by volume, reps or duration. Use **Edit Routine** to change the plan. Tap **Start Routine** to train.

Open **Routines → Import & Export** to export all routines as Setline JSON or pick routines from a Setline file or Hevy CSV with templates. The routine picker skips duplicates, workout history and unrelated exercises. Review imported exercises and optional pinned notes before saving. Exports omit notes and instructions by default.

### Files and backups

Open **Settings → Import & Export** to choose a UTF-8 Hevy workout CSV, Setline workout CSV, library spreadsheet saved as CSV or TSV, or a Setline JSON export up to 32 MB. The preview lists additions, changes and skipped duplicates. Confirm to merge. Exercise IDs and names link to the library. Existing notes are preserved. Updates to matching exercise definitions require the update toggle. Empty rest defaults can be filled from the file. Check automatically matched exercises after importing a new library.

For library CSV use Exercise, Category, Target, Equipment and Track columns. Export the current library for a template with optional IDs, search aliases, secondary muscles, rest duration, pinned cues and illustration IDs. For multiple notes, the first entry stays in its original CSV column. The remaining entries use JSON arrays in the additional note columns. Workout CSV preserves superset groups and minimum and maximum rep targets separately from the reps performed. Setline JSON also supports routines with linked exercises and full set targets.

Hevy rows explicitly named “TEMPLATE - Name - NOT COMPLETED” become routines, keeping their placeholder sets out of history. Template cues supply missing pinned notes. Rest durations in those cues can become exercise defaults. Imported zero-weight sets can retain their reps without contributing to strength records. Dates without an offset use the device’s local time zone.

Use a workout’s review action or the full-history review to preview text you can copy, save or share with ChatGPT. Notes are opt-in for these reports and portable exports. Nothing is sent to an AI service automatically.

## Calculation and storage choices

Completed working sets count toward charts. Weight-based volume sums load multiplied by reps. The estimated max uses the logged load for a single rep and the Epley estimate for multiple reps. Muscle totals count the primary target once per working set. A streak extends through the previous week when the current week has no completed session yet.

The journal and selected photo copies live in the application’s private storage. Keep a backup before removing the app. The JSON backup includes measurements, workouts and notes in readable form. Save it to a private location, such as your own iCloud Drive. The app validates the backup before a confirmed restore replaces the journal. Photos and notification preferences stay on the current device. CSV weights use kilograms.

This build has no Health integration, automatic iCloud sync, live service connections or public leaderboards. The timers use timestamps so time spent outside the app counts. Notification delivery depends on iPhone settings.

## Verify

Run from the repository root.

```sh
python3 Tools/check.py
swift test
xcodebuild -project Setline.xcodeproj -scheme Setline -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

The first two checks work on Linux with Python 3 and Swift 5.9 or newer. The last step uses Xcode on macOS. The [workflow](.github/workflows/verify.yml) also builds and launches the iPhone app, checks tab navigation, exercise selection, logging a set, saving a workout and opening gym settings, and saves simulator screenshots as an artifact.

## Resources

[Resources/Art/Exercises.json](Resources/Art/Exercises.json) holds the ordered active exercises and their guides. [Tools/Motion](Tools/Motion) generates the animations, matching posters and exercise icons. [Tools/catalog.txt](Tools/catalog.txt) maintains the underlying exercise IDs, aliases and older entries for saved workouts. To regenerate the base catalog and archived artwork with Python and CairoSVG installed, run `python3 Tools/build.py` followed by `python3 Tools/check.py`. Preserve existing IDs when migrating a released library.

The original concept images in Design predate the current three tabs. Those mockups use [Lucide](Design/Lucide-LICENSE.txt) and [Inter](Design/Inter-LICENSE.txt). The native app uses SF Symbols and system text.


## Presentation credits

Theme palettes, interface sizing and onboarding presentation are based on Elsepin by N3mo Studio. The [MIT notice](Resources/Credits/Elsepin-MIT.txt) and [Elsepin Source License](Resources/Credits/Elsepin-Source-License.txt) are bundled under Settings → Credits. The latter includes a restriction on paid distribution of covered additions.


## Illustrated guides

The [motion renderer](Tools/Motion) generates silent illustrations from articulated 3D models. [The animation index](Resources/Studio/index.json) links each exercise to a video and its opening frame. The public project contains original artwork. Recordings and personal photos are excluded.

Use `python3 Tools/check.py` to check the catalog, unique file pairs and hashes. With FFmpeg 7.1.5, run `python3 Tools/check_frames.py` to decode each recorded zero-based frame from its final MP4 and compare the JPEG bytes. Encoders in other versions can produce different JPEG bytes.
