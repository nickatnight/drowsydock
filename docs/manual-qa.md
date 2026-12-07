# QA

`docs/manual-qa.md` held 107 rows that the owner worked through by hand at every merge. Job 004 automated most of them and gave others to a live script. Job 014 deleted that script and made its rows checklist steps again. Two buckets remain:

1. **Automated**: `scripts/check.sh task` runs them on every commit, through `swift test --package-path Packages/DrowsyDockKit`. No grant, no Dock and no screen are needed.
2. **Manual**: the checklist below, for what needs the real app on the real Dock, hardware, a macOS permission dialog or a human eye.

Every row keeps its number. The table after the checklist maps each automated row to the tests that replaced it. It is the only place that ties a test to its QA row. Some rows are in both: the table names their tests, and the checklist checks them on the real Dock.

`scripts/check.sh fast` fails when a test named here doesn't exist, when an automated row names none, or when this file doesn't name, in backticks, a Swift file that the coverage gate exempts. The last section lists the exempt files.

## Before a merge

On a clean checkout of the branch you're about to merge, build and open the app, then work through the checklist:

```sh
xcodebuild -project DrowsyDock.xcodeproj -scheme DrowsyDock \
  -configuration Release -destination 'generic/platform=macOS' -sdk macosx \
  -derivedDataPath build/dd build
open build/dd/Build/Products/Release/DrowsyDock.app
```

An ad-hoc signed build is a new app to macOS. After each build, grant DrowsyDock Accessibility access again, as the precondition under "The Accessibility grant dialogs" says.

Watch the log in a second terminal. `log stream` needs an administrator account:

```sh
log stream --level debug --predicate 'subsystem == "app.drowsydock.DrowsyDock"'
```

`Overlay:` lines, `Frame checks started`/`stopped` and `Power source notification` are debug lines, so `log stream` needs `--level debug` for them. Each `Changed:` line is a status change. `Power source notification` comes with every IOKit callback, including ones that change nothing in the menu.

After a row that changes a Dock setting, put the setting back.

To measure idle CPU, use the command below. It averages DrowsyDock's CPU over 60 one-second samples and skips `top`'s first sample, which has no earlier sample to compare with. Activity Monitor's % CPU over the same minute also works.

```sh
top -l 61 -s 1 -stats cpu -pid "$(pgrep -x DrowsyDock)" |
  awk '/^[0-9.]+ *$/ && k++ {s += $1; n++} END {printf "%.2f%%\n", s / n}'
```

Before measuring, close the menu and move the pointer at least 130 points away from the Dock. From that distance, the once-a-second frame checks stop. Then wait about 10 s for transitions, fades and frame checks to end. Keep it that way for the whole minute. Opening the menu or hovering over the Dock adds AppKit's own work and spoils the run.

## Manual checklist

### Launch and the menu

| # | Check | Expected |
|---|---|---|
| 1.1 | Launch the app. | A small battery with cat ears appears in the menu bar. No Dock icon appears, and the app is absent from the Cmd-Tab switcher. |
| 1.2 | Choose Quit DrowsyDock from the menu. | The icon disappears and `pgrep -x DrowsyDock` prints nothing. |
| 1.3 | Launch it again, open the menu and press Cmd-Q. | Same as 1.2. |
| 3.0 | Launch the app while watching the log. | `Started: <menu line> (real)` |
| 3.1 | On battery, open the menu. | The first line reads like `63% · Discharging · Drowsy`, and the percentage matches `pmset -g batt`. On a Mac with no battery, 3.8 applies instead. |
| 7.0 | Launch with the grant and read the log. | `Observing the Dock list for: ["AXCreated", "AXUIElementDestroyed"]`. A harness run against the Dock on macOS 27 found that the list accepts these two and rejects `AXMoved` and `AXResized` (-25207, notification unsupported). Note any difference here. |

### Simulate battery

Choose each level from Debug ▸ Simulate battery and read the menu's first line. Go through 3.9 to 3.13 from 80% down, then again from 5% up.

| # | Check | Expected |
|---|---|---|
| 3.9 | 80% | `80% · Discharging · Awake` |
| 3.10 | 40% | `40% · Discharging · Drowsy` |
| 3.11 | 25% | `25% · Discharging · Yawning` |
| 3.12 | 15% | `15% · Discharging · Nodding off` |
| 3.13 | 5% | `5% · Discharging · Asleep` |
| 3.14 | 5%, then Charging | `5% · Charging · Waking`, then `5% · Charging · Awake` about 3 s later. |
| 3.15 | No battery | `No battery detected` |
| 3.16 | 5%, then Real | The real battery's line, as if it had been tracked all along: not stuck at Asleep, and no wake-up for a charger plugged in during the simulation. |

### The Dock's position, size and auto-hide

With the grant and the cat showing, change these in System Settings ▸ Desktop & Dock and keep the pointer away from the Dock unless a row says otherwise.

| # | Check | Expected |
|---|---|---|
| 5.1 | With a bottom Dock on the main display, choose Debug ▸ Log Dock geometry. | `orientation: …bottom`, `hidden: false`. `iconFrames` has one entry per Dock item, with no separators. `screenFrame` is the main display's frame. |
| 5.2 | Move the Dock to the left, then the right (Position on screen), and log again each time. | `orientation` reads `left`, then `right`. `perch` sits above the topmost icon, facing `right` on a left Dock and `left` on a right Dock. |
| 7.1 | Set Position on screen to Left, then Right, then Bottom. Then rest the pointer on the Dock's first icon and set Position on screen to Left again, from the Dock's own menu (Control-click the separator ▸ Position on Screen). | Within 1 s of each change, the log shows `Overlay: shown` and the cat is at the new perch: above the topmost icon on a side Dock, on the top edge inside the last icon on a bottom Dock. With the pointer on the Dock it isn't left faded at the old perch. |
| 8.9 | Move the Dock to the left, then the right, at 5%. | On a left Dock the cat sits above the top icon and faces right (tail on the left). On a right Dock it faces left. The "z"s read as the letter Z on both, never mirrored. The veil follows the Dock, and its edge is within 1 point of the Dock's outline all round, as in 8.5. If the edge is further off, record by how many points and on which side; the row fails. |
| 11.5 | With a left Dock, choose Charging, wait for `Awake`, then 5%. Repeat with a right Dock. | `The whole Dock nods off` is logged. The wave runs from the top icon down, and the "z"s drift right, into the screen; on a right Dock they drift left. As each icon darkens, the dark square covers its rounded square and nothing more, as in 11.1. |
| 7.2 | Drag the Size slider to a small and then a middle size, and add or remove a Dock item. Then make the Dock larger by dragging its separator. | After the slider and item changes, the cat follows the Dock's new top edge and last icon within 1 s. While you drag the separator to enlarge the Dock, the cat stays faded, because a larger Dock looks like magnification. It moves to the new perch within 1 s of the pointer leaving the Dock. |
| 7.4 | Turn on "Automatically hide and show the Dock" and move the pointer away. Then turn it off. | Within 1 s of the Dock hiding, the cat is hidden and the log shows `Overlay: hidden`. If it shows while the Dock is revealed, it hides again within 1 s of the Dock hiding. With auto-hide off, the cat returns within 1 s. |
| 5.4 | With auto-hide on and the Dock hidden, choose Debug ▸ Log Dock geometry. | `hidden: true`. The frame lies partly or fully below (or beside) its display. |
| 11.6 | With auto-hide on and the Dock hidden, choose Charging, wait for `Awake`, then 5%. Turn auto-hide off, then choose 15% and 5%. | The log shows `… would nod off, but the overlay isn't showing`, and no wave plays. The cat appears asleep once the Dock shows. Choosing 15% and 5% with the Dock shown plays nothing until the next charge. |

### Hover and magnification

| # | Check | Expected |
|---|---|---|
| 8.11 | At 80% with a bottom Dock and Magnification off, rest the pointer on the last icon (the Trash) until its label appears, then on the cat itself, then on another icon. | The cat fades out within about 0.2 s, so the label is readable and the perch looks as it does with no cat. Moving the pointer to another icon fades the cat back in. The log shows `Overlay: fadedOut` then `Overlay: shown`. At 5% the veil fades with it. |
| 7.5b | With Magnification off, hover over the icons other than the last. | The cat never fades. The log may show `Frame checks started`, but no `Overlay: fadedOut` line. |
| 9.8 | At 5%, rest the pointer on the Trash (the cat fades), run `sample DrowsyDock 3`, then move the pointer away and run it again. | While faded, the sample shows no drawing: no `drawFrame`, `displayLinkFired` or `SKCRenderer` frames. After the pointer leaves, the snore loop resumes and the second sample shows them. |
| 7.5 | At 5%, turn on Magnification at its largest size, hover over the icons, then move the pointer up and away. | The cat and the veil fade out while the Dock is magnified, and fade back in within 1 s of the Dock shrinking back, at the same perch. |
| 8.12 | At 5%, with Magnification on, hover over the icons. | The cat and the veil fade out together and fade back in within 1 s of the Dock settling. |
| 7.5a | With Magnification on, magnify the icons, then move the pointer straight up just above the icons (still within about 100 points of the Dock) so the Dock shrinks back while the pointer stays near it. | The cat fades back in within 1 s, from the once-a-second frame check, without the pointer leaving the area. |

### A relaunched Dock

| # | Check | Expected |
|---|---|---|
| 7.8 | Run `killall Dock`. | The Dock relaunches, and the log shows `The Dock relaunched` every time. `The Dock list was destroyed` may appear as well. The cat returns once the Dock's icons are back, within 1 s of them appearing. The tracker retries after 0.25, 0.5, 1, 2 and 4 s, so a Dock still missing after 7.75 s leaves the cat hidden until the next display, Space or Dock preference change. |
| 7.8a | After 7.8, without relaunching DrowsyDock, drag an app into the Dock, then remove it. | The cat follows the new last icon within 1 s each time. The log shows `Observing the Dock list for:` again after the relaunch, which proves the observer was re-installed on the new Dock. |
| 7.8b | Launch an app that isn't kept in the Dock, such as Calculator, wait for its icon to appear, then quit it. | The cat moves to the new last icon within 1 s, and back when the icon goes. The log shows no `The Dock list was destroyed` line and no new `Observing the Dock list for:` line, so an icon's removal isn't mistaken for the list's. |

### The perch and the veil up close

Zoom into screenshots of the Dock's right end with a bottom Dock (Cmd-Shift-4, then Preview).

| # | Check | Expected |
|---|---|---|
| 5.5 | At 80%, choose Debug ▸ Log Dock geometry and compare `perch` with the screen. | A 64 × 80-point frame whose right edge is the last icon's right edge and whose bottom edge is the top edge of the Dock's drawn background. |
| 6.1 | With the grant and a bottom Dock, launch the app. | The cat sits on the Dock's top edge above the last icon (usually the Trash), its paws on the edge. The log shows `Overlay: shown(…)`. |
| 8.15 | At 80%, zoom into a screenshot of the cat and the Dock below it. | The cat's paws rest on the Dock's outline, with no gap between them (ADR 0013). |
| 8.5 | At 5%, zoom into a screenshot of the Dock's right end. | The whole Dock is dimmed by a dark veil, and every icon stays recognisable. The veil's edge lies on the Dock's own outline all round, rounded ends included, within 1 point: no dark band above the Dock's top edge and no undimmed strip along its bottom edge (ADR 0013). |

### Idle CPU and idle samples

The CPU rows use the command under "Before a merge". Don't touch the Mac during the minute it runs.

| # | Check | Expected |
|---|---|---|
| 7.9 | Choose Debug ▸ Simulate battery ▸ 80% (the awake cat), let the app settle and measure idle CPU. | The average is at most 1.0%. Most samples read 0.0, with an occasional single sample of about 3% when the cat blinks. |
| 9.6 | Measure idle CPU at 80% again on another occasion, such as after the other rows. | The average is at most 1.0%, as in 7.9. If you opened the menu or touched the Dock during the run, run it again. |
| 9.7 | Choose 15%, let it settle (the nod-off takes 2.2 s) and measure. Then do the same at 5%; the crossfade and the crowd wave there run for up to 4 s at 30 fps. | Each average is at most 3.0% (exception E1 in CONSTRAINTS.md records the last overage). Record each value here. To lower the average, lower `MascotScene.loopFramesPerSecond` (12, ADR 0017). Each frame per second costs about 0.15%, and the rate must divide the display's refresh rate. |
| 3.7 | On battery at 80%, with the pointer away from the Dock for 10 s, run `sample DrowsyDock 5`. | No timer polls the battery: no `__CFRUNLOOP_IS_CALLING_OUT_TO_A_TIMER_CALLBACK_FUNCTION__` frames, and the main thread waits in `mach_msg`. |
| 7.6 | Read the sample from 3.7. Then rest the pointer on the Dock. | No timer fires, and the log's last frame-check line is `Frame checks stopped`. With the pointer on the Dock: `Frame checks started`. |
| 8.13 | Read the sample from 3.7. Then choose 5%, wait for the snore loop, choose 80%, wait 10 s with the pointer away and sample again. (At 15% and 5% the loops draw at 12 fps on purpose.) | Both samples show no drawing: no `drawFrame`, `displayLinkFired` or `SKCRenderer` frames, and the main thread waits in `mach_msg`. The second covers the loop's ease-out, the crossfade, the veil's fade and the canvas pausing, one after another. |

### Real charger and Low Power Mode

The app's side of these (the lines, the 3 s waking clock, a re-plug, a full battery) is in `AppCoordinatorTests`; these rows check that macOS's own notifications arrive. Watch the log as described above.

| # | Check | Expected |
|---|---|---|
| 3.2 | Plug in the charger while watching the log. | Within 2 s: `Changed: … · Charging · Waking (real)`, or `… · Plugged in · Waking (real)` if macOS holds the charge. About 3 s later the same line with `Awake`. |
| 3.2a | With the battery full or held by Optimized Battery Charging, unplug, then plug in. | Within 2 s: `Changed: … · Plugged in · Waking (real)`. About 3 s later: `Changed: … · Plugged in · Awake (real)`. |
| 3.5 | Turn Low Power Mode on in System Settings ▸ Battery, then off. | The menu line gains ` · Low Power`, then loses it. A `Changed:` line is logged each time. |
| 3.6 | Keep the menu open while plugging in. | The line updates while the menu stays open. |

### A Mac with no battery, sleep and wake

| # | Check | Expected |
|---|---|---|
| 3.8 | On a Mac with no battery (Mac mini, iMac, Mac Studio), open the menu. | The first line reads `No battery detected`. |
| 3.8a | Sleep the Mac, wake it, then unplug. (This overlaps slice 15.) | The unplug is still logged within 2 s, so the IOKit notification survives sleep. |
| 15.1 | With the grant and the cat showing, on battery, sleep the Mac (Apple menu ▸ Sleep), wait a minute, then wake it while watching the log and the Dock. | `The Mac woke from sleep` within about 1 s of waking. The cat shows the pose for the battery's level at once, with no transition and no wave. A `Changed:` line follows only if the menu line changed. |
| 15.2 | On battery, sleep the Mac, plug in the charger while it sleeps, then wake it. | `The Mac woke from sleep`, and the line ends `Charging · Awake (real)` or `Plugged in · Awake (real)`. If no `Waking` line came before it, the resync ran first and the cat is awake without the wake-up. If IOKit's power notification arrived first, a `Waking` line comes first and the resync cuts the wake-up short within about 1 s (15.9 tests the app's side of this). Note which order you saw. |

### An Intel Mac

| # | Check | Expected |
|---|---|---|
| 1.4 | On an Intel Mac, launch the same bundle. | It starts. The bundle is universal (`lipo -archs` lists `x86_64 arm64`). |

### The Accessibility grant dialogs

Start without the grant: `tccutil reset Accessibility app.drowsydock.DrowsyDock`, then launch the app. After each rebuild, make sure the grant belongs to the build you are running: an ad-hoc signed build is a new app to macOS, and an old DrowsyDock entry in System Settings ▸ Privacy & Security ▸ Accessibility can show as on while the new build is untrusted. If the menu keeps saying `Grant Accessibility…`, remove the entry with − and grant again. Each ad-hoc signature is new, so macOS keeps the grant with the old build; a stable dev certificate avoids this (`docs/dev-signing.md`, kept locally and not in git, has the steps). `AppCoordinator` re-checks the grant when macOS posts the undocumented `com.apple.accessibility.api` distributed notification (at once and again 1 s later) and each time the menu opens; `AppCoordinatorTests` covers the menu re-check.

| # | Check | Expected |
|---|---|---|
| 4.1 | Without the grant, open the menu. | Below the battery line: `Grant Accessibility…`. No overlay is drawn anywhere. The log shows `Accessibility granted: false`. |
| 4.2 | Choose `Grant Accessibility…`. | macOS shows its "would like to control this computer" alert, and System Settings opens at Privacy & Security ▸ Accessibility with DrowsyDock in the list. |
| 4.3 | Turn DrowsyDock on in that list, then open the menu again. Don't relaunch. | The item reads `Accessibility: Granted`, and the log shows `Accessibility granted: true`. Within 1 s the cat appears on the Dock, and the log shows `Observing the Dock list for:`. |
| 4.4 | Turn DrowsyDock off in the list, then open the menu again. | The item is back to `Grant Accessibility…`, and the overlay disappears. |
| 4.5 | Turn DrowsyDock on in the list and don't open the menu. Watch the log and the Dock. Then turn it off, again without opening the menu. | Within about 1 s of turning it on, the log shows `Accessibility granted: true` and the overlay appears on the Dock. Within about 1 s of turning it off, `Accessibility granted: false` and the overlay disappears. If neither happens until the menu opens, macOS didn't post `com.apple.accessibility.api`; note that here. The menu still catches the change. |

### Second displays and display changes

| # | Check | Expected |
|---|---|---|
| 5.3 | With a second display, move the Dock to it (move the pointer to that display's bottom edge and wait), then log. | `screenFrame` is the second display's frame. On a display arranged above or to the left of the main one, the frame has a y above the main display's height or a negative x. |
| 5.3a | With the Dock on a second display arranged to the right of the main one, set Position on screen to Left and log, then Right and log. Repeat with a display arranged to the left of the main one. | `orientation` reads `left` and then `right` on every display, never the opposite. `perch` faces `right` on a left Dock and `left` on a right Dock. |
| 5.4a | Arrange two displays vertically (one above the other), put the Dock at the bottom of the upper display, turn on auto-hide and let the Dock hide. Log, and look at the top of the lower display. | `hidden: true`, and no cat anywhere, including at the top of the lower display. The pure logic would call a hidden frame that lands on the lower display visible. If the log shows that (`hidden: false` with the frame on the lower display), file it, so a unit test can pin the fix. |
| 7.3 | With two displays, move the Dock to the other display (pointer at its bottom edge). | The cat moves to that display within 1 s. |
| 7.10 | Change the main display's resolution or scaled size (System Settings ▸ Displays). | Within 1 s of the change the cat is back at the Dock's perch. This change moves `primary.maxY`, which every Accessibility-to-AppKit conversion uses. |
| 7.11 | With two displays, drag one to a new position in Displays ▸ Arrange. | Within 1 s the cat is back at the perch on the display holding the Dock. |
| 7.12 | Unplug the display that holds the Dock. | The Dock moves to the remaining display, and within 1 s of it settling the cat is at its perch there. |

### Spaces and full screen

`OverlayWindowTests` checks the window's Space properties; these rows check the behaviour on screen.

| # | Check | Expected |
|---|---|---|
| 6.4 | Switch between Spaces (Ctrl-Left/Right arrow) with the cat showing. | The cat stays on the Dock in every Space and doesn't slide with the Space animation. |
| 6.5 | Make an app full screen (green button), then move the pointer to the bottom edge to reveal the Dock. | The cat never covers the full-screen app while the Dock is hidden. Slice 7's checks cover hiding and re-showing. |
| 7.7 | Make an app full screen, then leave it again. | In the full-screen Space the cat is hidden while the Dock is hidden. It returns within 1 s of leaving full screen. Switching between ordinary Spaces leaves it in place. |

### A frozen Dock

| # | Check | Expected |
|---|---|---|
| 7.13 | Freeze the Dock with `kill -STOP $(pgrep -x Dock)`, move the pointer onto the Dock area, then move it to the menu bar and open DrowsyDock's menu. Then run `kill -CONT $(pgrep -x Dock)`. | The menu opens after at most about 0.5 s, not 6 s or more. Each read of a frozen Dock waits for one 0.5 s timeout. About 0.5 s after the pointer leaves the Dock area, the log shows `Dock geometry unavailable: accessibility(… code: -25204)` (cannot complete), once, with no `Can't observe the Dock list` line before it. The frame checks that run while the pointer is on the Dock log nothing. After `kill -CONT` the cat is back within 1 s of the next event. |
| 7.14 | With the grant and the overlay showing, freeze the Dock with `kill -STOP $(pgrep -x Dock)`. Keep the pointer away from the Dock and switch Spaces three times (Ctrl-Left/Right arrow). Then run `kill -CONT $(pgrep -x Dock)` and switch once more. | One `Dock geometry unavailable: accessibility(… code: -25204)` line for the first switch, none for the next two (`RepeatedFailureFilter` in `DockTracker`). After `kill -CONT` the overlay returns, and a later failure would log again. |

### A notarized release

The owner's first real release checks spec success criterion 9, which no agent or CI run can: they run only `scripts/release.sh --dry-run`, which skips every step that needs Apple's servers, the keychain or a Developer ID. `docs/release.md` has the setup and the commands. The row stays open until that first notarized run.

| # | Check | Expected |
|---|---|---|
| 18.1 | With the Developer ID certificate and the `drowsydock-notary` profile set up, run `scripts/release.sh` with `DEVELOPER_ID` and `NOTARY_PROFILE` on a clean checkout tagged `v<version>`. Publish with `gh release create`, then download the zip from the release page on a Mac that has never run DrowsyDock, unzip it and open the app. | `notarytool` reports `status: Accepted`, the staple succeeds, and the run ends with `dist/DrowsyDock-<version>.zip` and its `.sha256`; `shasum -a 256 -c` passes in `dist/`. On the other Mac, `spctl --assess --type execute -v DrowsyDock.app` reports `accepted` and `source=Notarized Developer ID`, and the app opens after macOS's usual question about an app downloaded from the internet, with no warning about an unidentified developer. If Apple's tools behaved differently from `docs/release.md`, note it here. |

### Settings

The rules behind the window are automated (12.4 to 12.8); these rows check the window itself.

| # | Check | Expected |
|---|---|---|
| 12.1 | With another app in front, open DrowsyDock's menu and choose `Settings…`. Close the window, then press Cmd-, with the menu open. | The Settings window opens in front of the other app both times, with Battery levels at 50, 30, 20 and 10% on a fresh install, and both On the Dock switches on. |
| 12.2 | Step Yawning below up until it reaches Drowsy below, then step it back down by one. | While the values aren't strictly descending, "Each value must be lower than the one above it." shows in red and Save is greyed out. Stepping back enables Save; nothing changes on the Dock until you click it. |
| 12.3 | Change a level and click Save, turn off both switches, then quit DrowsyDock and open it again. Open Settings, click Reset to Defaults and turn both switches back on. | After the relaunch the window shows the saved level and both switches off, no cat is on the Dock, and the menu line uses the saved level. Reset brings back 50, 30, 20 and 10% at once and the cat returns. A `Settings changed:` line is logged for each change, with no times or other personal data. |

### Quiet hours

| # | Check | Expected |
|---|---|---|
| 13.1 | In Settings, turn Quiet hours on and set From to one minute from now and Until to a few minutes later. Pick 5% and watch the cat as From passes, then as Until passes. Then set From and Until to the same time. | The pickers are greyed out while the switch is off. As From passes, `Quiet hours began: the cat holds still` is logged and the snore stops in the asleep pose, "z"s and bubble shown still. Picking 25% then cuts to the yawning pose with no yawn. As Until passes, `Quiet hours ended` is logged and the snore resumes. With the same start and end, no quiet hours begin. |
| 13.1a | With quiet hours on from 22:00 to 07:00, pick 5% at a time of day outside them. In System Settings ▸ General ▸ Date & Time, turn off "Set time zone automatically" and pick a city where it is now between 22:00 and 07:00. Then pick your own city again. | `Quiet hours began: the cat holds still` is logged and the snore stops at once, not at the next start or end. Going back logs `Quiet hours ended` and the snore resumes. This is the only check that macOS posts the time-zone notification to DrowsyDock; `AppCoordinatorTests` posts it itself. |

### Launch at login

`LaunchAtLogin` only reads and changes `SMAppService.mainApp`; macOS keeps the setting, so these rows need a real login. Remove the login item afterwards if you don't want it (turn the switch off, or System Settings ▸ General ▸ Login Items).

| # | Check | Expected |
|---|---|---|
| 14.1 | Run DrowsyDock from `build/` and open Settings. Then copy it to `/Applications`, quit it, open the copy and open Settings again. | From `build/`, the Login section says "Move DrowsyDock to your Applications folder first, so macOS can find it at login." From `/Applications`, it doesn't. |
| 14.2 | In the copy in `/Applications`, turn on Open DrowsyDock at login, then log out and back in. | The switch stays on (or shows "macOS needs your approval…" with an Open Login Items Settings… button, which opens System Settings ▸ General ▸ Login Items; allow DrowsyDock there, come back, and the note goes). `Launch at login turned on` is logged. After logging back in, DrowsyDock is in the menu bar without being opened by hand. |
| 14.3 | Turn the switch off, then log out and back in. In System Settings ▸ General ▸ Login Items, remove DrowsyDock while the Settings window is open, then click the window. | `Launch at login turned off` is logged and DrowsyDock doesn't open at login. After the removal in System Settings, the switch shows off as soon as the window is clicked. A failure logs `Launch at login couldn't be turned …` with only an error domain and code. |

### The eye

| # | Check | Expected |
|---|---|---|
| 8.14 | Look at the cat on a Retina display and, if you have one, on a non-Retina display. | Outlines are smooth on both, with no blurry or jagged edges. |
| 3.17 | With the grant and the cat showing, open the menu, go to Debug ▸ Simulate battery, move up and down through the levels, then pick 5%. Open it again and pick 80%. | The submenus open and the highlight follows the pointer as in other menu-bar menus. The menu closes with its usual fade, and the cat starts its transition (10.4, 10.11) as the menu disappears. A harness that drove this same SwiftUI menu measured AppKit's own work when the menu closes at 34 to 58 ms of main-thread time whether or not the app did anything. DrowsyDock's part was under 10 ms on the first pick and under 1.5 ms after that, and it runs after menu tracking has ended. If the menu stutters anyway, repeat the picks while `sample DrowsyDock 10 1 -file menu.txt` runs and attach `menu.txt`. |
| E.1 | Choose each Simulate battery level and Charging once, and look at the cat on the Dock for a few seconds each. | Each pose and its ambient behaviour look like the snapshots under `Packages/DrowsyDockKit/Tests/DrowsyDockTests/Snapshots/`, and nothing looks broken: no clipped ears, no stray shapes, the veil over the Dock. Once, after Charging then 5%, watch the wave: each dark square sits on its icon's artwork with no taller box above or below it (11.1; the snapshot draws its own fixture icons, so only the real Dock shows the fit). |

That is 80 rows. Not runnable yet:

| # | Check | Status |
|---|---|---|
| 3.8b | Release an `IOKitPowerSource.Subscription` while plugging in or out, then check for no crash, no `Changed:` line after the release, and 0 leaks. | Placeholder until a slice first releases an `IOKitPowerSource.Subscription`. The wake resync (slice 15) re-reads the battery and keeps its subscription, on the premise that the IOKit notification survives sleep, which 3.8a checks. If 3.8a fails, that decision has to be reopened. Nothing releases a subscription yet, so the row can't run. |

## Automated rows

"Tests" are XCTest methods in `Tests/DrowsyDockTests`, `Tests/DockOverlayKitTests` and `Tests/DrowsyDockCoreTests`, all under `Packages/DrowsyDockKit/`. Snapshot references live under `Packages/DrowsyDockKit/Tests/DrowsyDockTests/Snapshots/`; `RECORD_SNAPSHOTS=1 swift test --package-path Packages/DrowsyDockKit` rewrites them (ADR 0016).

| # | Check | Tests |
|---|---|---|
| 3.1 | On battery, open the menu | `AppCoordinatorTests.testTheRealBatterysChangesAndLowPowerModeReachTheLine` |
| 3.2b | Plug in, unplug and plug in again, all within 3 s | `AppCoordinatorTests.testWakingEndsThreeSecondsAfterTheLastPlugIn` |
| 3.3 | Unplug the charger while watching the log | `AppCoordinatorTests.testUnpluggingShowsTheDischargingState` |
| 3.4 | Leave the charger in until the battery is full or macOS holds the charge | `AppCoordinatorTests.testAFullBatteryOnACPowerSettlesOnPluggedInAwake` |
| 3.9 | Simulate battery ▸ 80%: `80% · Discharging · Awake` | `AppCoordinatorTests.testEachSimulatedLevelShowsItsStateInEitherOrder` |
| 3.10 | Simulate battery ▸ 40%: `40% · Discharging · Drowsy` | `AppCoordinatorTests.testEachSimulatedLevelShowsItsStateInEitherOrder` |
| 3.11 | Simulate battery ▸ 25%: `25% · Discharging · Yawning` | `AppCoordinatorTests.testEachSimulatedLevelShowsItsStateInEitherOrder` |
| 3.12 | Simulate battery ▸ 15%: `15% · Discharging · Nodding off` | `AppCoordinatorTests.testEachSimulatedLevelShowsItsStateInEitherOrder` |
| 3.13 | Simulate battery ▸ 5%: `5% · Discharging · Asleep` | `AppCoordinatorTests.testEachSimulatedLevelShowsItsStateInEitherOrder` |
| 3.14 | Simulate battery ▸ 5%, then Charging: `5% · Charging · Waking`, then `5% · Charging · Awake` about 3 s later | `AppCoordinatorTests.testChargingShowsWakingThenAwakeThreeSecondsLater` |
| 3.15 | Simulate battery ▸ No battery: `No battery detected` | `AppCoordinatorTests.testNoBatteryShowsNoBatteryDetected` |
| 3.16 | Simulate battery ▸ 5%, then Real: The real battery's line, as if it had been tracked all along (not stuck at Asleep, and no wake-up for a charger plugged in during the simulation) | `AppCoordinatorTests.testRealAfterASimulationShowsTheRealBatteryAgain`, `BatterySessionTests.testReturningToRealKeepsTheRealBatterysHistory`, `BatterySessionTests.testPluggingInWhileSimulatingSettlesTheRealBatteryWithoutAWakeUp` |
| 5.1 | With a bottom Dock on the main display, choose Debug ▸ Log Dock geometry | `DockGeometryTests` |
| 5.2 | Move the Dock to the left, then the right (System Settings ▸ Desktop & Dock ▸ Position on screen), and log again each time | `DockGeometryTests` (left and right perches) |
| 5.4 | Turn on "Automatically hide and show the Dock", move the pointer away so the Dock hides, then log from the menu | `DockGeometryTests` (hidden frames) |
| 5.5 | With the Dock visible, compare `perch` with the screen | `DockGeometryTests.testOnABottomDockThePerchSitsOnTheTopEdgeInsideTheLastIcon`, `PoseSnapshotTests.testAwakeOnABottomDockThereIsNoVeil` |
| 6.1 | With the grant and a bottom Dock, launch the app | `AppCoordinatorTests.testTheCatShowsAtThePerchTheTrackerReports`, `OverlayWindowTests.testItSitsOneLevelAboveTheDock` |
| 6.2 | Click the Dock icon under the cat, then drag a file onto it | `OverlayWindowTests.testItIgnoresTheMouse` |
| 6.3 | Click on the desktop and in other apps' windows where the cat overlaps them | `OverlayWindowTests.testItIgnoresTheMouse`, `OverlayWindowTests.testItCanNotBecomeKeyAndStaysOutOfTheWindowCycle` |
| 6.6 | Without the grant, launch the app | `DockTrackerTests.testTheOverlayStaysHiddenWithoutTheGrant` (the rule), `AppCoordinatorTests.testTheGrantReachesTheTrackerAndItsHiddenPresentationHidesTheCat` (the wiring) |
| 6.7 | With the cat showing, switch to another app and press Cmd-Opt-H (Hide Others) | `OverlayWindowTests.testHideOthersCanNotHideIt` |
| 7.1 | In System Settings ▸ Desktop & Dock, set Position on screen to Left, then Right, then Bottom | `DockTrackerTests.testAReadWhileHoveringThatFindsALeftDockShowsTheLeftPerch` |
| 7.2 | Drag the Size slider, and add or remove a Dock item | `DockTrackerTests` (frame checks, settled reads) |
| 7.4 | Turn on "Automatically hide and show the Dock" and move the pointer away | `DockTrackerTests.testAnAutoHiddenDockHidesTheOverlay` |
| 7.5 | Turn on Magnification, hover over the icons, then move the pointer up and away | `DockTrackerTests.testAMagnifiedDockFadesTheOverlayOutAtTheRestingPerch` |
| 7.5a | With Magnification on, magnify the icons, then move the pointer straight up just above the icons (still within about 100 points of the… | `DockTrackerTests.testTheOverlayFadesBackInWhenTheDockReturnsToRest` |
| 7.5b | Turn Magnification off and hover over the icons | `DockTrackerTests.testTheRestingDockIsNotMagnified` |
| 7.6 | Leave the pointer away from the Dock, then run `sample DrowsyDock 5` | `DockTrackerTests.testNoFrameChecksRunWhileThePointerIsAwayFromTheDock` |
| 8.1 | 80%: Awake: round dark eyes with a white highlight, ears up, head straight | `PoseSnapshotTests.testAwakeHasRoundOpenEyesUprightEarsAndAStraightHead` |
| 8.2 | 40%: Drowsy: the eyelids cover a bit under half of each eye, with a dark lash line along the lid's edge | `PoseSnapshotTests.testDrowsyLidsCoverUnderHalfOfEachEyeTheHeadLeansAndTheEarsFoldSlightly` |
| 8.3 | 25%: Yawning (between yawns): eyelids lower than at 40%, the head leans further and the ears fold more | `PoseSnapshotTests.testYawningLidsSitLowerTheHeadLeansFurtherAndTheEarsFoldMore` |
| 8.4 | 15%: Nodding off: the eyes are thin slits, the head leans further and the ears droop | `PoseSnapshotTests.testNoddingOffShowsSlitEyesDroopingEarsAndOneZ` |
| 8.5 | 5%: Asleep: eyes closed as curved lash lines, the head leans furthest, the ears droop fully, two "z"s (small and large) and a pale blue… | `PoseSnapshotTests.testAsleepShowsClosedEyesFullyDroopedEarsTwoZsAndASnoreBubble`, `PoseSnapshotTests.testAsleepOnABottomDockTheVeilCoversTheDockAndThePawsRestOnItsTopEdge`, `AppCoordinatorTests.testTheVeilShowsAtFivePercentAndGoesAtFifteen` |
| 8.6 | 5%, then 15%: The veil disappears; the cat shows the 15% pose | `AppCoordinatorTests.testTheVeilShowsAtFivePercentAndGoesAtFifteen`, `TransitionSnapshotTests.testLeavingTheSnoreForNoddingOffDroopsFromWhereTheHeadIs` |
| 8.7 | Charging: The cat ends in the awake pose, after the wake-up animation (10.5) | `TransitionSnapshotTests.testAsleepToWakingWakesUpAndEndsAwake` |
| 8.8 | No battery: The cat and the veil disappear | `AppCoordinatorTests.testNoBatteryHidesTheCatAndTheVeilUntilABatteryIsBack` |
| 8.9 | Move the Dock to the left, then the right, at 5% | `PoseSnapshotTests.testAsleepOnALeftDockTheCatFacesRightAndTheVeilFollowsTheDock`, `PoseSnapshotTests.testAsleepOnARightDockTheCatFacesLeftAndTheVeilFollowsTheDock` |
| 8.10 | With a left Dock, enlarge it (Size slider) until it fills the display's height | `DockGeometryTests.testOnATallSideDockThePerchStaysBelowTheMenuBar` |
| 8.11 | With a bottom Dock, rest the pointer on the last icon (the Trash) until its label appears, then on the cat itself | `AppCoordinatorTests.testHoveringThePerchFadesTheCatOutAndBack`, `DockTrackerTests.testThePointerOverTheIconUnderThePerchFadesTheOverlayOut` |
| 8.12 | At 5%, with Magnification on, hover over the icons | `AppCoordinatorTests.testAtFivePercentTheVeilFadesWithTheCat` |
| 8.13 | Leave the cat at 80%, 40% or 25% with the pointer away from the Dock for 10 s, then run `sample DrowsyDock 5` | `SceneHostViewTests.testAnIdlePoseDrawsOneFrameAndThenNothing`, `SceneHostViewTests.testLeavingTheSnoreForAwakeEndsWithEveryViewPaused` |
| 8.15 | With a bottom Dock, zoom into a screenshot of the cat and the Dock below it | `PoseSnapshotTests.testAsleepOnABottomDockTheVeilCoversTheDockAndThePawsRestOnItsTopEdge` |
| 9.1 | Simulate 80% and watch the cat for a minute | `AmbientSnapshotTests.testAnAwakeCatBlinksAfterAPauseAndIsStillOtherwise` |
| 9.2 | Simulate 40% and watch for a minute | `AmbientSnapshotTests.testADrowsyCatBlinksSlowly` |
| 9.3 | Simulate 25% and watch for two minutes | `AmbientSnapshotTests.testAYawningCatYawnsAndNods` |
| 9.4 | Simulate 15% | `AmbientSnapshotTests.testANoddingOffCatFloatsZsAndBobsItsHead` |
| 9.5 | Simulate 5% | `AmbientSnapshotTests.testAnAsleepCatSnores` |
| 9.7 | Choose 15%, close the menu, keep the pointer at least 130 points away from the Dock and wait about 10 s (the nod-off takes 2.2 s) | `SceneHostViewTests.testTheLoopsDrawTwelveFramesASecond` |
| 9.8 | At 5%, rest the pointer on the Trash (the cat fades), run `sample DrowsyDock 3`, then move the pointer away | `SceneHostViewTests.testAFadedOutCatDrawsNothingAndResumesWhenShown` |
| 9.9 | At 25%, switch Simulate battery to 80% in the middle of a yawn | `TransitionSnapshotTests.testAChangeInTheMiddleOfAnAmbientYawnStopsItAndCrossfades` |
| 10.1 | 80%, then 40%: A quick (0.6 s) crossfade: the lids sink, the head leans and the ears fold together | `TransitionSnapshotTests.testAwakeToDrowsyCrossfades`, `SceneHostViewTests.testATransitionDrawsThirtyFramesASecondUntilItEnds` |
| 10.2 | 40%, then 25%: The cat settles into the yawning pose and yawns: head back, mouth wide, eyes squeezed shut, then a nod and a jerk back up | `TransitionSnapshotTests.testDrowsyToYawningYawns` |
| 10.3 | 25%, then 15%: Nod-off: the head droops forward as the eyes fall shut, jerks back up with the eyes half open, and settles into the… | `TransitionSnapshotTests.testYawningToNoddingOffNodsOff` |
| 10.4 | 15%, then 5%: A crossfade into the asleep pose: eyes shut, the bubble and two "z"s fade in, and the veil fades in over the Dock | `TransitionSnapshotTests.testNoddingOffToAsleepCrossfades`, `AppCoordinatorTests.testTheVeilShowsAtFivePercentAndGoesAtFifteen` |
| 10.5 | 5%, then Charging: Wake-up: the eyes snap open, the bubble pops, the "z"s fade, the veil fades out, the cat stretches tall, three small… | `TransitionSnapshotTests.testAsleepToWakingWakesUpAndEndsAwake`, `AppCoordinatorTests.testChargingShowsWakingThenAwakeThreeSecondsLater` |
| 10.6 | 40%, then quickly 25%, 15% and 5% (within a second): The yawn plays to its end, then one crossfade straight to the asleep pose | `TransitionSnapshotTests.testChangesDuringAYawnWaitAndCollapseToTheLastOne` |
| 10.7 | 80%, then 5%, then hover the Trash in the middle of the crossfade: The cat fades out and comes back in the asleep pose, without… | `TransitionSnapshotTests.testHoveringDuringTheCrossfadeBringsTheCatBackAsleep` |
| 10.8 | With the Dock auto-hidden and off screen, choose 25%, then show the Dock: The cat appears in the yawning pose at once, without replaying… | `TransitionSnapshotTests.testAChangeWhileTheDockIsHiddenShowsTheNewPoseAtOnce` |
| 10.9 | Interrupt each transition by resting the pointer on the Trash as it starts: 40%, then 25% (yawn); 25%, then 15% (nod-off); 15%, then 5%… | `TransitionSnapshotTests.testHoveringAsEachTransitionStartsBringsTheCatBackInTheNewPose` |
| 10.10 | 40%, then 25%, then Charging within half a second (while the yawn plays) | `TransitionSnapshotTests.testChargingDuringTheYawnPlaysTheWakeUpAtOnce`, `TransitionSnapshotTests.testChargingDuringTheNodOffPlaysTheWakeUpAtOnce`, `TransitionSnapshotTests.testChargingMidTransitionShowsNoZOrBubbleThatWasntThere` |
| 10.11 | 5%, wait for the snore loop (a "z" rising, the bubble swelling and shrinking), then 80% | `TransitionSnapshotTests.testLeavingTheSnoreForAwakeEasesTheLoopOut`, `TransitionSnapshotTests.testLeavingTheFloatingZsForAwakeEasesTheLoopOut`, `TransitionSnapshotTests.testLeavingTheSnoreForNoddingOffDroopsFromWhereTheHeadIs`, `TransitionSnapshotTests.testLeavingTheSnoreForWakingPopsTheBubbleFromItsSize`, `TransitionSnapshotTests.testLeavingTheFloatingZsForWakingDoesNotJump`, `SceneHostViewTests.testLeavingTheSnoreForAwakeEndsWithEveryViewPaused` |
| 11.1 | 15%, then 5%: As the cat crossfades to sleep and the veil fades in, a wave runs left to right along the Dock: each icon darkens for 0.3… | `CrowdWaveSnapshotTests.testTheWaveRunsLeftToRightAlongABottomDock`, `AppCoordinatorTests.testFallingAsleepPlaysTheWave`, `SceneHostViewTests.testTheCanvasDrawsUntilTheWaveEndsThenPauses` |
| 11.2 | After 11.1: 15%, then 5% again: No wave and no new log line | `AppCoordinatorTests.testTheWavePlaysOncePerDischargeCycle` |
| 11.3 | After 11.2: Charging, wait for `Awake`, then 5%: The wave plays again, with one new log line | `AppCoordinatorTests.testTheWavePlaysOncePerDischargeCycle` |
| 11.4 | Charging, then 5%, then 5% again (pick it twice): One wave only | `AppCoordinatorTests.testPickingFivePercentTwicePlaysOneWave` |
| 11.5 | With a left Dock, Charging, then 5%: The wave runs from the top icon down, and the "z"s drift right, into the screen | `CrowdWaveSnapshotTests.testTheWaveRunsDownALeftDockAndTheZsDriftIntoTheScreen`, `CrowdWaveSnapshotTests.testOnARightDockTheZsDriftLeft` |
| 11.6 | Turn on Dock auto-hide and let the Dock hide | `AppCoordinatorTests.testFallingAsleepWhileTheDockIsHiddenUsesUpTheCycle` |
| 11.7 | Charging, then 5%, then hover the Trash in the middle of the wave: The wave stops at once and doesn't resume when the pointer leaves | `AppCoordinatorTests.testHoveringStopsTheWaveForGood` |
| 11.8 | Launch the app with the battery simulated or really below 10%: No wave at launch | `AppCoordinatorTests.testLaunchingAsleepPlaysNoWave` |
| 12.4 | Save new levels while discharging: the menu line and the cat change to the state the new levels give, at once, even when that is less sleepy | `AppCoordinatorTests.testNewThresholdsChangeTheStateAtOnceAndAreSaved`, `BatterySessionTests.testNewThresholdsRederiveTheShownState`, `DrowsinessTrackerTests.testThresholdChangeRederivesUpward` |
| 12.5 | Save new levels while a Simulate battery level is picked, then pick Real, another level, or sleep and wake the Mac: every one uses the new levels | `BatterySessionTests.testNewThresholdsReachTheRealBatteryWhileSimulating`, `BatterySessionTests.testNewThresholdsReachLaterSimulatedLevelsAndResyncs`, `BatterySessionTests.testNewThresholdsReachABatteryThatAppearsLater` |
| 12.6 | Turn Show the cat off at 5%, pick 15%, then turn it on: the cat and the veil go, stay away through the change, and the cat comes back in the 15% pose without a nod-off | `AppCoordinatorTests.testTurningTheCatOffHidesTheCatAndTheVeilUntilItIsTurnedOnAgain`, `AppCoordinatorTests.testAppStartsWithTheCatHiddenWhenItWasTurnedOff` |
| 12.7 | Turn the Dock nod-off switch off, then 15%, then 5%: no wave, the veil still fades in | `AppCoordinatorTests.testWithTheCrowdEffectOffFallingAsleepPlaysNoWave`, `CrowdEffectRuleTests` |
| 12.8 | Quit and reopen the app: the saved levels and switches are back; values edited by hand with `defaults write` that are missing, of the wrong type or not descending load as the defaults | `AppCoordinatorTests.testTheAppStartsWithTheSavedThresholds`, `SettingsStoreTests`, `ThresholdsTests.testRejectsEqualOrReversedValuesInEveryAdjacentPair` |
| 13.2 | In quiet hours, pick 40%, then 25%, then 15%, then 5%: each pose shows at once with no transition, nothing plays between changes, the veil still shows, and no wave plays | `AppCoordinatorTests.testInQuietHoursChangesShowTheNewPoseAtOnceAndNothingPlays`, `AppCoordinatorTests.testOutsideQuietHoursTheCatBlinksAndYawns`, `AnimationDirectorTests.testQuietHoursShowEveryChangeAtOnce`, `AmbientScheduleTests.testInQuietHoursEveryStateHoldsItsPose`, `CrowdEffectRuleTests.testItNeverPlaysInQuietHours` |
| 13.3 | Leave the cat snoring at 5% as quiet hours start, and until they end: the snore stops at the start, leaving the whole asleep pose with its "z"s, and comes back at the end | `AppCoordinatorTests.testQuietHoursStopTheSnoreWhenTheyStartAndStartItAgainWhenTheyEnd`, `PoseSnapshotTests.testQuietHoursHoldTheWholeAsleepPoseOnceTheSnoreStops` |
| 13.3a | At 5%, hover the Trash so the cat fades out mid-snore, let quiet hours start, then move the pointer away: the cat comes back in the whole asleep pose, "z"s included, and holds still | `PoseSnapshotTests.testACatHiddenMidSnoreComesBackInQuietHoursInTheWholeAsleepPose` |
| 13.4 | Turn quiet hours on during them, then off: the cat holds still at once, then moves again | `AppCoordinatorTests.testTurningQuietHoursOnDuringThemHoldsTheCatAtOnce` |
| 13.5 | Sleep the Mac before quiet hours start and wake it during them: the cat holds still | `AppCoordinatorTests.testWakingFromSleepIntoQuietHoursHoldsTheCat` |
| 13.5a | While the Mac is awake, the clock moves into quiet hours under either notification, or the time zone changes into them: the cat holds still at once, not at the next start or end. The tests post the notifications themselves; manual row 13.1a checks that macOS sends the time-zone one | `AppCoordinatorTests.testAClockChangeUnderEitherNotificationAppliesQuietHoursAtOnce`, `AppCoordinatorTests.testATimeZoneChangeIntoQuietHoursHoldsTheCatAtOnce` |
| 13.6 | Quiet hours from 22:00 until 07:00: 22:00 is quiet, 07:00 isn't, the hours wrap past midnight, the same start and end mean none, and an end that daylight saving skips comes at the first minute after the gap | `QuietHoursTests`, `SettingsStoreTests.testSavedSettingsSurviveARelaunch` |
| 15.3 | Wake the Mac at another level than it slept at: The cat jumps to that level's pose without a transition, even when that is less sleepy | `AppCoordinatorTests.testWakingFromSleepJumpsToTheBatterysStateWithoutATransition`, `AppCoordinatorTests.testAChangeOnBatteryAnimatesTheCat`, `BatterySessionTests.testAResyncDerivesAfreshEvenWhenThatIsLessSleepy` |
| 15.4 | Wake the Mac below 10% after sleeping above it: The cat jumps to the asleep pose, the veil fades in as it always does (0.2 s), no wave plays, and none plays later in that discharge cycle | `AppCoordinatorTests.testWakingFromSleepIntoAsleepPlaysNoWaveAndUsesUpTheCycle`, `BatterySessionTests.testAResyncFromAwakeToAsleepGoesStraightToAsleep`, `CrowdEffectRuleTests.testAWakeResyncIntoAsleepDoesNotPlayIt` |
| 15.5 | Wake the Mac on AC power after sleeping on battery: `Awake`, without the wake-up | `AppCoordinatorTests.testWakingFromSleepOnACPowerShowsAwakeWithoutTheWakeUp`, `BatterySessionTests.testAResyncOntoACPowerIsAwakeWithoutAWakeUp` |
| 15.6 | Wake the Mac when it reads no battery: `No battery detected`, and the cat and the veil disappear | `AppCoordinatorTests.testWakingFromSleepWithNoBatteryHidesTheOverlay`, `BatterySessionTests.testAResyncWithNoBatteryLeavesNoTracker` |
| 15.7 | Sleep and wake the Mac with a Simulate battery level picked: The simulated line stays; Real then shows the battery as it woke | `BatterySessionTests.testAResyncWhileSimulatingChangesOnlyTheRealBattery` |
| 15.8 | Turn Low Power Mode on while the Mac sleeps, then wake it: The line gains ` · Low Power` | `AppCoordinatorTests.testWakingFromSleepRereadsLowPowerMode` |
| 15.9 | The app's half of 15.2: the plug-in arrives first (`Waking`), then the wake: The cat jumps to awake, the line reads `Awake`, and the 3 s clock changes nothing when it fires | `AppCoordinatorTests.testWakingFromSleepDuringTheWakeUpCutsItShort` |

### When every snapshot fails at once

`Packages/DrowsyDockKit/Tests/DrowsyDockTests/Snapshots/RECORDED_ON` names the Mac that drew the references. Another Apple GPU, or a macOS update that changes SpriteKit's antialiasing, can fail all of them together; each failure message names both environments. Look at the diff images under `Packages/DrowsyDockKit/.build/snapshot-failures/` first. Re-record with `RECORD_SNAPSHOTS=1 swift test --package-path Packages/DrowsyDockKit` only after a person has looked at the diffs and seen that nothing but antialiased edges moved (ADR 0016).

## Coverage-exempt files

These files import AppKit, SpriteKit, IOKit, SwiftUI or the Accessibility API, or sit in the app target, which the gate doesn't cover, so the coverage gate skips them (ADR 0002). Each is still checked:

| File | Checked by |
|---|---|
| `DrowsyDockApp`, `AppDelegate`, `DrowsyDockMain` | manual 1.1 to 1.3 |
| `MenuContent` | manual 3.1, 3.9 to 3.16, 3.17, 12.1 |
| `SettingsView` | `AppCoordinatorTests` for what each control applies (12.4 to 12.8); manual 12.1 to 12.3, 13.1, 14.1 to 14.3 |
| `LaunchAtLogin` | `LaunchAtLoginTests`: a failure is logged as its error's domain and code only; manual 14.1 to 14.3 |
| `MenuBarGlyph` | `MenuBarGlyphTests`: a template image, its size and VoiceOver label, and a snapshot of the mark |
| `AppCoordinator` | `AppCoordinatorTests`, and `AppLogTests` for the lines the checklist quotes; manual 4.1 to 4.5, 15.1, 15.2 |
| `BatteryMonitor` | `AppCoordinatorTests`; manual 3.0, 3.1, 3.9 to 3.16, 3.2, 3.5, 3.6, 15.1, 15.2 |
| `IOKitPowerSource` | manual 3.0, 3.1, 3.2, 3.2a, 3.5, 3.8, 3.8a |
| `MascotOverlay` | `AppCoordinatorTests`, `PoseSnapshotTests`, `CrowdWaveSnapshotTests`, `SceneHostViewTests` |
| `MascotScene` | `PoseSnapshotTests`, `TransitionSnapshotTests`, `AmbientSnapshotTests`, `SceneHostViewTests` |
| `DockCanvasScene`, `CrowdEffectNode` | `PoseSnapshotTests`, `CrowdWaveSnapshotTests`, `SceneHostViewTests` |
| `CatRenderer`, `CatRenderer+Animations`, `SKAction+Additions` | the snapshot tests; manual E.1 and 8.14 |
| `SceneHostView` | `SceneHostViewTests`; manual 3.7, 7.6, 8.13, 7.9, 9.6, 9.7 |
| `DockTracker+DockTracking` | `AppCoordinatorTests` (it lets them use a fake tracker) |
| `OverlayWindow` | `OverlayWindowTests`; manual 6.4, 6.5, 7.7 |
| `DockTracker`, `DockReader` | `DockTrackerTests` and `DockGeometryTests` for their decisions, `DockTrackerLogTests` for the lines the checklist quotes; manual 5.1 to 5.5, 7.1 to 7.8b, 8.11, 8.12, 7.13, 7.14 |
| `AccessibilityPermission` | manual 4.1 to 4.5 |
| `LogSubsystem` | `LogSubsystemTests`: the subsystem equals `CFBundleIdentifier` in `Resources/Info.plist` |
| `FadeRecorder` | A test helper, not app code: `OverlayWindowTests` and `AppCoordinatorTests` run through it |
