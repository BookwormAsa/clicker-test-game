# Paperbound

A native SwiftUI + SpriteKit drawing-to-platformer game. iOS 16+, iPhone and iPad. No paid services, accounts, servers, ads, or purchases. All photo processing and level storage stay on your device.

## Six drawing colors

| Color | What it becomes |
|---|---|
| Black | Solid ground and walls |
| Red | Lethal ground |
| Purple | Gravity boxes you can push and stand on |
| Blue | Bounce pads |
| Green | Slippery solid ground |
| Yellow | Collectible stars |

**Start and finish are placed separately in the editor.** No drawing color is reserved for them.

## Scan → edit → play

1. Tap **Scan a drawing**, then **Camera** to photograph your paper inside the app, or **Photos** to import a picture.
2. Use bold, filled-in colored shapes on white paper with even lighting. Crop out desk edges and shadows. Auto-straighten tries to find the paper rectangle; manual crop sliders work if it cannot.
3. Choose a grid resolution, adjust sensitivity, and update the detected preview. This is color-to-grid conversion, so very thin lines and ambiguous colors may need correction.
4. Open the editor. Use **Start** and **Finish** to put markers in clear space above platforms. Leave two clear cells above each marker.
5. Paint with 1/3/5-cell brushes, lines, filled rectangles, flood fill, or erase. Use **Pan** to move the canvas and the zoom slider to zoom. Undo/redo supports 50 editing operations. The grid can be hidden.
6. World settings lets you rename the level, require all stars before finishing, and review marker warnings. The menu exports/imports JSON level files, opens the drawing guide, or scans a replacement canvas. Scan replacement is confirmed and undoable.
7. Tap **Test**. Hold arrows to move. Tap jump for a short hop; hold it for height. Movement includes acceleration, air control, coyote time, jump buffering, low friction on green ground, and a following camera with look-ahead. Landscape is recommended; portrait also works.

The included **First scribble** world demonstrates the six tile types. Levels auto-save locally after editing strokes, on Done/Test, and when the app backgrounds. Deleting the app removes its local worlds, so export JSON before uninstalling.

## Your character and impact sounds

The supplied transparent character artwork is bundled unchanged. It tilts in the movement direction. Death creates three physics bodies for its head and two body sections, joined with rotational limits. The character is flung into a loose paper ragdoll and stays visible until you retry. Falling boxes can crush it.

Twelve individual impact clips were cut at pauses in the supplied recording. Each was peak-normalized toward -1.5 dBFS, limited, given short fades, and converted to mono WAV. They are chosen randomly on ragdoll/surface contacts, with a brief cooldown to avoid overlapping audio spam. The full original recording is not bundled. Pause includes a sound toggle; audio respects the iPhone silent switch and system volume.

## Windows installation

Download **Paperbound-unsigned.ipa** from a successful **Build Paperbound IPA** GitHub Actions run. Extract the artifact ZIP, then load the IPA into Sideloadly. Use the same Windows/iTunes/iCloud setup used for Pocket Clicker. This app has a separate bundle ID: `com.bookwormasa.paperbound`.

Sign with your free Apple account in Sideloadly. Approve account verification there, trust the developer on the iPhone if prompted, and keep Developer Mode enabled. Camera permission is requested only when you tap Camera. No microphone permission is needed.

A free-account signature normally expires in seven days. Refresh using the same Apple account and bundle ID; install over the existing app to preserve levels. The free-account three-app limit still applies. No App Store upload or paid Apple membership is used.

## Source and build

This project is in `Paperbound/` inside the existing clicker repository; the earlier clicker source is retained. The workflow lives at the repository root in `.github/workflows/build-paperbound.yml`. It uses the free standard public-repository macOS runner, refuses private-repository builds, uploads only the IPA and checksum, and expires artifacts after one day.

On a Mac with Xcode: run `bash scripts/build-ipa.sh` from this folder. It runs model checks, compiles an unsigned physical-device build, verifies the ARM64 executable, bundle resources, camera usage text, absence of signing/provisioning, and IPA ZIP structure, then writes `dist/Paperbound-unsigned.ipa`.

The camera and real-device controls/audio still require testing on your iPhone. Photo detection is approximate, and the editor is the final authority for your playable geometry. Purple regions are converted into rectangular physical pieces up to four cells wide/high for stable simulation.
