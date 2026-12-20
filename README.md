# Paperbound 1.3

Native drawing-to-platformer game for iPhone and iPad. [Source and guide](Paperbound/README.md) · [Tested IPA build](https://github.com/BookwormAsa/clicker-test-game/actions/runs/50650220630) · [Build workflow](https://github.com/BookwormAsa/clicker-test-game/actions/workflows/build-paperbound.yml).

Recheck drawing colors now opens the saved picture directly. The original photo and multiple ink samples are stored with each world; earlier photo worlds can reconstruct their picture from background and cutouts. Tap ink in the photo and assign any behavior, change a saved assignment, or add more samples for faded/shaded strokes. Color-only rechecks keep editor markers, paint and settings and can be undone. Scanner-to-editor presentation waits for actual sheet dismissal.

Detection builds a palette from the photograph's shades, with explicit sample overrides and neutral/white-paper protection. Generated detection cases and two iPhone simulator UI tests passed, including first Recheck and assignments after relaunch. The reported failed drawing was unavailable, so accuracy on that exact photo remains unverified.

Source commit: `7f92c3412582d8c4164c92fe8bffd8dfadc211ad`. Unsigned IPA SHA-256: `460eb0c45bfd9b45f5d7fec42b86d530fca2fdb918df54cd9bdde15830cd4441`.

Install over the existing app using Sideloadly and the same free Apple account to preserve worlds. The app processes photos on-device, uses no paid services, and is not published to the App Store. Nine colors, original-photo stages, movable cutouts, pinch navigation, forgiving ground traversal, checkpoints, character art and impact sounds remain included. The original clicker source is retained below.

---

# Pocket Clicker

A small native SwiftUI clicker for iPhone and iPad running iOS 16 or later. Tap to earn coins, buy upgrades with those coins, and keep playing from your saved progress. There are no purchases, ads, accounts, network calls, or third-party dependencies in the app. Resetting progress requires confirmation.

## Status

The app compiled successfully with Xcode 16.4 on GitHub's macOS runner. Game-state checks, device architecture checks, unsigned-status checks, and IPA ZIP validation passed in [build 2](https://github.com/BookwormAsa/clicker-test-game/actions/runs/50576327417). Installation and launch still need verification on your device.

Download the [IPA artifact](https://github.com/BookwormAsa/clicker-test-game/actions/runs/50576327417/artifacts/17345741715) before it expires, or use the saved IPA supplied with this project. The app source is in [BookwormAsa/clicker-test-game](https://github.com/BookwormAsa/clicker-test-game). Windows cannot compile SwiftUI for iOS. Do not rename the source ZIP to `.ipa`.

Built IPA SHA-256: `088adf55637ac3e4ff88599312cc0bceebe422409e44fd917bfe046005132f47`.

## Build on GitHub for free

1. The project is already uploaded to the public repository linked above. For a fresh copy, create an **empty public repository** in your own account at https://github.com/new. Do not initialize it with a README or license. Source uploaded here will be publicly visible. This is source hosting, not App Store publication.
2. Send the repository URL to the assistant to upload this prepared project, or push it yourself using the PowerShell commands below. You need Git for Windows; authenticate using Git's browser sign-in when prompted. No token or Apple password belongs in the project.

   ```powershell
   # Run inside the PocketClicker folder containing this README.
   git init -b main
   git add .
   git commit -m "Add native SwiftUI clicker and unsigned IPA build"
   git remote add origin https://github.com/YOUR-USERNAME/PocketClicker.git
   git push -u origin main
   ```

3. Open the repository's **Actions** tab. If GitHub asks you to enable workflows, approve that. The first push to `main` triggers **Build unsigned IPA**. For another build, select that workflow, then **Run workflow → main → Run workflow**.
4. Open the successful run. Under **Artifacts**, download `PocketClicker-unsigned-<run number>` while signed into GitHub. Artifacts expire after **one day**; run the workflow again if needed.
5. Extract the downloaded ZIP on Windows. Inside are `PocketClicker-unsigned.ipa` and `SHA256SUMS.txt`. Keep the IPA for Sideloadly. Optionally verify it with `Get-FileHash .\PocketClicker-unsigned.ipa -Algorithm SHA256` and compare with `SHA256SUMS.txt`.

The workflow uses the standard `macos-15` runner and skips private repositories. GitHub documents free standard-runner compute for public repositories. It uploads only the IPA and checksum for one day and creates no caches, releases, or deployments. Artifact storage is shared with your account's allowance: keep total storage within that free allowance, leave any paid usage disabled, and remove downloaded artifacts if needed. If GitHub requests payment or an upgrade, stop; neither is required for this setup. See [GitHub Actions billing](https://docs.github.com/en/billing/concepts/product-billing/github-actions).

## Install with Sideloadly on Windows

1. Download the Windows version from [the official Sideloadly website](https://sideloadly.io/). Follow its prerequisite links for Apple's web versions of **iTunes and iCloud**. Sideloadly currently requests these instead of the Microsoft Store versions. If you already have Store versions, review the site's instructions before replacing them. Approve Windows installer prompts yourself.
2. Connect your iPhone or iPad with a USB data cable and unlock it. Tap **Trust This Computer** on the device and enter the device passcode there if requested. Check that iTunes can see the device.
3. Open Sideloadly, select the connected device, and drag **PocketClicker-unsigned.ipa** into its IPA area. The downloaded artifact ZIP itself is not the IPA.
4. Use normal **Apple ID signing** with your free Apple account. Keep the normal bundle-ID behavior; the source uses `com.bookwormasa.pocketclicker`. You do not need a paid membership, an App Store Connect account, a certificate file, or GitHub secrets.
5. Click **Start**. Enter your Apple password and two-factor verification code directly into Sideloadly when requested. Complete any Apple account agreement or account-verification prompts yourself on Apple's site or your device. Do not send credentials, codes, or passcodes to the assistant or put them in GitHub. The Sideloadly FAQ says app-specific passwords are not supported for this free-account flow.
6. On the device, if prompted to trust the developer, open **Settings → General → VPN & Device Management**, select the Apple account used for signing, and approve trust. Follow any additional verification prompts displayed by iOS.
7. On iOS 16 or later, if requested, open **Settings → Privacy & Security → Developer Mode**, turn it on, restart, then confirm enabling it after restart. If the setting is missing, first complete the initial Sideloadly install attempt, then check again. You must approve this on the device.
8. Open **Pocket Clicker** from the Home Screen. Tap 25 times, buy the first upgrade, and confirm each tap then gives 2 coins. Close and reopen the app to check saved progress. Test the reset dialog's cancel option before using its destructive reset button.

These steps follow the [official Sideloadly setup and troubleshooting FAQ](https://sideloadly.io/faq) and [Apple's Developer Mode documentation](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device). Labels can vary by installed iOS or Sideloadly version. The unsigned IPA cannot run until Sideloadly signs it.

## Keep it working with a free account

- Free-account signing normally lasts **7 days**, with up to **3 sideloaded apps** installed at a time and **10 new App IDs per 7 days**, according to Sideloadly's FAQ.
- Refresh before expiration by loading this same IPA again using the **same Apple account and bundle ID**. Install over the existing app to preserve local progress. Deleting the app removes its local save.
- Sideloadly offers an optional refresh daemon. It needs the Windows computer running, with the device reachable by USB or configured Wi-Fi pairing. Enable automatic refresh only if you want it. The FAQ describes enabling Wi-Fi sync in iTunes after USB pairing.
- If the phone is not detected, check USB trust, the data cable, iTunes device detection, and the official Windows prerequisite instructions.
- If the build fails, open the red Actions step and share its non-sensitive error output. If installation fails, share the Sideloadly error with personal account/device details removed.
- App ID quota errors require waiting for the quota to reset; keep this app's identity consistent rather than generating new IDs for each attempt.

## Project and validation

- `PocketClicker.xcodeproj`: checked-in Xcode project and shared scheme; no project generator or package download required.
- `PocketClicker/`: SwiftUI app, saved game model, and privacy manifest declaring app-local UserDefaults access.
- `Tests/GameStateChecks.swift`: executable Swift checks for upgrade affordability, pricing, earnings, save/load, invalid saves, limits, and reset persistence.
- `scripts/build-ipa.sh`: runs those checks, builds the Release `iphoneos` app for `arm64` with signing disabled, verifies metadata/architecture/unsigned status, then ZIPs `Payload/PocketClicker.app` as an IPA and generates its SHA-256 checksum. There is no signed archive export step.
- `.github/workflows/build-unsigned-ipa.yml`: push/manual build, read-only repository token, 20-minute timeout, and one-day artifact retention.

On a Mac with Xcode selected, `bash scripts/build-ipa.sh` performs the same build locally. It creates `dist/PocketClicker-unsigned.ipa`. On Windows, use GitHub Actions instead. The workflow performs compilation and model checks; installation, launch, layout, and interaction still need verification on your device.

No App Store upload, paid build service, Apple login, signing secret, or paid membership is used in CI.
