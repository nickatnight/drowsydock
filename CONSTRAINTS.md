# Constraints

The project's quality bar. `scripts/check.sh` enforces most of it. Never weaken this file to make a change pass.

Last reviewed: 2026-12-04. Earlier measurements and the reasons behind each change are in git history.

## Floor (always enforced)

- **No new suppressions** (`// swift-format-ignore`, `@preconcurrency` imports, `nonisolated(unsafe)`, `@unchecked Sendable`) unless a one-line comment explains why the code is safe. The comment must be a plain `//` line directly above, or a `//` comment at the end of the same line. For `// swift-format-ignore`, only the line above counts. A `///` doc comment or a `// MARK:` line doesn't count as an explanation.
- **No stubs**: no `fatalError("TODO")`, `fatalError("not implemented")` or empty `catch {}`, and no `try!` outside tests.
- **No skipped or deleted tests** without a reason in the commit message.
- **No secrets** in source: certificates, `.p12` files, notarytool credentials or Apple IDs.
- **No third-party dependencies** (`dependencies:` in `Packages/DrowsyDockKit/Package.swift` stays empty) unless the owner agrees first.

## Enforced

| Check | Rule | When it runs |
|---|---|---|
| Compile | Zero errors and zero warnings, Swift 6 language mode | every edit, CI |
| Format | Zero `swift format lint --strict` findings | every edit, CI |
| Secrets | GitHub secret scanning with non-provider patterns (generic secrets such as private keys): zero open alerts. Push protection blocks a push that holds a known provider's secret; non-provider patterns only raise alerts. The tree holds no signing files (`.p12`, `.cer`, `.p8` and the like) and no PEM private keys. | secret scanning: every push, on GitHub; signing files and keys: every edit, CI |
| Tests | All pass | before commit, CI (without snapshots) |
| Coverage | At least 80% of changed lines covered in the gated targets (below) | CI: Codecov's `codecov/patch` status, a required check on `main` |
| Bundle | `xcodebuild` builds the app; the signature verifies with the hardened runtime and carries **no entitlements** (ADR 0007); `Info.plist` lints | before commit, CI |
| Release dry run | `scripts/release.sh --dry-run` passes: the ad-hoc `xcodebuild archive` verifies strictly with the hardened runtime, no entitlements and both architectures, and the app in its zip verifies again with the same Bundle checks | before commit, CI |
| Idle CPU | 60 s average: ≤ 1.0% in `awake`, ≤ 3.0% in `noddingOff`/`asleep` | manual QA: rows 7.9, 9.6 and 9.7 in `docs/manual-qa.md`, a 60 s average with `top` or Activity Monitor |

"Every edit" means `scripts/check.sh fast`. "Before commit" and CI mean `scripts/check.sh task`. The exact commands are in `scripts/check.sh`.

**Why 80% coverage:** it forces a test for every rule without forcing tests for trivial initializers.
**Why 1% CPU:** a novelty app should never show up in Activity Monitor. Looping states get 3× for the animation.

### Coverage gate

- **Gated**: the files in `gated_targets` in `scripts/check.sh` (today `DrowsyDockCore` and `DockOverlayKit`) that import no AppKit, SpriteKit, IOKit, AX, SwiftUI or ServiceManagement.
- **Exempt**: thin adapters over those frameworks. Each needs an entry in `docs/manual-qa.md` instead.
- When you add a pure library target, add it to `gated_targets` in the same change.
- **Codecov** is the gate. `scripts/check.sh task` writes the gated files' coverage to `Packages/DrowsyDockKit/.build/coverage/lcov.info`, CI uploads it, and `codecov.yml`'s patch status requires 80% of a change's lines in those files to be covered. The project status only reports.

## Measured, not yet enforced

| Metric | Current baseline (`cea7bcd`, 448 tests) | Rule |
|---|---|---|
| Coverage, `DrowsyDockCore` | Lines 399/399, regions 200/200, functions 66/66, measured at the merge of job 005a (476 tests) with the `check.sh task` profile. The Mascot CPU row is still at `cea7bcd`. The `StatusLine` region that couldn't be reached went with the tracker's `.noBattery` phase. | must not fall |
| Coverage, `MirroredLogger` | Lines 24/25, functions 8/9, measured in job 014. That job removed `MirroredLogger.mirror` and the two covered lines that called it. The one uncovered line is the same as before. | must not fall |
| Release binary size | 934,112 bytes, universal (arm64 458,976, x86_64 449,792), measured in job 014. This is the binary `xcodebuild archive` writes, with its symbol table stripped. Before job 014 the release shipped the unstripped SwiftPM binary: 1,931,760 bytes at the merge of job 005b, up from 1,482,336 at `cea7bcd` because of SwiftUI's code for the Settings window. The unstripped `xcodebuild build` binary under `build/dd/` measures 1,823,328 bytes. | ≤ 20% growth without a stated reason |
| Mascot CPU, test harness | `asleep` loop at 12 fps: 2.51–2.55% (on battery). `awake`: about 0.2%. Leaves out the menu-bar app and the Dock window; the Idle CPU row is the real check. | must not grow |

## Not applicable

- **Lighthouse, axe**: native app, no URL.
- **osv-scanner**: zero dependencies. Add it if a dependency is ever approved.
- **Semgrep**: no user input or network surface in v1.

## Exceptions

| ID | Rule | Where | Why | Expires |
|---|---|---|---|---|
| E1 | Idle CPU ≤ 3.0% in `noddingOff`/`asleep` | `MascotScene.loopFramesPerSecond` | At job 003 the loop measured 3.16–3.23% at 15 fps, and the owner accepted the overage. Job 004 lowered it to 12 fps (ADR 0017). Remove this row once manual QA row 9.7 measures at most 3.0% on the owner's Mac. | 2027-02-07 |
