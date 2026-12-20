# Paperbound 1.1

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

Start and finish are separate editor tools. The importer suggests positions above detected ground; you can move them anywhere suitable. Color detection is approximate: crop out desk edges and shadows, use good lighting, and inspect collision outlines before playing.

## Scan, edit, play

1. Choose Scan a drawing → Camera and approve camera access, or use Photos.
2. Crop out the desk. Optional auto-straightening finds the sheet's corners. Choose collision precision and sensitivity, then update the preview.
3. Toggle Outlines to inspect hidden collision boundaries. With it off, the preview shows the original paper and cutouts.
4. Open the editor, position Start and Finish, and press Test. Brush, line, rectangle, fill, erase, zoom, pan, undo/redo, and JSON import/export are also available. Editing paints or erases the chosen area; the rest of the photograph stays intact.
5. Touch an arrow to move immediately. Release it to stop on regular ground. Green surfaces intentionally retain momentum. The character flips to face your movement direction and tilts as it runs. Tap jump for a short hop; hold it for a taller jump.

First scribble is a hand-built practice course; scanned worlds use their actual paper artwork. Existing grid levels remain loadable. Scans created by version 1.0 must be scanned again because that version did not save the source photo.

## Ragdoll sounds

Your supplied PNG is included unchanged. Death separates it into three joined physics sections and flings it into a paper ragdoll. Ragdoll/surface contacts choose from twelve peak-normalized impact clips from your recording, with a short cooldown to avoid repeated sounds from one impact.

Version 1.1 uses media audio, so effects play even in iPhone Silent Mode. The pause menu has Impact sounds and Test sound. Use your media volume controls if needed; the app does not change system volume. The full original recording is not bundled.

## Update on Windows

Load the new Paperbound-unsigned.ipa into Sideloadly, use the same free Apple account and bundle ID (com.bookwormasa.paperbound), and install over the existing app to preserve worlds. Keep Developer Mode enabled. Approve account/device and camera prompts on your devices.

Free-account signatures normally last seven days. Refresh using the same IPA/account/bundle ID. The three-app limit still applies. Export important worlds before uninstalling; deleting the app removes local saves.

## Build and verification

The project lives in Paperbound/ inside the existing repository, preserving the clicker source. The workflow is .github/workflows/build-paperbound.yml at the repository root. It uses a standard public-repository macOS runner, rejects private-repository runs, and retains artifacts for one day.

On a Mac, bash scripts/build-ipa.sh runs model/contour checks and builds an unsigned ARM64 device IPA. bash scripts/test-simulator.sh runs native import and UI checks, including original-resolution artwork retention, unchanged static pixels, white physics-object holes, instant touch movement, facing changes, audio start, death/retry, and a paper-style fixture through scan → editor → gameplay.

Actual camera capture, real marker/paper recognition, speaker audibility, and gameplay feel still require your physical iPhone. No App Store publication or paid Apple membership is used.
