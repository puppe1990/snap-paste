# SnapPaste

macOS 14+ SwiftUI menu-bar app: a global hotkey takes a webcam photo, saves it to `~/Downloads/SnapPaste/` and copies the file path (default), or optionally copies it as PNG and pastes (⌘V via CGEvent) into the app you were typing in. Bundle id `com.gestaobem.snap-paste`; public repo `puppe1990/snap-paste`.

## Commands

- `swift test` — Swift Testing suite.
- `scripts/verify.sh` — format lint + tests + release app bundle (`.dist/SnapPaste.app`).
- `scripts/build-app.sh [debug|release]` — builds `.dist/SnapPaste.app`; Info.plist is generated in-script and the bundle is ad-hoc signed. The hidden `.dist/` location keeps the local build out of Spotlight.
- `scripts/install-app.sh [debug|release]` — builds, `ditto`s the bundle to `/Applications/SnapPaste.app` (fallback `~/Applications`), registers with `lsregister -f` and runs `mdimport` so Spotlight/Launchpad find it.
- `scripts/make-icon.sh` — re-renders `Resources/AppIcon.icns` (AppKit, SF Symbol `camera.viewfinder` over a coral gradient).
- `scripts/install-hooks.sh` — sets `core.hooksPath=.githooks`.
- `open /Applications/SnapPaste.app` — launch the installed app; quit from the menu-bar menu.

## Structure

- `Sources/SnapPasteCore/KeyCombo.swift` — shortcut model: Carbon key codes, `displayString` (⌃⌥⇧⌘ order), `carbonModifiers`, `isValid` (needs a modifier or F-key), Codable.
- `.../SnapPasteSettings.swift` — Codable settings + `sanitized()` (countdown finite 0...5, invalid shortcut → default, blank cameraID → nil); `captureAction` defaults to `.saveToDownloadsAndCopyPath` when missing or unknown in stored JSON.
- `.../SettingsStore.swift` — JSON in `UserDefaults` (`snapPaste.settings` default key); corrupt payload → `.standard`.
- `.../CaptureAction.swift` — capture outcome enum, first option/default: `saveToDownloadsAndCopyPath`, then `copyImageAndPaste`.
- `.../CameraSelection.swift` — preferred camera ID → built-in → first.
- `.../CountdownTimeline.swift` — progress clamp + `%.1fs` label (POSIX locale).
- `.../ImagePipeline.swift` — optional horizontal mirror (CGContext) + PNG encode (ImageIO); errors carry width/height.
- `.../PhotoPasteFlow.swift` — protocols `PhotoCapturing`, `ClipboardWriting`, `PasteDispatching`, `ImagePreparing`; capture → prepare → clipboard → paste with `Task.checkCancellation()` gates; `PhotoPasteFailure`.
- `.../PhotoSaveFlow.swift` — protocols `PhotoFileWriting`, `TextClipboardWriting`; capture → prepare → write PNG → copy path with `Task.checkCancellation()` gates; `PhotoSaveFailure`.
- `.../DownloadsPhotoWriter.swift` — writes `SnapPaste-<yyyy-MM-dd-HHmmss>.png` inside `~/Downloads/SnapPaste` (injectable directory/clock, `-2`/`-3` collision suffixes, `PhotoFileError` carries path); PNG writer.
- `.../PasteboardImageWriter.swift` — `NSPasteboard` `.png` writer (pasteboard injectable for tests).
- `.../PasteboardTextWriter.swift` — `NSPasteboard` `.string` writer for the copied file path.
- `Sources/SnapPaste/SnapPasteApp.swift` — `MenuBarExtra` scene + `MenuBarMenu`.
- `.../AppDelegate.swift` — accessory activation policy; starts/stops the controller.
- `.../CaptureController.swift` — capture state machine (warming → countdown → capturing → idle), switches between `PhotoSaveFlow` and `PhotoPasteFlow` by `captureAction`, alerts, settings persistence, hotkey re-registration.
- `.../GlobalHotKey.swift` — Carbon `RegisterEventHotKey` + event handler.
- `.../CameraService.swift` — `AVCaptureSession` / `AVCapturePhotoOutput`; session mutation only on `sessionQueue`.
- `.../CameraPreviewView.swift` — `AVCaptureVideoPreviewLayer` in `NSViewRepresentable`, mirrored when supported.
- `.../CapturePreviewView.swift` — SwiftUI 400×280 card with progress ring/countdown.
- `.../PreviewPanelController.swift` — borderless `.nonactivatingPanel` so focus stays in the target app.
- `.../PasteEventDispatcher.swift` — `AXIsProcessTrusted` gate + CGEvent ⌘V posted to `.cghidEventTap`.
- `.../SettingsView.swift`, `.../ShortcutRecorderView.swift`, `.../SettingsWindowController.swift`, `.../SystemPermissions.swift`.
- `Tests/SnapPasteCoreTests/` — TestSupport (SeededRNG, CGImage/PNG helpers, fakes), KeyComboTests, SettingsTests, CameraSelectionTests, CountdownTimelineTests, ImagePipelineTests, PhotoPasteFlowTests, PhotoSaveFlowTests, DownloadsPhotoWriterTests, PasteboardWriterTests, PasteboardTextWriterTests.

## Conventions & invariants

- Keep core Foundation/CoreGraphics only; AppKit/Carbon/AVFoundation stay in the app target.
- The default shortcut is Option-Command-C (`⌥⌘C`, key code 0x08): easy to chord, never produces a text character, and does not collide with Handy's Option-Space.
- The preview panel must stay non-activating: it must never steal focus from the app that will receive ⌘V.
- `CameraService` is `@unchecked Sendable` because session mutation is serialized on `sessionQueue`; the preview layer reads `session` on main.
- The default capture action is `saveToDownloadsAndCopyPath`: save the PNG under `~/Downloads/SnapPaste/`, then copy the absolute path to the clipboard (no ⌘V). `copyImageAndPaste` stays available as the second option in Settings.
- Paste requires Accessibility. `SystemPermissions.promptForAccessibilityIfNeeded()` runs at launch so SnapPaste shows up in the Accessibility list; failed paste opens that settings pane and keeps the photo on the clipboard.
- Pasteboard writes clear contents first; image writes store `.png`, path writes store `.string`.
- Legacy settings JSON without `captureAction` must keep decoding the other fields and default to `.saveToDownloadsAndCopyPath`.
- Settings changes save sanitized values and re-register the hotkey only when the shortcut changed; a failed registration keeps the previous hotkey and sets `shortcutIssue`.
- Errors include offending values (camera name, dimensions, byte count) and the next action.
- Format with `swift format --in-place --recursive Sources Tests Package.swift`; lint with `swift format lint --strict --recursive Sources Tests Package.swift`.

## Tests

- `swift test` only — Swift Testing (`import Testing`); XCTest is not available with CLT-only toolchains.
- Fixtures: Fakery (`en-US`) for realistic names/ids/phrases; seeded `SeededRNG` (SplitMix64) for deterministic property tests.
- Never touch the real camera, `.general` pasteboard, Accessibility APIs, or register a real global hotkey in tests. Use spies/fakes; the pasteboard test uses `NSPasteboard(name:)` + `releaseGlobally()`.
- Launch smoke test without the system Accessibility prompt: `SNAPPASTE_SKIP_ACCESSIBILITY_PROMPT=1 .dist/SnapPaste.app/Contents/MacOS/SnapPaste` (skip the prompt, start the controller, kill after a couple of seconds).
- New core functions get tests; bug fixes get a regression test.

## Boundaries

- Ask before: force-push, rewriting `main`, adding sandbox/App Store requirements.
- No secrets stored; no network calls.
