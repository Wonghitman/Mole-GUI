**English** · [简体中文](README.zh-CN.md)

<div align="center">

<img src="docs/icon.png" width="112" alt="Burrow icon" />

# Burrow

**Monitor your Mac from the menu bar and preview what a cleanup will change.**

A free, open-source SwiftUI app powered by [Mole](https://github.com/tw93/Mole). Requires Apple silicon and macOS 26 or later.

[![Latest release](https://img.shields.io/github/v/release/Wonghitman/Mole-GUI?color=16786c)](https://github.com/Wonghitman/Mole-GUI/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/Wonghitman/Mole-GUI/total?color=236c99)](https://github.com/Wonghitman/Mole-GUI/releases)
[![GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-2fa37a)](LICENSE)

**[Download Burrow.dmg](https://github.com/Wonghitman/Mole-GUI/releases/latest/download/Burrow.dmg)** · [Release notes](https://github.com/Wonghitman/Mole-GUI/releases/latest) · [SHA-256 checksums](https://github.com/Wonghitman/Mole-GUI/releases/latest/download/SHA256SUMS.txt)

</div>

## Features in this fork

[Wonghitman](https://github.com/Wonghitman) maintains this community fork of [khan-umirzakoff/Mole-GUI](https://github.com/khan-umirzakoff/Mole-GUI). Burrow is independent of the Mole project.

**New in v0.5.2** — Import a local JSON translation pack from **Settings → Language → …**. You can translate Burrow without rebuilding it or modifying the signed app.

<img src="docs/settings-en.png" width="840" alt="The language pack menu next to the language selector in Settings" />

### Create and use a language pack

1. Choose **Export translation template…** in the **…** menu. Open the UTF-8 JSON file in a text editor. Set `language` to the display name and `locale` to a language tag such as `ja`, `fr-CA` or `zh-Hant`.
2. Translate the values on the right. Keep the English keys unchanged. Keep each numbered placeholder exactly once when present. You can reorder them. A partial pack can be as small as this example.

```json
{
  "language": "日本語",
  "locale": "ja",
  "translations": {
    "Settings": "設定",
    "Language": "言語",
    "Upload {0}, download {1}": "下り {1}、上り {0}"
  }
}
```

3. Choose **Import language pack…** and select your file (up to 1 MiB). Burrow selects the imported language. Reimport to update it and confirm replacement for the same locale. Only import trusted translations because they can change confirmation prompts.
4. Use **Open language folder** to see the installed copies or **Remove language pack** to delete one. Burrow stores packs in `~/Library/Application Support/Burrow/Languages/` across app upgrades. Removing the active pack restores System. The original file you imported from another folder stays intact.

**System** is the default. Burrow checks your Mac’s first preferred language. English and Simplified Chinese use built-in translations. Other languages use a matching installed pack or fall back to English. Manual selection overrides System. Blank or missing translations use English. Unknown keys are ignored. A pack needs at least one recognized, nonblank translation. Raw Mole output and macOS dialogs may use their own language.

### Monitoring and maintenance

| Feature | How it works |
| --- | --- |
| Menu bar | Toggle CPU usage, memory usage, network speeds, CPU temperature and fan speed individually. Hide all five to show just the icon. |
| Status panel | Click the menu bar to see available space, health, load, caches, leftovers and old installers. Click a card for details. |
| Appearance and startup | Choose Minimal or Dot matrix and light, dark or system appearance. Optionally start at login and get a reminder to review leftovers after removing an app. |
| Mole engine | Burrow prefers a working Homebrew installation of Mole and falls back to its bundled copy if required files are missing. The sidebar and Settings show the active source and version. |
| Update alerts | Check for Mole updates at launch and see available updates in the window and menu bar panel. Upgrade Homebrew Mole from Settings. |

CPU temperature averages readable sensors. Fan speed shows the highest RPM. A dash means no reading is available. The health score appears after the first complete sample, usually about two seconds. Available space includes storage macOS estimates it can reclaim.

## Install and verify

1. Download `Burrow.dmg` and `SHA256SUMS.txt` from the [same release](https://github.com/Wonghitman/Mole-GUI/releases/latest).
2. In Terminal, check that the command below prints `Burrow.dmg: OK`. If verification fails, stop and download both files again.

   ```bash
   cd ~/Downloads
   grep '  Burrow.dmg$' SHA256SUMS.txt | shasum -a 256 -c -
   ```

3. Quit Burrow, open the disk image and drag Burrow into Applications. This fork shares the upstream app’s name and bundle identifier. Back up any previous copy you want to keep.
4. This build is ad hoc signed and has no Apple notarization. If macOS blocks it, verify the source and checksum before looking for **Open Anyway** in **System Settings → Privacy & Security**.

When switching from upstream or an earlier local build, install this fork’s DMG once to use its update feed.

## Update Burrow and Mole

- **Burrow** — Since v0.5.0, **Burrow → Check for Burrow Updates…** uses this fork’s Sparkle feed. Automatic checks and installations are off by default. Sparkle uses the release assets `Burrow.zip` and `appcast.xml`.
- **Homebrew Mole** — Under **Settings → About Burrow**, select **Check for updates**, then **Update Mole**. Wait for active scans and cleanup tasks to finish. Burrow runs `brew upgrade --formula mole` and reads the installed version again.
- **Bundled Mole** — Homebrew is optional. Burrow can check the upstream version and ships bundled engine updates with the app.

**Settings → Startup and background → Check for Mole updates at launch** is on by default. It queries Homebrew or GitHub depending on the engine. Installation requires a click. Manual checks remain available if you turn this off.

## Cleanup and maintenance

| Page | Tasks |
| --- | --- |
| Overview | Review storage, health, CPU, memory, battery, network and busy processes. |
| Clean | Preview caches and logs by category before running `mo clean`. |
| Uninstall | Select multiple apps, preview related files and review caches, logs and preferences left by removed apps. |
| Optimize | Review diagnostics and maintenance steps. Optional Finder thumbnail and icon cache refreshes need no repeated runs. |
| Disk Map | Explore folders in a treemap, reveal files in Finder or move selections to the Trash. |
| Projects | Review build artifacts by project and remove individual folders or use Mole for bulk cleanup. |
| Installers | Find old DMG, PKG, ISO and XIP files and move selected files to the Trash. |
| Slim Apps | Review Intel code in universal apps and choose which apps to slim. |
| History | Inspect past tasks and changes. |
| Settings | Manage protected paths, project folders, Touch ID, language, appearance, startup and menu bar options. |

Mole applies its own protections and permission checks to cleanup, uninstall, optimization, slimming and bulk build removal. Burrow moves selected installers, individual build folders and Disk Map selections to the Trash. **Check the preview carefully before permanent deletion or app slimming.**

Scans continue when you switch pages. Burrow keeps previous results and refreshes missing or stale results (over six hours old) as needed at launch or on activation. Follow progress, respond to prompts and open logs in the window.

## Keyboard shortcuts

| Keys | Action |
| --- | --- |
| ⌘1 through ⌘9 | Navigate in sidebar order |
| ⌘, | Open Settings |
| ⌘R | Rescan or stop a supported scan |
| ⌘F | Search apps on the Uninstall page |
| Esc | Clear the selection or dismiss a prompt |
| Return | Confirm the highlighted option |

## Local data and removal

Burrow caches scans in `~/Library/Caches/uz.khan.burrow`. Mole stores configuration, caches and logs in `~/.config/mole`, `~/.cache/mole` and `~/Library/Logs/mole`.

To remove Burrow, disable login startup, quit the app and move it to the Trash. A separate Homebrew installation of Mole remains available. Keep its configuration and logs if you still use Mole in Terminal.

## Build from source

Install Xcode Command Line Tools on an Apple silicon Mac. The first build needs network access to fetch Sparkle.

```bash
git clone https://github.com/Wonghitman/Mole-GUI.git
cd Mole-GUI
swift build
swift test
scripts/bundle.sh
scripts/dmg.sh
```

The outputs are `build/Burrow.app` and `build/Burrow.dmg`. If Command Line Tools cannot find the Swift Testing plugin, run

```bash
swift test -Xswiftc -plugin-path -Xswiftc /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing
```

After editing English `tr` literals, run `python3 scripts/translation-keys.py` to refresh the export template.

Use `swift run Burrow -startPage settings` to open Settings directly. See [Vendor/mole](Vendor/mole) and its [version](Vendor/mole/VERSION) for the bundled engine. Configure your own update feed and signing keys before distributing a fork.

## Credits and license

Thanks to the [Burrow contributors](https://github.com/khan-umirzakoff/Mole-GUI) and [tw93 and the Mole contributors](https://github.com/tw93/Mole). Distributed under [GPL-3.0](LICENSE). The bundled `analyze-go` and `status-go` binaries correspond to [Mole V1.65.0](https://github.com/tw93/Mole/tree/V1.65.0).
