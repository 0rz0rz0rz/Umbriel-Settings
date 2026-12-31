# Umbriel Settings

Edit your [Umbriel](https://github.com/noctalia-dev/umbriel) config, XDG user folders and default
applications without losing the comments and formatting of your files. It comes as a **standalone app**
(PySide6) and as a **[Noctalia](https://github.com/noctalia-dev/noctalia) shell plugin**. Both share the
same core and interface code; the app adds a sidebar and doesn't need Noctalia.

| Standalone app | Noctalia plugin |
| --- | --- |
| ![Home page of the standalone app](docs/home-app.png) | ![Home page of the Noctalia plugin panel](noctalia-plugin/umbriel-settings/screenshot.png) |

Everything below is the short version; **[docs/DETAILS.md](docs/DETAILS.md)** has the full descriptions, theming,
files and processes.

## Features

- **Every Umbriel setting** on its own page, plus window, layer, workspace and security rules, outputs,
  scratchpads, input devices and environment variables. Rows show the default, a help panel with the config key,
  undo, **Override** and **Reset**.
- **Split configs**: settings from `[include]` files are shown read-only with the file they come from.
- **Search** (Ctrl+F) over names, help text, config keys, rule names and shortcuts; **Undo/Redo**.
- **Outputs**: drag displays on a to-scale map, set mode and default display, and **Try** changes with an
  automatic rollback.
- **Animation curves**: every curve as a graph that plays next to Umbriel's easeout; curves are picked from a grid.
- **Community shaders** on the Effects page: browse, preview, **Use** or **Install** Noctalia's
  [community-umbriel-shaders](https://github.com/noctalia-dev/community-umbriel-shaders).
- **Cursor and icon themes**: installed themes with previews, plus the Pling store (cursor themes can be
  downloaded; icon themes are linked).
- **Keybinds** in groups with conflict marks, a key recorder (app), an action catalog and **Run now**.
- **Global shortcuts**: the keys applications' registered shortcuts use, with the IDs Umbriel knows as dropdowns.
- **Dropdowns instead of typing**: names your config defines, fonts, input devices, GPU paths, keyboard models,
  MIME types, connected outputs; **Pick from open windows/layers**, keyboard layout picker, file browser, installed-app lists.
- **User folders and default apps** (`user-dirs.dirs`, `mimeapps.list`).
- **Follows your theme** (Noctalia, qt6ct or KDE colors), including title bars that follow Noctalia's palette.

| Animation curves (plays in slow motion) | Community shaders |
| --- | --- |
| ![Animation curves: a curve plays next to Umbriel's easeout](noctalia-plugin/umbriel-settings/screenshot-curves.webp) | ![Community shaders on the Effects page](noctalia-plugin/umbriel-settings/screenshot-shaders.png) |

| Outputs | Cursor themes |
| --- | --- |
| ![Outputs: three displays drawn to scale](noctalia-plugin/umbriel-settings/screenshot-outputs.png) | ![Cursor themes with their shapes](noctalia-plugin/umbriel-settings/screenshot-cursors.png) |

| Cursor theme store | Icon themes |
| --- | --- |
| ![Browsing the Pling store's cursor themes](noctalia-plugin/umbriel-settings/screenshot-cursor-store.png) | ![Icon themes with six icons each](noctalia-plugin/umbriel-settings/screenshot-icons.png) |

## Saving safely

Nothing is written until you press **Review & save** (Ctrl+S).

- The review lists every change in words with **Revert**, and shows the diff.
- `umbriel config validate` checks a temporary copy first; if Umbriel rejects it, nothing is written
  (skipped when `umbriel` isn't installed or with `--no-validate`).
- Every save makes a timestamped backup (newest 10 kept); **Backups** compares, restores and deletes them.
- Unsaved edits survive closing as a draft; if the file changed on disk, setting edits are kept and list edits
  are dropped with a note.
- Symlinked files are refused, and the app and the plugin write one at a time.

## Install

The `umbriel` command is optional: with it the app shows defaults and ranges and checks your config before saving.

**AppImage** (bundles Python and every library): download it from the
[releases](https://github.com/0rz0rz0rz/Umbriel-Settings/releases), then `chmod +x Umbriel-Settings-*.AppImage`
and run it. It adds itself to the menu, so keep the file where it is. A display **Try** (its automatic rollback)
and title bars that follow Noctalia also need the system's `python3`.

**From source** (Python 3.11+, PySide6 with QtWebEngine, tomlkit, lupa):

```sh
git clone https://github.com/0rz0rz0rz/Umbriel-Settings.git
cd Umbriel-Settings
sudo pacman -S python pyside6 qt6-webengine python-tomlkit python-lupa   # Arch; other distributions:
# python3 -m venv .venv && . .venv/bin/activate && pip install -r python/requirements.txt
python python/umbriel-settings.py [path/to/config.toml]
```

Debian and Fedora package names, a keybind to launch it and the AppImage build: [details](docs/DETAILS.md#running).

**Noctalia plugin** (until it's in Noctalia's community plugins; needs `python-tomlkit`):

```sh
noctalia msg plugins source add umbriel-settings path /path/to/Umbriel-Settings/noctalia-plugin
noctalia msg plugins enable 0rz0rz0rz/umbriel-settings
```

Then add the **Umbriel Settings** widget to a bar (Settings → Bar). The plugin runs from the checkout, so
`git pull` updates it. Usage: [plugin README](noctalia-plugin/umbriel-settings/README.md); development:
[noctalia-plugin/README.md](noctalia-plugin/README.md).

## Run

`python python/umbriel-settings.py [config.toml]` opens the config used last, else
`~/.config/umbriel/config.toml`. Options: `--config PATH`, `--no-validate`, `--no-rebuild`, `--check-schema`,
`--version`. Keys: Ctrl+F search, Ctrl+S review/save, Ctrl+Z undo, Ctrl+Y redo, Alt+Left back, Esc clear/back.
Only one window runs at a time.

## Uninstall

If title bars follow Noctalia, switch that off in the app first.

The app adds itself to the menu when it starts. To take it out again, close it and run:

```sh
rm -f ~/.local/share/applications/umbriel-settings.desktop
rm -f ~/.local/share/icons/hicolor/128x128/apps/umbriel-settings.png
```

Then delete the AppImage or the source folder. Your Umbriel config stays as it is; its backups are in
`~/.local/share/umbriel-settings/`, so keep that folder if you may need them.

The plugin is separate: take the widget off your bar and run:

```sh
noctalia msg plugins disable 0rz0rz0rz/umbriel-settings
noctalia msg plugins source remove umbriel-settings
```

## Versions

| Item | Version |
| --- | --- |
| Umbriel Settings (app, AppImage and Noctalia plugin) | `0.5.1` |
| Made for Umbriel | `1.1.0` |
| Needs Noctalia (plugin only) | `5.4.0` or newer (plugin API 43) |
| Latest release | `0.5.1` |

The version is shared by the app, the AppImage, the plugin and the git tag (`v0.5.1`). A fix raises PATCH; new
features, a new Umbriel version or a newer plugin API raise MINOR. **About** shows the targets. Releases up to
`0.1.0-006` were named `<Umbriel version>-<build>`, all for Umbriel 0.1.0.

## Development and files

Layout, checks (`python tools/check.py`) and every file the app writes or process it starts:
[docs/DETAILS.md](docs/DETAILS.md#files). Icons: [Tabler Icons](https://tabler.io/icons) (MIT).

## License

MIT, see [LICENSE](LICENSE). The AppImage also contains software by others under their own licenses, above all **Qt, Qt
WebEngine and PySide6 under the LGPL 3**: [THIRD-PARTY.md](appimage/licenses/THIRD-PARTY.md) lists every part with its
license and source code.

> **Disclaimer:** This project was created entirely by AI.

## Related projects

- [Umbriel](https://github.com/noctalia-dev/umbriel): the Wayland compositor this app configures.
- [Noctalia](https://github.com/noctalia-dev/noctalia): the shell the plugin runs in and whose theme the app follows.
