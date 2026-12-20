# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

Ice is a macOS menu bar manager (hides/shows menu bar items, "Ice Bar", search, appearance, spacing). It is a single-target SwiftUI + AppKit app, macOS 14+ deployment target, Swift language mode 5.0. There is no test target.

## Build and lint

- Build: `xcodebuild -project Ice.xcodeproj -scheme Ice -configuration Debug build` (or open `Ice.xcodeproj` in Xcode). SwiftPM dependencies (AXSwift, LaunchAtLogin-Modern, Sparkle, CompactSlider, Ifrit) resolve through the Xcode project, not a `Package.swift`.
- Lint: `swiftlint --strict` from the repo root. CI (`.github/workflows/lint.yml`) runs this on every `.swift` change. Config is in `.swiftlint.yml`: mandatory trailing commas and a fixed modifier order (`acl, setterACL, override, mutators, lazy, final, required, convenience, typeMethods, owned`).
- There are no tests, so verify changes by running the app. It needs Accessibility and Screen Recording permissions (see `Ice/Permissions`).

## Architecture

- `AppState` (`Ice/Main/AppState.swift`) is the root `@MainActor` model. It owns every manager as a `lazy var` and passes itself to each (`init(appState:)`). Managers keep a `weak var appState` and reach siblings through it (e.g. `appState.settingsManager.generalSettingsManager`). `IceApp` creates it, runs `MigrationManager.migrateAll`, then hands it to `AppDelegate`.
- Most managers have a separate `performSetup()` that wires Combine subscriptions (`configureCancellables`) after construction, so adding a manager means adding it to `AppState` and calling its setup from there.
- Menu bar model: `MenuBarManager` owns three `MenuBarSection`s (`visible`, `hidden`, `alwaysHidden`). Each section is driven by a `ControlItem`, which is an `NSStatusItem` whose length is changed to expand or collapse the section. `MenuBarItemManager` discovers and caches the real menu bar items of other apps (`ItemCache`, keyed by section) and moves them, and `MenuBarItemImageCache` captures their images (`ScreenCapture`).
- Private API layer: `Ice/Bridging` wraps private CoreGraphics/SkyLight (`CGS*`) calls, declared with `@_silgen_name` in `Bridging/Shims/Private.swift` and exposed through the `Bridging` enum. Window and space info comes from here and from `Utilities/WindowInfo.swift`. A new macOS release can break these, so check here first when something stops working after an OS update.
- Settings are `ObservableObject` managers under `Settings/SettingsManagers`, persisted via `UserDefaults` through `Utilities/Defaults.swift` (typed `Defaults.Key`). Schema changes need a step in `Utilities/MigrationManager.swift`.
- Hotkeys go through `HotkeyRegistry` (Carbon event handler) with `HotkeyAction`s. Global mouse and key input is in `Events` (`EventManager`, `EventTap`, `UniversalEventMonitor`).
- UI is SwiftUI with AppKit bridges. `UI/IceUI` holds the shared form components, `UI/LayoutBar` is the drag-and-drop arrangement UI, and `UI/IceBar` is the secondary bar for hidden items. `Swizzling/` patches `NSSplitViewItem` for the settings window.
- Updates use Sparkle (`UpdatesManager`, feed URL in `Info.plist`).

## Conventions

- Types that touch UI or shared state are `@MainActor`. Logging uses `Logger.<category>` from `Utilities/Logging.swift`.
- Source files use a short `//  File.swift\n//  Ice\n` header, not the global standards' header. Follow the existing style.
