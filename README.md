<img src="docs/icon.png" width="128" align="right" alt="">

# Pencere Düzeni

A small macOS menu bar app that remembers where your windows go for each display setup. Plug in a monitor, or unplug it, and your windows return to the places you saved for that setup, including full-screen ones.

The name is Turkish for "window layout". The app is in English and Turkish. [Türkçe README](README.tr.md)

## Install

1. Download the `.dmg` from [Releases](https://github.com/mezamorta/pencere-duzeni/releases/latest), open it and drag **Pencere Düzeni** onto **Applications**.
2. Open it from Applications. macOS blocks the first launch because the app is not notarized by Apple. Close the warning, go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway** ([Apple's instructions](https://support.apple.com/en-us/102445)).
3. Allow it in **System Settings → Privacy & Security → Accessibility**. macOS requires this for any app that moves other apps' windows.

Requires macOS 13 or later. If you would rather not run an unsigned download, [build it yourself](#build-from-source).

After installing a new version you have to allow Accessibility access again. If the switch is already on but the app says it has no access, remove it from the list with **−** and add it again.

## Use

1. Arrange your windows the way you want them.
2. Click the menu bar icon and choose **Save this layout**. Do this once for each display setup.

When the displays change, the app waits about 3 seconds, applies the matching layout, then checks once more. **Apply now** does it on demand. If it doesn't know the setup, it leaves your windows alone and offers to save a layout.

- **Watched apps:** only the apps you tick are saved and moved. VS Code, Chrome and Safari are ticked at first.
- **Update layout to current windows:** overwrites the layout for this setup. Apps and VS Code folders that are closed at that moment keep their old place.
- **Start at login** is off until you turn it on.

## How windows are matched

- **Displays** are recognised by their ID, or by name and resolution if the ID has changed. If a display's resolution changes, positions are scaled.
- **VS Code** windows are matched by folder name. Folders that aren't in the saved layout are left alone.
- **Chrome** windows are matched by profile. Chrome instances started by automation tools (`--headless`, `--remote-debugging-*`, `--user-data-dir`, `--enable-automation`) are ignored.
- **Other apps** are matched by window number, then in order.

## Limits

- It doesn't save which Space a window is on; macOS has no public way to do that.
- Minimized windows are left alone.
- An app opened after the layout was applied isn't placed automatically. Use **Apply now**.
- If you use VS Code profiles, the profile name hides the folder name in the window title. List your folders under `etiketler` (below) to fix that.
- It finds windows on other Spaces through private macOS functions, so a macOS update could break that part.

**Tested on:** Apple silicon, macOS 27.3. The Intel build and older macOS versions are untested, and so are closed-lid use, changes during sleep and Start at login. Reports are welcome.

## Privacy

The app makes no network connections. Layouts and the log stay in `~/Library/Application Support/Pencere Duzeni/`. They can contain folder names and Chrome profile names, which may include your email address, so check them before attaching them to an issue.

## Settings file

`duzenler.json` in that folder has two settings that aren't in the menu. Quit the app before editing it.

| Key | Meaning |
|---|---|
| `etiketler` | Display names for VS Code folders, e.g. `{"my-repo": "Work"}` |
| `basligaGore` | Bundle IDs of apps whose windows are told apart by the folder name at the end of the title, as in VS Code |

## Build from source

Needs the Xcode Command Line Tools (`xcode-select --install`).

```sh
./kur.sh        # build, install to /Applications, open
./derle.sh      # build only, into build/
./paketle.sh    # build the .dmg
```

Code comments and identifiers are in Turkish. `kaynak/Cekirdek.swift` handles displays, windows, saving and applying; `kaynak/main.swift` is the menu and the command line (`--ekranlar` lists displays, `--listele` windows, `--kaydet` saves, `--uygula` applies).

`test/dene.sh hizli` saves, scatters and restores dummy windows. `test/dene.sh` does the same while plugging and unplugging a virtual display. The terminal needs Accessibility access for both.

## License

[MIT](LICENSE)
