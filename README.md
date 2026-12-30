<img src="https://raw.githubusercontent.com/Alec-Vitalievich/Relev-/gh-pages/screen0.png" width="215" align="right" alt="Relevé home">

# Relevé

**iPhone and iPad · iOS 17+ · SwiftUI**

Follow three days of ballet conditioning or build your own gym routine. Log each set and see which weight to try next.

[Interactive preview](https://alec-vitalievich.github.io/Relev-/#preview) · [BariStore](https://alec-vitalievich.github.io/Relev-/#install) · [Download IPA](https://github.com/Alec-Vitalievich/Relev-/releases/latest/download/Releve.ipa) · [Source ZIP](https://github.com/Alec-Vitalievich/Relev-/archive/refs/heads/main.zip)

## Install

Open the [installation page](https://alec-vitalievich.github.io/Relev-/#install) in Safari and tap **Open in BariStore**. Alternatively, paste the [source URL](https://raw.githubusercontent.com/Alec-Vitalievich/Relev-/gh-pages/source.json) into BariStore under **Featured → Sources**.

The IPA is unsigned and needs a compatible signing tool. To build the unsigned package yourself, run `./BUILD-IPA.command` on a Mac with Xcode. The file appears in `IPA-Output/`.

Your first weight is yours to choose. You can change the suggested targets at any time.

<br clear="right">

A pink strength and ballet journal for iPhone and iPad. Relevé runs offline and requires iOS or iPadOS 17 or newer. It uses SwiftUI, Charts and the system file picker. No account, API keys, subscription or third-party packages are needed.

## Run the app

Open [Releve.xcodeproj](Releve.xcodeproj) in Xcode. Select the **Releve** scheme, choose an iPhone or iPad simulator and press **⌘R**. The app uses portrait on iPhone and supports both portrait and landscape on iPad.

For your own iPhone or iPad, connect it to the Mac and select it as the run destination. In the Releve target’s **Signing & Capabilities**, enable automatic signing, choose your Apple development team and use a unique bundle identifier in place of the development placeholder `studio.releve.Training`. Press **⌘R**. Keep the same identifier for future installs to retain the same app data. This project has no signing credentials or App Store distribution profile.

## Your first workout

1. **Today** shows the next scheduled routine. Tap **Switch routine** to train a different day. Tap an exercise for both illustrated positions, cues and set history. Use the pencil to change the routine. **Short on time?** trims the workout to about 20, 30 or 40 minutes, for that session only. It keeps the order and your weights, takes away sets first, then exercises for areas you still train with something else.
2. **Start workout** opens the warm-up. For a timed hold, the timer counts you in for five seconds, then covers both sides with five seconds to change over. Minutes start straight away. The arrows and the exercise list let you skip or revisit an exercise.
3. For a new lift, enter a comfortable starting weight. Relevé fills the remaining untouched sets. Enter the actual load and reps for each set. Check the circle or tap **Log set** when you finish. Only checked sets count. Use **Easy**, **Steady** or **Hard** to record how the exercise felt. **Add set** and **Remove set** change this workout only. To add an exercise, open the exercise list and choose **Add exercise**.
4. The down arrow saves your place. **Finish → Save workout** saves even a partial session, then shows your time, sets, weight lifted and new bests. The workout appears in **Calendar**. Select a saved workout to review, correct or delete it. Select an earlier date and tap **Log a workout** to backfill a session.
5. **Progress** shows the weekly streak, a summary of each week, the last-set chart and upcoming targets by routine. The summary counts workouts, sets, weight lifted and new bests. Use its arrows to look back. With more than 12 sessions of an exercise, the chart can show the last 12, 6 months, a year or everything. Tap a movement for details and earlier sets. A star marks a new personal best: more weight than any earlier session, or more reps at the same weight.

## Supersets, breaks and screen time

- In **Routines**, open a routine with at least two regular exercises. Tap one, choose **Superset with**, pick its partner, then tap **Apply → Save**. Repeat on a linked exercise to add another member. Use **Leave superset** to unlink it. Finishers keep their own rounds.
- Set **Between exercises** and **After each round** separately. Tap a duration for presets or set minutes and seconds up to 59:59. Zero skips the timer. Tap **Next in superset** after logging a set to rotate through the exercises. Shorter exercises drop out when their sets are complete.
- During training, tap **Rest** to start a one-time break or edit the remaining workout. **Also update routine** saves the timing for next time. Pause, resume, add or subtract 15 seconds, or skip from the timer bar.
- Relevé plays a sound or vibrates when a rest or timed exercise ends. If you allow notifications, iOS also alerts you when the phone is locked or you’re in another app. Turn this off with **Settings → Alert when a timer ends**.
- **Settings → Remind me on training days** sends a notification on the days you’ve planned in **Routines**, at a time you choose. It is off to begin with. A day you’ve already trained is skipped, and reminders stop after four weeks away from the app. Each device keeps its own choice.
- **Settings → Appearance** switches between Light and Dark. Automatic follows your device and is the default. Each device keeps its own choice.
- **Settings → Colours and fonts** changes the app’s colour, the lettering of the text and headings, and the text size. Choose one of seven colours or your own. The app works out the other shades and keeps their contrast. The painted covers and your dancer keep their own colours. The choice stays on each device and isn’t part of a backup.
- **My dancer** is behind the portrait at the top of **Today**, and in **Settings**. Choose the face, eyes, hair, extras and the outfits for training and ballet. Your dancer shows every exercise and stands on the routine covers. The choice stays on each device and isn’t part of a backup.
- **Settings → Keep screen awake** is on by default on each device. Relevé releases Auto-Lock when it leaves the foreground. Turn this setting off to conserve battery.

## Ballerina conditioning

| Routine | Initial schedule | Workout |
| --- | --- | --- |
| Strength & Stability | Monday | Easy walk, eight full-body exercises and two rounds of four ballet movements |
| Control & Posture | Wednesday | SkiErg, eight full-body exercises and one round of four finishers |
| Ballet Conditioning | Friday | Elliptical, eight full-body exercises and two rounds of seven finishers |

The starting program follows the three full-body days in your Ballet Workout Routine. Where the plan offered two or three sets, it starts with three. Day 1 uses first position for the demi-pliés and relevés and forward tendus. Day 3 includes both tendu directions. Do the dégagés in each direction on both sides. Estimated times use the lower target, exercise type, number of sides and planned rest periods.

To use an alternative, tap the pencil, select a move and pick a swap. For example, **Dead bug → Bent-knee heel tap** keeps the set count and side-specific target. During training, **Swap exercise** changes just the active session before that exercise has any checked sets.

**Routines → Barre class** is a follow-along class of about 6, 11 or 23 minutes. Your dancer sets the tempo, shows both sides and says what comes next. Pause, go back or skip at any time. Finished moves are saved to **Calendar** and count toward your streak and weekly summary, but not toward targets or personal bests.

**Routines → +** builds your own routine. Choose the repeating days or leave it unscheduled. Select **Add exercise**, then tap a movement to edit its range, sets, rest period or finisher status. **Edit** enables reordering. Finishers are grouped at the end and alternate in rounds. Each exercise can appear once in a routine. **Library → +** adds a custom movement, with optional notes and a choice of an existing illustration to reuse. Open it in the library to edit it, or to delete it while no routine or saved workout uses it.

Every exercise guide has **My note** for a seat height, grip or cue. The note shows under the exercise’s name while you train, and backups include it.

## Weights and progression

- The app stores kilograms internally. Settings can display kilograms or pounds. A weight you logged in the other unit shows as the nearest half, such as 88 lb for 40 kg. The log keeps the exact weight. Log a single dumbbell for one-arm and goblet exercises, each hand’s weight when using a pair, total bar plus plates for barbell lifts and total added load for optional weights. Zero means no added load.
- While you train a barbell exercise, a line under the sets shows which plates go on each side for the next set, using the fewest plates. If your plates can’t make the weight, it shows the closest weight below it. Choose your bar and plate sizes in **Settings → Bar and plates**. Kilograms and pounds keep separate choices.
- Before the first set of a weighted exercise from 5 kg up, Relevé suggests lighter warm-up sets, at about half and three quarters of your weight. Barbell lifts start with just the bar and list the plates. Once you’ve trained an area, it suggests a single set for the next exercise there. Warm-up sets aren’t logged. Turn them off with **Settings → Suggest warm-up sets**.
- In the weekly summary, weight lifted is weight times reps. It counts both dumbbells of a pair and both sides.
- There is no assumed starting weight for a loaded lift. Set a starting weight in the exercise guide or enter one during your first workout. The last checked set is the reference load. A workout in progress keeps its original targets.
- Build reps one at a time toward the upper target. Two separate full sessions at the same weight, with all sets at the top of the range and marked Easy, can trigger a one-step increase on a later day. Easy means you could have done at least two more controlled reps. Choose the smallest available step for dumbbells and bars in Settings. The app holds when the jump exceeds 10%. A harder session or missed minimum can lower the suggested weight. Timed exercises progress in steps of five seconds or five minutes within their configured ranges.
- The program is a training aid. The specific progression rules are app design choices. Adjust loads and rest as needed. Stop if you feel pain and seek qualified instruction for unfamiliar movements. Background reading includes [ACSM’s position stand on progression](https://pubmed.ncbi.nlm.nih.gov/19204579/) and [Mayo Clinic’s guidance on weight training technique](https://www.mayoclinic.org/healthy-lifestyle/fitness/in-depth/weight-training/art-20045842).

## Calendar and data

A streak counts consecutive Monday–Sunday weeks with at least one saved workout. You keep the streak throughout the current week to allow for rest days. Multiple sessions in one week add to the workout count. The schedule repeats across the calendar, including past months. The checkmarks and totals use actual saved sessions.

Data is local to each installation. **Settings → Automatic backups** saves a copy to a folder you choose when you leave the app, and keeps the last seven days. It never replaces or deletes a copy that something else has changed. **Settings → Export backup** writes a JSON file containing routines, custom exercises, settings, notes, history and any unfinished session. Keep it private. Transfer it using Files or AirDrop, then use **Import backup** on the other device. Import replaces the destination log after confirmation. Export the destination first if it has records you need. There is no automatic syncing or merging.

## Verification

Run the FlowTests target with **Product → Test** on a simulator. Tests use an isolated file. The tablet test checks both orientations. The standalone logic checks can be run from this directory.

```sh
swiftc App/AppLook.swift App/Dancer.swift App/Domain.swift App/Catalog.swift App/BackupLog.swift Tests/BackupTests.swift Tests/LogicTests.swift -o /tmp/releve-checks
/tmp/releve-checks
```

[Preview](Preview) contains simulator screenshots. Example workout values in the previews are test data. New installs start with no history. [Artwork.md](Artwork.md) explains how the dancer, covers and icon were made.


## Automatic releases

Push a higher three-part `CFBundleShortVersionString` and a higher integer `CFBundleVersion` in `App/Info.plist` to `main`. For example, after 1.0.0 (1), use 1.0.1 (2). The commit subject becomes the release note.

[Publish to BariStore](https://github.com/Alec-Vitalievich/Relev-/actions/workflows/baristore.yml) runs the logic tests, builds an unsigned device IPA and checks its contents. For a new version it creates the GitHub release, downloads and verifies the published file, then prepends the version to the existing BariStore feed. Subscribers keep the same source URL. An unchanged version only runs checks. You can also run the workflow manually on main.
