<div align="center">
  <img src="docs/readme/icon.svg" width="96" height="96" alt="DrowsyDock's app icon: a battery with cat ears, low on charge and asleep, on a dark-blue rounded square">
  <h1>DrowsyDock</h1>
  <p>A macOS menu-bar app with a cat that sits on your Dock and gets drowsier as the battery drains.<br>
  Below 50% it gets drowsy, and below 10% it falls asleep. Plug in the charger and it wakes up.</p>
  <p>
    <a href="https://github.com/nickatnight/drowsydock/actions/workflows/ci.yml"><img src="https://github.com/nickatnight/drowsydock/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI status"></a>
    <a href="https://codecov.io/gh/nickatnight/drowsydock"><img src="https://codecov.io/gh/nickatnight/drowsydock/graph/badge.svg?branch=main" alt="Coverage on Codecov"></a>
    <a href="LICENSE"><img src="https://img.shields.io/github/license/nickatnight/drowsydock" alt="Licence: MIT"></a>
    <a href="#requirements"><img src="https://img.shields.io/badge/macOS-14%2B-DE874A" alt="Platform: macOS 14 or later"></a>
  </p>
  <p><img src="docs/readme/banner.svg" width="900" alt="Animated illustration: DrowsyDock's apricot cat sits at the right end of a Dock, next to a battery gauge with marks at 10, 20, 30 and 50. The battery drains from 80% to 40%, 25%, 15% and 5%, and the cat goes from awake to drowsy, yawning, nodding off and asleep while the menu's status line follows. As the cat falls asleep, a grey veil covers the Dock and a wave runs along it: each icon dims and puffs a 'z'. Then a charger plugs in, the battery turns green, the cat wakes with a stretch and sparkles, and the battery charges back to 80%."></p>
</div>

**Status:** The cat, Dock tracking, the overlay and Settings work. The release script is ready, and signed, notarized downloads start once Emgee Labs LLC's Developer ID is set up. Until then you build it yourself, and builds are ad-hoc signed.

## Requirements

- macOS 14 or later
- Xcode with Swift 6. The checks pass on Xcode 27.2 (Swift 6.4.2), the version CI uses.
- gitleaks, for `scripts/check.sh` only (CI uses 8.30.1)

## Quick start

```sh
xcodebuild -project DrowsyDock.xcodeproj -scheme DrowsyDock -configuration Release \
  -derivedDataPath build/dd build    # universal, ad-hoc signed
open build/dd/Build/Products/Release/DrowsyDock.app
```

DrowsyDock has no Dock icon. It lives in the menu bar as a small battery with cat ears. The cat appears once the app has Accessibility access, below.

To quit, choose Quit DrowsyDock (⌘Q) from the menu, or run `pkill -x DrowsyDock`.

## Accessibility access

DrowsyDock reads the Dock's position and size through Accessibility, to put the cat on it. Without the grant it draws nothing, and the menu still shows the battery line.

1. Choose **Grant Accessibility…** from the menu. macOS shows its alert and opens System Settings ▸ Privacy & Security ▸ Accessibility with DrowsyDock in the list.
2. Turn DrowsyDock on, then open the menu again. You don't need to relaunch: the item reads **Accessibility: Granted** and the cat appears within a second.

Turning it off hides the cat again.

The Xcode project signs ad hoc, so each rebuild is a new app to macOS and needs a new grant. If the old DrowsyDock entry shows as on but the menu still says Grant Accessibility…, remove the entry with − and grant again.

## How it behaves

While the Mac runs on battery, the cat follows the percentage:

| Battery | Cat |
|---|---|
| 50% and above | Awake |
| 30 to 49% | Drowsy |
| 20 to 29% | Yawning |
| 10 to 19% | Nodding off |
| Below 10% | Asleep, and a veil dims the Dock |

- During one discharge the cat only gets sleepier. If the percentage goes back up, it stays as sleepy as it was.
- Plug in the charger and it wakes up with a stretch and a sparkle, then stays awake at any percentage while the Mac is on power. Unplug and it takes the state of the current percentage.
- The first time the cat falls asleep in a discharge, the whole Dock nods off: a wave runs along the Dock, and each icon dims for 0.3 s and puffs a "z". The wave takes at most 4 s. It plays once per discharge and can play again after the charger has been plugged in. It doesn't play when the app starts below 10%, when it is turned off in Settings, while the cat is turned off, or during quiet hours, and each of those uses up that discharge's wave.
- When the Mac wakes from sleep, the cat takes the state of the current percentage at once, with no animation, because the battery may have charged while the Mac slept. On power it is awake, without the wake-up. Waking below 10% plays no wave, and the wave doesn't play later in that discharge either.
- On a bottom Dock the cat sits on the last icon. On a left or right Dock it sits at the top end, facing into the screen. It hides while an auto-hidden Dock is off screen, and fades out while the Dock magnifies or the pointer is on the icon under it, so you can read that icon's label. Clicks go through it to the Dock.
- On a Mac without a battery there is no cat, and the menu says No battery detected.

## The menu

- The battery line, for example `63% · Discharging · Drowsy`, with `· Low Power` added while Low Power Mode is on.
- **Grant Accessibility…**, or **Accessibility: Granted** once it is.
- **Settings…** (⌘,): see below.
- **Debug ▸ Simulate battery**: Real, 80%, 40%, 25%, 15%, 5%, Charging or No battery, to see every state without draining the battery.
- **Debug ▸ Log Dock geometry**: writes the Dock's frames and the cat's perch to the log.
- **Quit DrowsyDock** (⌘Q).

## Settings

- **Battery levels**: the four percentages in the table above. Each must be lower than the one above it, and Save stays greyed out until they are. A saved change applies at once, even if that makes the cat less sleepy. **Reset to Defaults** puts back 50, 30, 20 and 10%.
- **Show the cat**: off hides the cat, the veil and the wave.
- **Nod off the whole Dock as the cat falls asleep**: the wave above.
- **Quiet hours**: from a start time until an end time each day, wrapping past midnight, the cat holds still. It changes pose without animating, doesn't blink, yawn or snore, and the Dock doesn't nod off. Off by default, set to 22:00 until 07:00.
- **Open DrowsyDock at login**: macOS keeps this one, in System Settings ▸ General ▸ Login Items. It works once DrowsyDock is in your Applications folder, and macOS may ask you to allow it there first.

## Your data

DrowsyDock keeps its settings in `~/Library/Preferences/app.drowsydock.DrowsyDock.plist`, through macOS's user defaults. It writes no other files in normal use. macOS keeps the Accessibility grant.

- It logs to the unified log under the subsystem `app.drowsydock.DrowsyDock`: the battery line when it changes, when the Mac wakes from sleep, the Accessibility grant, the Dock's frames, when the overlay shows or hides, when the wave plays, each settings change, when quiet hours begin and end, and errors. Reading it with `log stream` needs an administrator account.
- Launched with `--qa-log`, it also appends every log line to `~/Library/Logs/DrowsyDock/qa.log`. Only your account can read the file, and it starts over rather than grow past 1 MiB. Delete it whenever you like.

## Development

| Command | Runs |
|---|---|
| `swift build -Xswiftc -warnings-as-errors` | The build, with warnings as errors |
| `swift test` | Every test |
| `swift test --enable-code-coverage` | The tests, with coverage |
| `RECORD_SNAPSHOTS=1 swift test` | Rewrites the snapshot references, then fails on purpose |
| `swift format lint --strict --recursive Sources Tests` | The format lint. `swift format --in-place --recursive Sources Tests` fixes most findings. |
| `xcodebuild -project DrowsyDock.xcodeproj -scheme DrowsyDock -configuration Release -derivedDataPath build/dd build` | `build/dd/Build/Products/Release/DrowsyDock.app`, universal, signed ad hoc with the hardened runtime |
| `scripts/check.sh fast` | Compile, format lint, the live QA script's checks, the release script's syntax and full-path calls, the floor rules from CONSTRAINTS.md, the QA row mapping, the README's links, banner and icon, and the secret scan. Run it after every edit. |
| `scripts/check.sh task` | `fast`, then the tests with coverage, the changed-line coverage gate against `$CHECK_BASE` (default `main`), the app built and signed by `xcodebuild`, and the release dry run. Run it before every commit. |
| `scripts/release.sh --dry-run` | Archives the app into `build/release/DrowsyDock.xcarchive` ad hoc, checks its signature and writes `dist/DrowsyDock-<version>-dryrun.zip`, which is not for distribution. The real run, which signs with Developer ID and notarizes, is for the owner only ([docs/release.md](docs/release.md)). |
| `scripts/readme/banner.sh` | Rebuilds `docs/readme/` (this page's banner and icon) from the snapshot references, `Resources/AppIcon.svg` and the values it reads from the app's Swift sources |

To follow the log without an administrator account:

```sh
open build/dd/Build/Products/Release/DrowsyDock.app --args --qa-log && tail -F ~/Library/Logs/DrowsyDock/qa.log
```

The snapshot tests compare the cat against PNG references in `Tests/DrowsyDockTests/Snapshots/`. The references were recorded on Apple silicon, so the snapshot tests skip on Intel Macs, and `DROWSYDOCK_SKIP_SNAPSHOTS=1` skips them anywhere. A mismatch writes the actual image and a diff under `.build/snapshot-failures/`.

`scripts/qa-live.sh` checks the rows of `docs/manual-qa.md` that need the real app and the real Dock. It changes the Dock's preferences through System Events and restores them from `build/qa/dock-backup.plist` when it exits. Run it on your own Mac only. `--dry-run` prints every step and changes nothing, and `--restore` puts back the preferences of a run that was killed.

[CI](.github/workflows/ci.yml) runs `scripts/check.sh task` on every pull request to `main` and every push to `main`, on the `xcode-27` runner with Xcode 27.2 and gitleaks 8.30.1. It skips the snapshot tests (`DROWSYDOCK_SKIP_SNAPSHOTS=1`) and gates coverage against `origin/main`. When a run fails, it uploads `.build/snapshot-failures/`. When it passes, it uploads the gated files' coverage to [Codecov](https://codecov.io/gh/nickatnight/drowsydock). Codecov's statuses are informational, so coverage fails a run only through the changed-line gate in `scripts/check.sh`. A failed upload shows as a failed step, and the run stays green.

## Docs

- [CONSTRAINTS.md](CONSTRAINTS.md): the quality bar and what each check enforces
- [CLAUDE.md](CLAUDE.md): the layout, the commands and the engineering conventions
- [docs/manual-qa.md](docs/manual-qa.md): every QA row, the test or live scenario that covers it, and the manual checklist
- [docs/release.md](docs/release.md): how a release is signed, notarized and published

<p align="center"><sub>© 2026 <a href="https://emgeelabs.io">Emgee Labs LLC</a>. Free and open source.</sub></p>
