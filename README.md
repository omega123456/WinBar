# WinBar

A Windows 11 taskbar ("Combine taskbar buttons: Never") for macOS 26, Apple Silicon. It is a background agent app with no Dock icon and no menu-bar item. It is for personal use only: it is self-signed and not sandboxed, notarized or distributed.

Requirements: Swift 6.3 Command Line Tools (Xcode is not needed) and the macOS 26 SDK.



https://github.com/user-attachments/assets/3a714b9c-d68d-4ba1-b83e-bbfac7d62a77



## One-time setup (per Mac)

1. **Move the Dock out of the way.** In System Settings → Desktop & Dock, set "Position on screen" to **Left** or **Right** and turn on **Automatically hide and show the Dock**. The bottom edge of every display belongs to WinBar. An auto-hidden Dock at the bottom would slide over the bar. The one exception is the "never appears" setup in [Optional: minimize toward the bar](#optional-minimize-toward-the-bar).
2. **Create the signing identity.** Run this in **Terminal.app**, not through Claude Code:
   ```sh
   ./scripts/make-cert.sh
   ```
   It creates the self-signed "WinBar Local Signing" code-signing identity in your login keychain. It asks for your login keychain password (hidden input) and shows a system dialog to trust the certificate. Because the identity is stable, permission grants survive rebuilds. The script is safe to re-run: it exits if the identity already exists. Check the result with:
   ```sh
   security find-identity -v -p codesigning
   ```

### Optional: minimize toward the bar

macOS's Dock draws the minimize animation and always aims it at the Dock. No setting or public API points it at another app, and uBar has the same limitation. So with the Dock on the side, minimized windows fly to the side.

To make windows shrink down into the bottom edge instead, hide the Dock at the bottom and stop it from ever appearing (the workaround uBar's developer recommends):

1. In System Settings → Desktop & Dock, set:
   - **Position on screen:** **Bottom**
   - **Automatically hide and show the Dock:** on
   - **Minimize windows using:** **Scale effect**
2. Stop the hidden Dock from ever appearing (in Terminal.app):
   ```sh
   defaults write com.apple.dock autohide-delay -float 1000 && killall Dock
   ```

Windows then shrink toward the bottom edge where WinBar sits. They land where the hidden Dock is, not on the window's own button.

This setup also works with the rest of WinBar:
- **Menus:** a hidden Dock doesn't reserve the bottom 74 pt, so right-click menus still open right on the bar.
- **Badges:** WinBar still reads them, because it reads them from the Dock even while the Dock is hidden.

You lose the Dock, but WinBar replaces it anyway.

On macOS 26 the delay only holds on desktop Spaces. The Dock still appears in Mission Control, and on full-screen Spaces when the pointer is pushed against the bottom edge. Neither is configurable. WinBar hides itself on full-screen Spaces, so nothing overlaps there.

```sh
defaults write com.apple.dock tilesize -int 1 && killall Dock
```
With auto-hide on and the tile size that small, Mission Control still reserves the Dock, but it shows up as a hairline instead of a row of icons.

To undo it:
```sh
defaults delete com.apple.dock autohide-delay && defaults delete com.apple.dock tilesize && killall Dock
```
Then move the Dock back to the side.

## Build, install and run

Production WinBar is installed from the release DMG into `/Applications/WinBar.app` and updates itself (see [Releases and updates](#releases-and-updates)). A local build is a separate development copy, **WinBar Dev**, so testing never touches production:

```sh
./scripts/build-app.sh
```

The script does the following:
1. Builds in debug mode. Debug builds compile in the dev-only behaviour: no update checks, and the event log goes to its own folder.
2. Assembles `.build/WinBar Dev.app` with bundle ID `local.winbar.dev` and executable `WinBarDev`, and signs it with "WinBar Local Signing". Pins, settings and Launch at Login are kept separately from production, because they belong to the bundle ID.
3. Quits any running WinBar, production included, because two bars can't run at the same time.
4. Installs the app to `~/Applications/WinBar Dev.app` and removes the build copy, so only one bundle with ID `local.winbar.dev` exists.
5. Launches the app.

Any extra arguments are passed on to WinBar, for example `./scripts/build-app.sh --log-events`.

To go back to production:

```sh
pkill -x WinBarDev; open /Applications/WinBar.app
```

Always launch the installed app (with the script, or with `open`). Do not run the binary directly from a terminal: macOS would check permissions against the terminal instead of WinBar.

To check the self-test of the pure logic (it exits before any UI, and a failure gives a non-zero exit status):

```sh
swift run WinBar --self-test
```

To run the full test suite with coverage in a terminal dashboard ([tdeck](https://www.npmjs.com/package/tdeck), needs Node.js 22.18 or later and pnpm):

```sh
./scripts/tdeck.sh
```

It installs tdeck if needed, runs the tests with coverage (`scripts/coverage.sh`), shows live progress, lists failures and the files below the 90% line gate, and writes `test-results/tdeck-report.json`. It fails if line coverage is below 90%.

## Permissions

On first run, macOS asks for these permissions:

- **Accessibility** (required). WinBar prompts at launch. Enable WinBar in System Settings → Privacy & Security → Accessibility. WinBar notices the grant within about a second, without a relaunch. If access is revoked later, WinBar goes back to its "needs Accessibility access" state.
- **Screen Recording** (optional, for hover thumbnails). WinBar requests it once, after Accessibility is granted. Enable it in Privacy & Security → Screen & System Audio Recording. A grant may only take effect after WinBar relaunches. If you don't grant it, everything else still works.
- **Downloads folder** (optional, for download progress). macOS asks the first time WinBar looks at `~/Downloads`. If you deny it, download progress may not appear, or may appear on the frontmost app instead of the downloading one.

WinBar Dev is a separate app to macOS, so it needs its own grants the first time. Rebuilding with `build-app.sh` then keeps them, because the signing identity does not change.

## Releases and updates

WinBar checks GitHub Releases (`omega123456/WinBar`, which must be public) at launch and then every hour. When a newer version exists, it asks whether to update now. If you accept, it downloads the zip and installs it over the running copy (wherever it is installed), but only if the download is signed with the same "WinBar Local Signing" certificate. Then it relaunches. Right-click empty bar space for **Check for Updates…** and the **Automatic Updates** toggle.

To publish a release, run this in Terminal.app with a clean working tree:

```sh
./scripts/release.sh
```

It bumps the version in `Info.plist`, writes the release notes to `.github/release-body.md`, runs a release build and the self-test, commits, tags `vX.Y.Z` and pushes. The tag triggers `.github/workflows/release.yml`, which builds on `macos-26`, signs with the same identity and attaches `WinBar-X.Y.Z.dmg` (manual install: open it and drag WinBar to Applications) and `WinBar-X.Y.Z.zip` (used by the updater) to the release. The app is self-signed, so the first launch from a downloaded DMG is blocked by Gatekeeper: allow it once in System Settings → Privacy & Security → **Open Anyway**. A nightly workflow keeps only the newest 5 releases.

One-time repository secrets:
1. In Keychain Access, export "WinBar Local Signing" (certificate and private key) as a `.p12`. Then:
   ```sh
   base64 -i WinBar.p12 | gh secret set APPLE_CERTIFICATE
   gh secret set APPLE_CERTIFICATE_PASSWORD   # the .p12 export password
   gh secret set KEYCHAIN_PASSWORD            # any random string (temporary CI keychain)
   gh secret set RELEASE_CLEANUP_TOKEN        # token with contents: write, for the cleanup workflow
   ```

## Event log (diagnostics)

Launch with `--log-events` to append millisecond-timestamped plain-text lines to:

```
~/Library/Logs/WinBar/events.log        # production
~/Library/Logs/WinBar Dev/events.log    # WinBar Dev
```

The file is cleared at each launch and removed when WinBar starts without the flag. It contains window titles and app names in clear text. To read it:

```sh
./scripts/build-app.sh --log-events
tail -f ~/Library/Logs/WinBar\ Dev/events.log
```

The log is a file rather than the unified log for two reasons: the Claude Code sandbox blocks `/usr/bin/log`, and zsh has its own built-in `log` command.

## Claude Code sandbox note

SwiftPM only works outside the Claude Code Bash sandbox. `.claude/settings.local.json` excludes `swift build`, `swift run`, `swift package` and `./scripts/build-app.sh` from the sandbox. The exclusion only applies when the whole command is one of these, so don't pipe or chain them (no `|`, `&&` or `cd … &&`). `make-cert.sh` is interactive, so run it in Terminal.app.

## Copying to another Mac

You have two options:

- **Install the release (recommended).** Download the latest `WinBar-X.Y.Z.dmg` from GitHub Releases and drag WinBar to Applications. It then updates itself. A local `build-app.sh` build is WinBar Dev, not production.
- **Copy the app.** Copy `/Applications/WinBar.app` to the other Mac's `/Applications`, clear the quarantine attribute, then open it:
  ```sh
  xattr -dr com.apple.quarantine /Applications/WinBar.app
  open /Applications/WinBar.app
  ```
  The other Mac does not trust this Mac's certificate. Permissions granted there may need re-granting after you copy a new build.

On each Mac, also move the Dock to the side (setup step 1) and grant the permissions.
