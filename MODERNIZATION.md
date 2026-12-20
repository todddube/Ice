# Modernization tracker

Fork of `jordanbaird/Ice` (unmaintained since 2025-09). Working branch: `macos-27-work`.
Updated: 2026-12-20. Toolchain: Xcode 27.2, Swift 6.4.2, macOS 27.4 SDK.

## Decisions

| # | Decision | Why |
|---|----------|-----|
| D1 | Base work on upstream PR stack #995/#997 → #1036 → #1038 | Only available macOS 26/27 support; items on macOS 27 are read via Accessibility. |
| D2 | Swift 6 language mode for both targets | Strict concurrency finds real races; done in `2c43eb4`. |
| D3 | Deployment target stays macOS 14.0, built against the macOS 27 SDK | Raising it drops 14–26 users and defeats the `#available` gating. The CGWindowList image API also blocks 15+ until replaced. |
| D4 | Keep the standalone `Tests/run-all.sh` harness; defer an Xcode test target | The harness needs no signing or permissions and runs in CI. A hand-edited pbxproj test target adds risk; do it in Xcode when app-level tests are needed. |
| D5 | Distribute via GitHub Releases (Developer ID signed + notarized zip/dmg) and an own Homebrew tap cask. Sparkle is backlogged. | No in-app updater to host or sign for; `brew upgrade --cask` handles updates. Sparkle's feed already points at the fork (inert) and the code stays dormant. A Developer ID Application identity exists on the dev machine. |
| D6 | Bundle ID stays `com.jordanbaird.Ice` for now | Changing it resets permissions, settings and the XPC service name. Do it together with the rename (#881) as one breaking release. |

## Done

- [x] CLAUDE.md, `.claude/swift-standards.md`
- [x] Swift 6 migration, 3 parallel reviews, review fixes (`2c43eb4`)
- [x] `IceColor` decode guard + `IceColorTests`
- [x] Key handling: `onKeyDown` ignores text-field editing and non-key windows
- [x] CI runs tests on `macos-27-work`
- [x] Sparkle feed no longer points at upstream (D5)

## Open

### Needs a user action or real-machine testing
- [ ] Release script: archive, sign with Developer ID, notarize (`notarytool` keychain profile needed), staple, zip/dmg, attach to a GitHub release
- [ ] Create `todddube/homebrew-ice` tap with the cask; confirm Homebrew's current third-party tap trust requirement
- [ ] Sparkle (backlog): own EdDSA key + appcast only if in-app updates are wanted later; or remove the Sparkle dependency
- [ ] Verify on macOS 27 hardware: hide/show, Ice Bar, Layout, spacing. Blank-Layout issues #744 #891 #846 #802 #773 #716 #664 #743 are the test cases.
- [ ] Rename and new bundle ID (D6, #881)

### Code
- [ ] Custom-icon import may silently fail (`GeneralSettingsPane.swift` ~125, security-scoped resource)
- [ ] `NSAlert.runModal` inside a Task (`GeneralSettingsPane.swift` ~412)
- [ ] VoiceOver labels on gradient handles and `IceSlider`
- [ ] Thread-pool starvation: `operationLock` + `DispatchQueue.main.sync` polling in `MacOS27MenuBarItemProvider`; PNG work on main in `MacOS27SavedItemImages`
- [ ] XPC cancellation race in `MenuBarItemServiceConnection.swift` ~100; `send` holds a lock across `sendSync`
- [ ] `postEventWithBarrier` / `scrombleEvent` timeout does not cancel the inner task (upstream)
- [ ] `uuidCache` never pruned
- [ ] Replace deprecated `CGImage(windowListFromArrayScreenBounds:)` (blocks deployment target 15+)
- [ ] Remaining Swift 6 warnings: unused throwing Tasks (HIDEventManager, IceBar, MenuBarManager, MenuBarSearchPanel), `Extensions.swift:494`, `Migration.swift:437`, `Predicates.swift:42`, `Swizzling.swift:25`, `SystemAppearance.swift:73`, `Listener.swift:53,62`
- [ ] Minimize `nonisolated(unsafe)` over time

### Tests
- [ ] Add tests for `IceGradient` maths, `Defaults`/`Migration` logic (needs extracting pure code)
- [ ] Xcode Swift Testing target once app-level tests are needed (D4)
- [ ] Build job in CI (`xcodebuild` Debug, `CODE_SIGNING_ALLOWED=NO`)

### Upstream issues to pull forward
- [ ] Verify the "fixed by #1038" set against the code: #947 #786 #821 #681 #969 #931 #913 #916 #679 #946 #951 #819
- [ ] Small PRs: #989 #964 #967 #972
- [ ] Cheap features: #724 hide Dock icon, #703/#797/#570 notch-only Ice Bar, #767

### Graphics and icons (no list supplied yet)
- [ ] Audit asset catalog, app icon, `ControlItemImage` set and settings UI against the macOS 27 look
