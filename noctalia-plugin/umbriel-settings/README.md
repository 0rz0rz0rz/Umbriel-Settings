# Umbriel Settings

Edit your whole Umbriel configuration from a Noctalia panel without losing the comments and formatting of
your config: every setting page, window/layer/workspace/security rules, outputs, scratchpads, input devices,
effects, animation curves, environment variables and keybinds, plus XDG user folders and default apps.
The same interface also runs as a standalone app: see the
[Umbriel-Settings repository](https://github.com/0rz0rz0rz/Umbriel-Settings).

![Home page of the Umbriel Settings panel](screenshot.png)

This page is the short version. **[DETAILS.md](https://github.com/0rz0rz0rz/Umbriel-Settings/blob/main/noctalia-plugin/umbriel-settings/DETAILS.md)** describes every page and lists what the plugin reads, writes,
runs and downloads.

## Plugin

| Field | Value |
| --- | --- |
| ID | `0rz0rz0rz/umbriel-settings` |
| Entries | Bar widget: `settings`; panel: `main` |
| Version | `0.5.0` |
| Made for Umbriel | `1.1.0` |
| Needs Noctalia | `5.4.0` or newer (plugin API 43) |

## Requirements

- Noctalia 5.4.0 or newer (plugin API 43) and `python3` 3.11+ (runs the bundled helper).
- `python-tomlkit`: edits the config while keeping its formatting. Without it the panel says what to
  install; user folders and default apps still work.
- `umbriel` on `PATH`: defaults, ranges, validation before saving, the **Outputs** display arrangement and
  mode lists, **Pick from open windows/layers**, **Use the focused window**, live refresh (`umbriel subscribe`)
  and **Run now**.
  Without it settings can still be edited, but aren't checked before writing.
- Optional: `gio` (open the standalone app), `xdg-open` or an
  editor command set under **About** (**Edit file**; `xdg-open` also opens the cursor theme folder), and `notify-send` (the message when a display **Try**
  went back on its own while the panel was closed). Buttons explain what's missing.
- Optional: `fc-list` (fontconfig: the font lists; without it fonts are typed by hand) and `gsettings` (GNOME
  apps get the icon and cursor theme; without it only the GTK/Qt/KDE files are written).
- Optional: internet access for **Community shaders** (Effects page) and the **Cursor/Icon theme** stores, only when
  you browse or download them.

## Usage

Add the **Umbriel Settings** widget (`settings`) to a bar from Noctalia's Settings → Bar: it toggles the
panel and turns your accent color while edits are unsaved. Or toggle the panel from a terminal or script:

```sh
noctalia msg panel-toggle 0rz0rz0rz/umbriel-settings:main
```

**Open with a keybind**: the plugin adds no shortcut of its own; bind the command in Umbriel, under
`[keybinds]` in your config or as a `spawn` action on the panel's Keybinds page (pick a free combo):

```toml
[keybinds]
"Mod+Shift+S" = "spawn noctalia msg panel-toggle 0rz0rz0rz/umbriel-settings:main"
```

## Highlights

- **Home**: search, a card per page with customized/unsaved counts, and a list of every customized setting.
- **Setting rows**: default value, ⓘ help with the config key, undo, **Override** badge and two-click **Reset**.
- **Split configs**: settings from `[include]` files are shown read-only with the file they come from.
- **Rules, devices and effects** as lists; **Pick from open windows/layers** fills a rule's match.
- **Outputs**: drag displays on a to-scale map, pick mode and default display, **Try** with an automatic rollback.
- **Animation curves**: graphs that play next to Umbriel's easeout; curve settings pick from a grid.
- **Community shaders** (Effects page): browse, preview, **Use** or **Install**; files land next to your config on save.
- **Cursor and icon themes** with previews and the Pling store (cursor themes download, icon themes link).
- **Keybinds** in groups with conflict marks, an action catalog and **Run now**; **Global shortcuts** (the keys of
  applications' registered shortcuts); user folders and default apps.
- **Dropdowns** for names the config defines and values the system lists (fonts, devices, GPUs, MIME types…); typing always works.
- **Title-bar colors** that follow Noctalia's palette (Colors → Title bar).

| Animation curves | Community shaders |
| --- | --- |
| ![Animation curves: a curve plays next to Umbriel's easeout, in slow motion](screenshot-curves.webp) | ![Community shaders on the Effects page](screenshot-shaders.png) |

| Outputs | Cursor themes |
| --- | --- |
| ![Outputs: three displays drawn to scale](screenshot-outputs.png) | ![Cursor themes with their shapes](screenshot-cursors.png) |

| Cursor theme store | Icon themes |
| --- | --- |
| ![Browsing the Pling store's cursor themes](screenshot-cursor-store.png) | ![Icon themes with six icons each](screenshot-icons.png) |

Nothing is written until **Review & save** (Ctrl+S, again to save): the review lists every change with
**Revert**, shows the diff and runs `umbriel config validate` first. Unsaved edits survive closing the panel as
a draft. Keys: Ctrl+F search, Ctrl+S review/save, Ctrl+Z undo, Ctrl+Y redo, Alt+Left back, Esc close.

## Settings

| Setting | Type | Default | Description |
| --- | --- | --- | --- |
| `display` | `select` | `icon` | What the bar widget shows: `icon`, `icon_text` or `text`; the icon (the text in `text`) takes the accent color while edits are unsaved. A vertical bar always shows only the icon. |
| `icon` | `select` | `moon-stars` | The bar widget's icon: `settings`, `settings-2`, `settings-cog`, `adjustments-horizontal`, `adjustments-cog`, `tool`, `tools`, `moon`, `moon-stars`, `moon-2` or `home-cog`. Unknown values fall back to `moon-stars`. |

## Troubleshooting

- **"python3 was not found"**: install Python 3.11+ so `python3` is on the `PATH` Noctalia was started with.
- **"Python's tomlkit module is missing"**: install `python-tomlkit` (or `pip install --user tomlkit`) and
  reopen the panel. User folders and default apps work without it.
- **"The umbriel command was not found; the config was not validated"**: the panel can't find `umbriel` on
  Noctalia's `PATH`, so it shows no defaults or ranges and can't check the file before saving. Fix the
  `PATH` Noctalia is started with.
- **"… is a symlink; edit its target directly"**: the plugin never writes through a symlinked config,
  `user-dirs.dirs`, `mimeapps.list` or GTK/Qt settings file (a symlinked one is skipped with a warning). For the config, enter the link's target path on Home instead.
- **Rule, curve or keybind edits disappeared**: the config changed on disk while they were unsaved (another
  editor, the app, a dotfile sync). Setting edits are kept; list edits are dropped so they can't overwrite
  the new file.
- **Widget or panel missing after an update**: run `noctalia msg config-reload`. Errors from the helper are
  shown in the panel; Noctalia's own log is `~/.cache/noctalia/noctalia.log`.

## Notes

Full list with paths and mechanics: [DETAILS.md](https://github.com/0rz0rz0rz/Umbriel-Settings/blob/main/noctalia-plugin/umbriel-settings/DETAILS.md#notes).

- **Files read**: the Umbriel config (last chosen, else `~/.config/umbriel/config.toml`), `user-dirs.dirs`,
  `mimeapps.list`, `.desktop` files, qt6ct/KDE color files, icon and cursor theme settings and folders, XKB's
  `rules/evdev.lst`, `noctalia-config.toml`, and the files your config includes.
- **Files written** (atomically, symlinks refused, a timestamped backup first): only on **Save**, **Try**,
  **Restore** and the Try's rollback: the Umbriel config (validated), `user-dirs.dirs`, `mimeapps.list`; with an icon
  or cursor theme pick, `gsettings` and the theme lines of the GTK/qt5ct/qt6ct/KDE files that exist. Backups, rule
  names, keybind locks and caches live in `$XDG_DATA_HOME/umbriel-settings/` (0700), drafts and helper request
  files in Noctalia's plugin data directory. `umbriel config validate` runs on a temporary copy next to the config.
- **Community shaders and cursor themes** are copied next to your config (`shaders/community/`) or into
  `~/.local/share/icons/` only when you save, and only files the plugin listed itself are ever removed again.
- **Title bars that follow Noctalia** (only after you pick **KDE** / **KDE header** and save): a Noctalia user
  template and entry, and `~/.config/umbriel-settings/titlebar_apply.py`, which edits only `[colors.title_bar]`.
  Disabling the plugin removes them; uninstalling tries to, so disable first.
- **Processes**: `python3 umbriel_settings.py <command>`; `umbriel` (`config validate`, `config schema --json`,
  `outputs`, `windows`, `layers`, `keyboard-layouts`, `subscribe`; on button press `focused-window`, `msg`);
  `gio launch`, `xdg-open`, your editor command and `notify-send` on request; a detached watcher (system
  `python3`) while a display **Try** waits; Noctalia runs `titlebar_apply.py` on palette changes while a title bar follows it.
- **Network**: only on request, from the Effects page (`raw.githubusercontent.com`, checked against the
  catalogue's SHA-256) and the cursor/icon theme pages (`api.pling.com`, `images.pling.com`; downloads from
  `files*.pling.com`, checked against the store's MD5). Skipped in Noctalia's offline mode. Nothing else.
- **On uninstall** `$XDG_DATA_HOME/umbriel-settings/`, the drafts, community shaders and installed cursor themes
  stay; how to remove them by hand is in [DETAILS.md](https://github.com/0rz0rz0rz/Umbriel-Settings/blob/main/noctalia-plugin/umbriel-settings/DETAILS.md#notes).

The panel's look follows Noctalia's colors, font and **Corner roundness**. `umbriel_core/` is the config library
shared with the standalone app, bundled so the plugin works alone; MIT License, see `LICENSE`.
