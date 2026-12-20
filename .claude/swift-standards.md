# Ice Swift standards (project overrides)

These override `~/.claude/swift-standards.md` where they disagree.

Last verified: 2026-12-20

## Platform baseline

| Item | Value |
|---|---|
| Toolchain | Xcode 27.2, Apple Swift 6.4.2, macOS 27.4 SDK |
| Deployment target | macOS 14.0 (both targets) |
| Language mode | Swift 6 (`SWIFT_VERSION = 6.0`, both targets); `MenuBarItemService` also has Approachable Concurrency on, `Ice` does not (so `nonisolated async` there still leaves the main actor) |
| Targets | `Ice` (app), `MenuBarItemService` |
| Sandbox | None (no entitlements file); hardened runtime on |
| Tests | Standalone executables in `Tests/`, run by `Tests/run-all.sh` (CLT only, no Xcode test target) |

## File headers

Keep the project's existing header. Do NOT rewrite headers to the global style: this is a
fork that merges from upstream, and a header rewrite across ~140 files would conflict with
every upstream change.

```swift
//
//  FileName.swift
//  Ice
//
```

Line 2 must match the real filename. Line 3 is the target name (`Ice`, `MenuBarItemService`, `Tests`).
Fix a header only when it is wrong (wrong filename, missing).

Exception: most files in `Tests/` arrive from open upstream PRs (#1036, #1038) without
headers. Leave them alone until those PRs land upstream, so re-pulling the PRs doesn't conflict.
SwiftLint only lints `Ice/`.

## Tests

The standalone-executable harness is the project's choice (it runs with the Command Line
Tools alone). Don't flag the absence of XCTest or Swift Testing itself; do flag new pure
logic that isn't added to `Tests/run-all.sh`.

## Scope rules for review

- Report issues; fix only headers, doc comments and trivially safe things directly.
- Do not run `xcodebuild` (the lead runs builds). Read-only analysis plus edits.
- Do not reformat or reorder code beyond what a finding needs; keep diffs mergeable with upstream.
- SwiftLint (`.swiftlint.yml`, `--strict`) must keep passing: mandatory trailing commas, fixed modifier order.
- New macOS 27 code paths are gated by `#available(macOS 27, *)`; the deployment target is
  macOS 14 and older-OS behaviour must not change.
- Raising the deployment target to macOS 15 or later is not a settings-only change:
  `CGImage(windowListFromArrayScreenBounds:windowArray:imageOption:)` (used in
  `Utilities/ScreenCapture.swift`) is marked obsoleted in macOS 15 in the 27.x SDK, so it stops
  compiling. Replace that path first.
- `Shared/` files use `Shared` on header line 3 (they compile into both targets). That's the
  upstream convention, so don't flag it.

## Changes

- 2026-12-20 — Added "Last verified", the platform baseline, the Tests header exception and the
  test-harness note. The `_VariadicView` use in `IceSection` typechecks cleanly in Swift 6 mode
  on the 6.4.2 toolchain, so it isn't a Swift 6 blocker.
- 2026-12-20 — Recorded that the CGWindowList image API is obsoleted at macOS 15, which blocks a
  deployment-target bump, and the `Shared` header label convention.
- 2026-12-20 — Both targets moved to Swift 6 language mode; updated the platform baseline.
