# SnapPaste

A tiny macOS menu-bar app: press a global shortcut, your Mac camera takes a photo after a short countdown, the picture is saved to `~/Downloads/SnapPaste/` and its file path is copied to the clipboard. Optionally, it can copy the picture and paste it into whatever app you were typing in.

Think of it as a camera version of push-to-talk: **⌥⌘C → smile → saved in Downloads, path on your clipboard** (or **⌘V happens for you** in the copy-and-paste mode).

[![CI](https://github.com/puppe1990/snap-paste/actions/workflows/ci.yml/badge.svg)](https://github.com/puppe1990/snap-paste/actions/workflows/ci.yml)

## Requirements

- macOS 14 (Sonoma) or later
- Swift 6 toolchain (`swift --version`); Command Line Tools are enough, Xcode is optional

## Build & run

```bash
swift test                 # test suite (Swift Testing + Fakery)
scripts/build-app.sh       # builds .dist/SnapPaste.app
scripts/install-app.sh     # builds and installs /Applications/SnapPaste.app
open /Applications/SnapPaste.app
```

`scripts/install-app.sh` copies the bundle to `/Applications` (or `~/Applications` when `/Applications` is not writable), registers it with LaunchServices and asks Spotlight to index it, so `SnapPaste` shows up in Spotlight and Launchpad. The local build lives in the hidden `.dist/` folder so it does not show up as a duplicate in Spotlight.

The bundle is ad-hoc signed; after a rebuild macOS may ask for Camera/Accessibility permission again.

## Usage

1. Press **⌥⌘C** anywhere (configurable in Settings).
2. A small floating preview appears with the live camera while a countdown runs (default 1 s).
3. When the countdown ends, the photo is captured, the preview closes, and the PNG is saved in `~/Downloads/SnapPaste/` (for example `SnapPaste-2026-12-20-153045.png`); the file path is then copied to the clipboard. Press the shortcut again during the countdown to snap immediately.
4. Prefer pasting the image directly? In Settings change **After capture** to `Copy image and paste (⌘V)` — the PNG goes to the clipboard and SnapPaste presses ⌘V for you.
5. The menu-bar icon menu has `Take Photo`, `Cancel Capture`, `Settings…` and `Quit SnapPaste`.

The first launch asks for **Accessibility** access (only needed to send ⌘V in the copy-and-paste mode) and the first photo asks for **Camera** access. Settings shows both permission states and buttons that open the matching panes in System Settings.

### Settings

- After capture: `Save to ~/Downloads/SnapPaste and copy path` (default, first option) or `Copy image and paste (⌘V)`.
- Record a new global shortcut (needs a modifier, or a function key). Esc cancels recording.
- Pick a camera (default: built-in first) and refresh the device list.
- Countdown: off, 0.5 s … 5 s.
- Mirror the photo horizontally (on by default, matching the preview).
- Permission status and shortcuts to the Camera / Accessibility panes.

Settings are stored as JSON in `UserDefaults` under `snapPaste.settings`.

## How it works

```
Carbon global hotkey ──► CaptureController
                            ├─ non-activating NSPanel + SwiftUI preview
                            ├─ AVCaptureSession / AVCapturePhotoOutput
                            ├─ ImagePipeline (CoreGraphics mirror + ImageIO PNG)
                            ├─ PhotoSaveFlow: DownloadsPhotoWriter (~/Downloads/SnapPaste/) + PasteboardTextWriter (path)
                            └─ PhotoPasteFlow: NSPasteboard (.png) + CGEvent ⌘V (Accessibility)
```

- `Sources/SnapPasteCore` is UI-free logic: shortcut model, settings, camera selection, countdown math, image pipeline, save/paste flows.
- `Sources/SnapPaste` is the SwiftUI/AppKit shell: menu bar, settings window, hotkey, camera, preview panel and paste dispatcher.

## Tests

```bash
swift test
```

Built with Swift Testing; fixtures use [Fakery](https://github.com/vadymmarkov/Fakery) and a seeded SplitMix64 generator for property-style checks (random shortcuts, countdown values, camera lists and images). Tests never touch the real camera, the general pasteboard or Accessibility — they use fakes and a private named pasteboard.

Full local gate:

```bash
scripts/verify.sh
```

Runs `swift format lint --strict`, `swift test`, and builds the app bundle.

## Notes & limitations

- Not sandboxed and not App Store ready; it is a local menu-bar utility.
- Screen recording is not needed; the preview uses `AVCaptureVideoPreviewLayer`.
- External USB cameras and Continuity Camera are listed when connected; the `.photo` session preset falls back to `.high`.
