# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

Ice is a macOS menu bar manager (hides/shows menu bar items, Ice Bar, search, appearance, spacing). This is a fork of `jordanbaird/Ice`, which is no longer maintained upstream. Branch `macos-27-work` carries the open upstream PRs #995/#997 → #1036 → #1038 (macOS 26/27 support) plus our own fixes. Both targets build in Swift 6 language mode with a macOS 14.0 deployment target, against the macOS 27 SDK.

Targets: `Ice` (the app) and `MenuBarItemService` (an XPC service the app bundles; it resolves the real owning PID of menu bar items on macOS 26). Code in `Shared/` compiles into both.

## Build, lint, test

- Build: `xcodebuild -project Ice.xcodeproj -scheme Ice -configuration Debug -destination 'platform=macOS' build CODE_SIGNING_ALLOWED=NO`. Dependencies resolve through the Xcode project (no root `Package.swift`).
- Tests: `Tests/run-all.sh [name-filter]`. Each test is a standalone executable compiled with `swiftc` together with the one source file it checks, so it only works for pure-logic files that don't depend on the rest of the app. There is no Xcode test target, and `xcodebuild test` fails because the scheme has no test action. A new test file must also be listed in the `tests` array in `run-all.sh`. CI runs it from `.github/workflows/tests.yml`.
- Lint: `swiftlint --strict` (CI: `.github/workflows/lint.yml`; only `Ice/` is linted). Mandatory trailing commas and a fixed modifier order, see `.swiftlint.yml`.
- Anything that touches the real menu bar has to be verified by running the app. It needs Accessibility and Screen Recording permission.
- Project-specific review rules (header style, harness conventions, platform baseline) are in `.claude/swift-standards.md`. Source files keep the short `//  File.swift\n//  Ice` header, not the global style, so upstream merges stay clean.

## Architecture

- `AppState` (`Ice/Main/AppState.swift`) is the root `@MainActor` model. It owns every manager as a `let` and runs `performSetup(with: self)` on each from a `setupTask`. Managers keep a weak reference back to `AppState` and reach siblings through it. `AppDelegate` creates the state and runs `MigrationManager` (`Utilities/Migration.swift`); settings schema changes need a step there.
- Menu bar model: `MenuBarManager` owns three `MenuBarSection`s (visible, hidden, always-hidden). Each is driven by a `ControlItem`, an `NSStatusItem` whose length is changed to collapse or expand the section. `MenuBarItemManager` finds, caches (`ItemCache`, keyed by section) and moves other apps' items by posting synthetic events, and `MenuBarItemImageCache` captures their images.
- macOS 27 split: macOS 27 draws all items through `MenuBarAgent` and exposes no per-item windows, so the window-based code finds nothing. The `MacOS27*` files in `Ice/MenuBar/MenuBarItems` and `Ice/MenuBar` read items and frames through Accessibility instead. Every such path is gated by `#available(macOS 27.0, *)` and must not change older-OS behaviour. macOS 26 is a third case, with its own workarounds (XPC PID lookup, ScreenCaptureKit fallback in `Utilities/ScreenCapture.swift`).
- Private API layer: `Shared/Bridging` wraps private CoreGraphics/SkyLight `CGS*` calls (declared with `@_silgen_name` in `Shims.swift`, exposed through `Bridging`). After a macOS update, check here first when things stop working.
- AX access goes through `Shared/Utilities/AXHelpers.swift`. On macOS 27 `AXHelpers.performOnMain` serializes AX reads on the main thread, so don't take locks the main thread also needs while inside it (this caused a deadlock in the XPC service).
- Input: `Ice/Events` (`HIDEventManager`, `EventTap`, `EventMonitor`) handles global mouse and key events, and `Ice/Hotkeys` is a Carbon hotkey registry.
- Settings: models under `Ice/Settings/Models`, persisted through `Utilities/Defaults.swift`. UI: SwiftUI with AppKit bridges (`UI/IceUI` form components, `MenuBar/LayoutBar` drag-and-drop layout editor, `MenuBar/IceBar` secondary bar). Updates use Sparkle (`Main/Updates.swift`).

## Swift 6 conventions in this repo

- UI and shared state types are `@MainActor`. State shared across threads uses `OSAllocatedUnfairLock`, not `NSLock` (which is unavailable in async code).
- `nonisolated(unsafe)` and `@unchecked Sendable` are used deliberately in a few places (the event-tap barrier functions in `MenuBarItemManager`, `Listener`, `SourcePIDCache`). Each has a comment explaining what serializes access. Keep it that way instead of adding more.

## Fork-specific caveats

- `SUFeedURL` points at the fork's (not yet published) appcast, but `SUPublicEDKey` is still upstream's, so no update can be installed until we generate our own key. The bundle ID is still `com.jordanbaird.Ice`. See `MODERNIZATION.md` (D5, D6).
- The About pane's links still point at the upstream repo.
