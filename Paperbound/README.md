# Paperbound 1.2.1

A native SwiftUI + SpriteKit platformer played on your photographed paper. iOS 16+, iPhone and iPad. Everything is processed and saved on your device; there are no paid services, servers, ads, or purchases.

## Your drawing stays your drawing

The app retains the cropped photograph as the visible stage, at its original aspect ratio and up to 4096 pixels on its longest side. It does not replace photographed lines with visible blocks. Hidden collision paths follow the classified ink, including concave shapes and holes. The precision setting changes collision detection, not the appearance of the image.

Purple regions are lifted into movable cutouts using the original pixels and a shape-based physics body. Their former locations on the background become white paper. Yellow marks are similarly lifted into collectibles, so collecting them reveals white paper. Other drawing colors and decorative marks remain in the photograph.

| Color | Behavior |
|---|---|
| Black | Solid ground and walls |
| Red | Lethal ground |
| Purple | Falling, pushable cutouts |
| Blue | Bounce surfaces |
| Green | Slippery ground |
| Yellow | Collectibles |
| Orange | Solid speed pads; hold an arrow for a speed boost |
| Cyan | Low-gravity zones that slow the player's fall |
| Pink | Checkpoints that save your retry position |

Start and finish are separate editor tools. The importer suggests positions above detected ground; you can move them anywhere suitable. Color detection is approximate: crop out desk edges and shadows, use good lighting, and inspect collision outlines before playing.

## Scan, edit, play

1. Choose Scan a drawing → Camera and approve camera access, or use Photos.
2. Crop out the desk. Optional auto-straightening finds the sheet's corners. Choose collision precision and sensitivity, then update the preview.
3. Toggle Outlines to inspect hidden collision boundaries, or Show detected colors to inspect the actual classifications. Recognition separates neutral/dark ink from color before considering hue, so weak brownish black is not automatically assigned orange. It also rejects low-confidence color guesses. If a marker is missed, use Match paper and ink: tap Paper and sample unmarked paper, tap Black and sample a black stroke, then match Green/Purple or any other ink. Lighting correction changes recognition only, not the visible photograph. Adjust sensitivity if needed.
4. Open the editor: Zoom / Pan is selected automatically. Pinch with two fingers to zoom and drag to pan; the zoom slider still works. Then choose Start and Finish to position them and press Test. Brush, line, rectangle, fill, erase, undo/redo, and JSON import/export remain available. Existing photo levels can use menu → Recheck drawing colors to rerun recognition without taking another photo. Replacement is confirmed and undoable.
5. Touch an arrow to move immediately. Release it to stop on regular ground. Green surfaces intentionally retain momentum. Facing has been reversed from 1.1 to suit the supplied artwork. Rounded feet, ground snapping, and a maximum 12-point step assist let the player walk over small uneven pen strokes while full walls still block movement. Tap jump for a short hop; hold it for a taller jump.

Pink checkpoints save your position for Try again; Restart level clears the checkpoint. Orange solid surfaces grant a brief speed boost. Cyan ink reduces the player's gravity while its center is inside the zone. Start and finish remain separate tools, not drawing colors.

First scribble is a hand-built practice course; scanned worlds use their actual paper artwork. Existing grid levels remain loadable. Scans created by version 1.0 must be scanned again because that version did not save the source photo.

## Ragdoll sounds

Your supplied PNG is included unchanged. Death separates it into three joined physics sections and flings it into a paper ragdoll. Ragdoll/surface contacts choose from twelve peak-normalized impact clips from your recording, with a short cooldown to avoid repeated sounds from one impact.

Effects use media audio, including in iPhone Silent Mode. The pause menu has Impact sounds and Test sound. Use your media volume controls if needed; the app does not change system volume. The full original recording is not bundled.

## Update on Windows

Load the new Paperbound-unsigned.ipa into Sideloadly, use the same free Apple account and bundle ID (com.bookwormasa.paperbound), and install over the existing app to preserve worlds. Keep Developer Mode enabled. Approve account/device and camera prompts on your devices.

Free-account signatures normally last seven days. Refresh using the same IPA/account/bundle ID. The three-app limit still applies. Export important worlds before uninstalling; deleting the app removes local saves.

## Build and verification

The project lives in Paperbound/ inside the existing repository, preserving the clicker source. The workflow is .github/workflows/build-paperbound.yml at the repository root. It uses a standard public-repository macOS runner, rejects private-repository runs, and retains artifacts for one day.

On a Mac, bash scripts/build-ipa.sh runs model/contour checks and builds an unsigned ARM64 device IPA. bash scripts/test-simulator.sh runs native import and UI checks, including original-resolution artwork retention, unchanged static pixels, white physics-object holes, instant touch movement, facing changes, audio start, death/retry, and a paper-style fixture through scan → editor → gameplay.

Actual camera capture, real marker/paper recognition, speaker audibility, and gameplay feel still require your physical iPhone. No App Store publication or paid Apple membership is used.
