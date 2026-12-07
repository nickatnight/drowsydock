# drowsydock

DrowsyDock is a macOS menu-bar app (Swift 6, macOS 14+, Apple frameworks only). An original cat sits on the Dock and gets drowsier as the battery drains. It is drawn in a click-through overlay window that follows the Dock through the Accessibility API.

Read [CONSTRAINTS.md](CONSTRAINTS.md) before writing code. Never weaken it to make a change pass.

## Layout

| Path | Contents |
|---|---|
| `Packages/DrowsyDockKit/` | The Swift package `DrowsyDockKit` (ADR 0038): `Package.swift`, `Sources/` and `Tests/`. Its library product is `DrowsyDock`, not `DrowsyDockKit`, and each module is named after its folder in `Sources/`. |
| `Packages/DrowsyDockKit/Sources/DrowsyDockCore/` | Pure logic and value types, all unit-tested. No AppKit, SpriteKit, IOKit or AX imports. |
| `Packages/DrowsyDockKit/Sources/DockOverlayKit/` | Dock geometry (AX), the overlay window, the Accessibility permission, and `MirroredLogger`. Other Dock apps will reuse it, so it knows nothing about batteries or the cat. |
| `Packages/DrowsyDockKit/Sources/DrowsyDock/` | The app's code, built as a library that `App/` starts. It holds the SwiftUI menu bar and settings, the IOKit adapter, the SpriteKit scene and the wiring. |
| `App/`, `DrowsyDock.xcodeproj` | The Xcode app target (ADR 0034): the `@main` that starts `DrowsyDockApp`, and `Assets.xcassets` with the app icon. `App/` is a synchronized folder, so Xcode picks up a file added there without any change to `project.pbxproj`. Every file in `App/` ships in the app, git-ignored ones too. Xcode compiles a Swift file into the binary and copies any other file into the app. `release.sh` stops if `App/` or `Packages/DrowsyDockKit/Sources/` holds a git-ignored file other than `.DS_Store`, and refuses an app that holds any file beyond the six files it expects. |
| `Packages/DrowsyDockKit/Sources/DockOverlayKitTestSupport/` | `FadeRecorder`, which both overlay test targets share (ADR 0019). No product depends on it. |
| `Resources/` | `Info.plist` and `AppIcon.svg`, the icon source. |
| `Packages/DrowsyDockKit/Tests/` | One XCTest target per library, plus `DrowsyDockTests` for the app (snapshot references in `Snapshots/`). |
| `scripts/` | `check.sh` and `release.sh`, plus `verify-signature.sh`, the signature checks both of them run. None of these go into the app bundle. |
| `docs/manual-qa.md` | Every QA row: the manual checklist, and the tests that cover each automated row. |
| `docs/release.md` | The owner's release guide: the membership upgrade, the Developer ID certificate, the notary profile, the release steps. |
| `docs/adr/` | Decision records. They exist only on the owner's machine: git ignores `docs/` except `manual-qa.md`, `release.md` and `readme/`. |

### Things that are easy to miss

- **Logging.** Every log line goes through `MirroredLogger`, the only file allowed to import `os`. Every message is public, so never log user data.
- **Xcode scheme.** SwiftPM makes its own scheme named `DrowsyDock`, which builds only the library. The shared scheme file `DrowsyDock.xcodeproj/xcshareddata/xcschemes/DrowsyDock.xcscheme` makes `-scheme DrowsyDock` build the app, not the library, so keep that file. The app target's module is named `DrowsyDockMain` so that it doesn't clash with the library's module, `DrowsyDock`.
- **Icon.** `Resources/AppIcon.svg` is the source. Nothing regenerates or checks the app icon's PNGs, the README's copy or the menu-bar glyph, so after changing the SVG, update all three by hand:
  1. Render the app icon's PNGs: `for n in 16 32 64 128 256 512 1024; do sips -s format png -z $n $n Resources/AppIcon.svg --out App/Assets.xcassets/AppIcon.appiconset/icon_$n.png; done`. `xcodebuild` compiles them into the app.
  2. Copy the SVG for the README: `cp Resources/AppIcon.svg docs/readme/icon.svg`.
  3. Change `MenuBarGlyph.swift` to match. It draws the same shape on the same canvas for the menu bar, so any shape you move in the SVG has to move there too.
- **QA rows.** A new QA row goes into `docs/manual-qa.md`, either in the manual checklist or in the automated table with the tests that cover it. Every coverage-exempt source file has to be named in `docs/manual-qa.md`.
- **Settings in tests.** A test that needs settings takes `scratchSettings()`, or in `SettingsStoreTests` its own suite. Each is a `UserDefaults` suite named after the checkout and the test, and cleared before and after use. Never use `.standard`. Never use a fixed name, which two checkouts or `swift test --parallel` would share, or a random one, which leaves a new plist in `~/Library/Preferences` on every run.
- **README images.** `docs/readme/banner.svg` and `icon.svg` are plain committed files that nothing regenerates or checks (ADR 0036). The banner embeds the pose snapshots as base64 PNGs and copies details from the app: the thresholds, the status line words, the veil, and the crowd wave's timing, "z"s and sparkles. After changing any of those, update the banner by hand. `icon.svg` is a copy of `Resources/AppIcon.svg`. Keep only images the README shows in `docs/readme/`.
- **Thresholds.** If you change a drowsiness threshold, also check the README's table, tagline, alt text and banner by hand.

### ADRs

Read the relevant ADR before changing the area it covers. To change a decision, write a new ADR that supersedes it; don't edit the old one.

| ADR | Topic |
|---|---|
| 0001, 0034 | Build setup; the Xcode project that builds the app |
| 0002, 0027 | Target split; every target under `Sources/`, no `path:` |
| 0003, 0032 | Drowsiness tracker phases; a tracker per battery, no battery as no tracker, the wake resync |
| 0004 | Dock tracker phases and triggers |
| 0005, 0007 | Signing, hardened runtime, no entitlements |
| 0006 | Accessibility coordinates |
| 0008 | Mascot windows and renderer |
| 0009, 0011, 0015, 0017 | Animation within the CPU budget |
| 0010 | How `waking` ends |
| 0012, 0014 | Where animation timing lives |
| 0013 | Veil and perch vs. the Dock's background |
| 0016 | How the app is tested (snapshots) |
| 0018, 0020, 0030, 0035 | Live QA, which is now a manual checklist (0035) |
| 0019, 0027 | How test helpers reach a module's seams |
| 0021, 0031, 0037 | CI: runner, Xcode pin, snapshot skip; secret scanning on GitHub (0037) |
| 0022, 0029, 0036 | README banner and icon, plain files since 0036 |
| 0023 | README header icon, copied from `AppIcon.svg` (by hand since 0036) |
| 0024 | Bundle ID and log subsystem: `app.drowsydock`, typed out, pinned to the plist |
| 0025, 0037 | Coverage to Codecov: gated files, `CODECOV_TOKEN`; its patch status is the gate (0037) |
| 0026, 0028, 0034 | Release signing and notarization: `release.sh`, its guarded dry run in `check.sh`, `build/release/`; `xcodebuild archive` since 0034 |
| 0033 | Settings: `UserDefaults` checked on load, quiet hours and their checks, what turning the cat off hides |
| 0038 | The Swift package in `Packages/DrowsyDockKit/`. Supersedes the root `Sources/` and `Tests/` from 0027, and the root package reference from 0034 |

## Commands

```
Build:   swift build --package-path Packages/DrowsyDockKit -Xswiftc -warnings-as-errors
Test:    swift test --package-path Packages/DrowsyDockKit
Cover:   swift test --package-path Packages/DrowsyDockKit --enable-code-coverage
Record:  RECORD_SNAPSHOTS=1 swift test --package-path Packages/DrowsyDockKit     # rewrites snapshot references, then fails on purpose
Format:  swift format lint --strict --recursive App Packages
Fix fmt: swift format --in-place --recursive App Packages
App:     xcodebuild -project DrowsyDock.xcodeproj -scheme DrowsyDock -configuration Release -destination 'generic/platform=macOS' -sdk macosx -derivedDataPath build/dd CODE_SIGN_IDENTITY=- build
         # → build/dd/Build/Products/Release/DrowsyDock.app, universal, ad-hoc signed
Run:     open build/dd/Build/Products/Release/DrowsyDock.app
Quit:    pkill -x DrowsyDock
Logs:    log stream --level debug --predicate 'subsystem == "app.drowsydock.DrowsyDock"'   # needs an administrator account
Checks:  scripts/check.sh fast | task
Release: scripts/release.sh --dry-run      # agents: dry run only; → dist/DrowsyDock-<version>-dryrun.zip
Ship:    DEVELOPER_ID=… NOTARY_PROFILE=… scripts/release.sh   # owner only, see docs/release.md
```

## Checks

- **`scripts/check.sh fast`**: run it after every edit. It covers compile, format, the CONSTRAINTS floor rules, import rules and the QA row mapping. It also checks `release.sh`'s syntax, and that neither `release.sh` nor `verify-signature.sh` calls a command by its full path. It fails if a signing file (`.p12`, `.cer`, `.p8` and the like) or a private key is committed.
  - In `project.pbxproj`, it fails on an object type that isn't in `dry_run_safe_isas` in `check.sh`, or on a build setting or attribute that isn't in `dry_run_safe_keys`. So adding a setting such as `LD` or `DEVELOPMENT_TEAM` fails the check. It also fails on a `path`, `relativePath`, `projectDirPath`, `projectRoot`, `sourceTree` or `INFOPLIST_FILE` value that isn't in `dry_run_safe_paths`, or when the `App` folder's `sourceTree` isn't `<group>`. So moving one of the app's folders fails the check until you add its new path there.
  - Among tracked files and untracked files that git doesn't ignore, `DrowsyDock.xcodeproj` must hold exactly `project.pbxproj` and `xcshareddata/xcschemes/DrowsyDock.xcscheme`, because `xcodebuild` would also read a per-user scheme from `xcuserdata/`. In that scheme, the check fails on a document type declaration (DTD) or a pre- or post-action, and it expands the scheme's XML entities before it searches for actions. It also fails on a tracked `.xcconfig`.
- **`scripts/check.sh task`**: run it before every commit. It runs `fast`, then the tests with coverage, and writes the gated files' coverage report. Then it builds and signs the app with `xcodebuild`, runs `scripts/release.sh --dry-run` with `security`, `spctl`, `notarytool`, `stapler` and `altool` refused, and checks the app in the dry run's zip.
- The header of each script says exactly what it checks and what it can't catch.
- **CI** (`.github/workflows/ci.yml`) runs `check.sh task` on pushes and PRs to `main`, with snapshots skipped.
  - The `xcode-27` runner label is a preview. If GitHub retires it, the job sits in the queue forever instead of failing. Bump `XCODE_VERSION` when Xcode changes, and `runs-on` when the label or image changes.
  - GitHub's secret scanning with push protection, turned on in the repository's settings, blocks a push that holds a known secret and lists open alerts on the repository's Security tab. For secrets, CI checks only for committed signing files and private keys.
  - Actions are pinned to commit SHAs, with the tag in a comment.
  - After `check.sh task` passes, CI uploads the gated files' coverage to Codecov (ADR 0025). `check.sh task` writes it to `Packages/DrowsyDockKit/.build/coverage/lcov.info`.
    - Keep the upload the last step that runs on success. The action exports the token as `CC_TOKEN` to the steps after it, so keep every later `if: failure()` or `always()` step first-party and pinned.
    - Codecov's patch status (`target: 80%` in `codecov.yml`) is the coverage gate. The owner sets `codecov/patch` as a required check on `main` in the repository's settings. The project status stays informational.
    - Keep `fail_ci_if_error: true`. The upload has no `continue-on-error`, so a failed upload fails the run.
    - The Codecov CLI is pinned with `version:`. Bump it on purpose, like the other pins.
    - Never move the workflow to `pull_request_target` or `workflow_run`.

## Snapshots

- The references were recorded on Apple silicon, and the tests skip on other Macs. `DROWSYDOCK_SKIP_SNAPSHOTS=1` also skips them; CI sets it, local runs don't.
- When a snapshot doesn't match, the test saves the actual image and a diff under `Packages/DrowsyDockKit/.build/snapshot-failures/`.
- Re-record only for an intended visual change, and look at the diff first. New pose references make the README banner stale; update it by hand.

## Signing

- `DrowsyDock.xcodeproj` signs ad hoc (`CODE_SIGN_IDENTITY = -`), always with the hardened runtime and no entitlements, and builds `arm64` and `x86_64`. When `SIGN_IDENTITY` is set, `check.sh task` passes it as `CODE_SIGN_IDENTITY`. Signing every build with the same development identity keeps the Accessibility grant across rebuilds. Scripts never create certificates or write to the keychain; `release.sh` only reads it with `security find-identity`.
- `scripts/release.sh` archives into `build/release/` with `xcodebuild archive`, signs with Developer ID, notarizes, staples and zips into `dist/` (ADR 0026). **Agents run it only with `--dry-run`**: ad hoc, no keychain, no network. Never call `notarytool`, `stapler` or `spctl`, and write `TEAMID`, never a real Team ID. `docs/release.md` has the owner's steps.

## Git

Name branches `nickatnight/<short_description>`, for example `nickatnight/untrack-docs`.

## Swift style

Follow the [Google Swift Style Guide](https://google.github.io/swift/), which includes Apple's [API Design Guidelines](https://www.swift.org/documentation/api-design-guidelines/). `swift format lint --strict` settles formatting questions: 100 columns, 2-space indent, K&R braces, trailing commas in multi-line literals. Where CONSTRAINTS.md is stricter, it wins.

Points that the formatter doesn't enforce, or where this project differs:

- **Files**: one primary type per file, named after it. Conformances go in `Type+Protocol.swift` and grab-bag extensions in `Type+Additions.swift`. Group members with `// MARK: -`, and keep overloads next to each other.
- **Imports**: import exactly the modules you use, without relying on transitive imports. Use three sorted groups: modules, then single declarations, then `@testable`.
- **Comments**: use `//` and `///` only. Every `public` declaration gets a `///` summary sentence that ends in a period, then `- Parameter`/`- Returns`/`- Throws` tags in that order, never left empty.
- **Safety**: no `try!` outside tests. A force-unwrap or force-cast needs a comment stating why it is safe. Use optionals instead of sentinel values like `-1`, and trapping arithmetic (`&+` only for hashing or a commented hot path).
- **Errors**: use `init?` for one obvious failure. With several failure modes, `throws` with a nested `enum …Error`.
- **Declarations**: one variable per `let`/`var`. Write `case .pair(let a, let b)`. Give literals types by annotation (`let x: Int32 = 5`), not `Int32(5)`. Call `Type(…)`, not `Type.init(…)`.
- **Closures**: pass a single final closure as a trailing closure. With several closures, label them all. Inside `if`/`guard` conditions, use a labeled closure.
- **Control flow**: `guard` for early exits; `for x in xs where cond` instead of a loop body that is just one `if`.
- **Access**: put access modifiers on members, never on `extension`. Use a caseless `enum` as a namespace. Hide things with access control, not underscores.
- **Naming**: ASCII identifiers. Global constants are lowerCamelCase. Static members that return their own type have no suffix (`.shared`). Delegate methods take the source object first, unlabeled (`tableView(_:didSelectRowAt:)`).
- No custom operators, `#colorLiteral` or `/* */` comments, and never align declarations horizontally.
