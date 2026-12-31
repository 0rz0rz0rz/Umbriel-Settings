# Umbriel Settings: details

The full description behind the short [README](../README.md): every feature, how saving works, theming,
the files and processes involved, and development. The plugin has its own
[details](../noctalia-plugin/umbriel-settings/DETAILS.md) for the panel.

**Contents:** [Features](#features) · [Saving safely](#saving-safely) · [Install](#install) · [Running](#running) ·
[Theming](#theming) · [Desktop settings](#desktop-settings) · [Files](#files) · [Development](#development)

## Features

### Every Umbriel setting

Pages for general, appearance, colors, animation and curves, effects, input, layout,
workspaces and keybinds, plus window, layer, workspace and security rules, outputs, scratchpads, input
devices and environment variables.

### Search

Ctrl+F searches over setting names, help text, config keys (`border_width`), rule names and shortcuts.

### Clear rows

Each row has a control, default value (“Default 2”), ⓘ help with the config key (and a button to copy it) and
↶ undo. The help explains every option value and table key (such as each anchor of a window rule's floating
position), and settings with a fixed set of values use dropdowns or toggle chips instead of text boxes. Like Noctalia's settings, a key that differs from the default shows an **Override** badge, and
**Reset** (click twice to confirm) removes the key so Umbriel's default applies. Units sit next to the number,
special values such as “Automatic” (-1) have their own switch, and a ↻ glyph marks settings that need an
Umbriel restart. **Only customized** hides settings at their default; a filter box narrows a page to the
settings whose name or key matches, and an open group can undo its unsaved edits at once.

### Home

In the app, Home shows the config file, the settings that differ from Umbriel's defaults and the latest
backups; the sidebar keeps **Customized**, **Backups** and **About** at hand and shrinks to icons in a
narrow window (widen it again to use the search box).

### Included files

A config split up with `[include]` shows the settings of its included files too, merged like Umbriel does: later
files win, rule lists add up, and the open config wins over all of them. Home lists the files (and those that are
missing or can't be read). Each page shows what they set, marked with the file it comes from and read-only:
settings with an **Included** badge, and rules, outputs, curves, variables and shortcuts in a list per file.
**Set here** copies a setting's value into the open config, where it wins; **Reset** there brings the included
value back. **Edit file** opens the included file in your editor; **Open here** (Home) opens just that file, with
only the pages and settings it has (a `keybinds.toml` shows only Keybinds) and a button back to the config that
includes it. **Show all pages** / **Show all settings**, or the switch on Home, bring the rest back to add
something new to the file. A save checks an included file on its own, so Umbriel
refuses one that uses names another file defines (such as an effect preset): edit that one in your editor.

### Undo and redo

Undo (Ctrl+Z or the save bar) steps back through unsaved edits, one action at a time (a dropped display
or a new default display is one step, however many settings it changes); **Redo** (Ctrl+Y, in the
app also Ctrl+Shift+Z) steps forward again until the next edit.

### Lists

For rules, devices and effects: edit, name, reorder, duplicate, delete; the filter also matches
values such as an app id pattern.

### Community shaders

On the Effects page: Noctalia's
[community-umbriel-shaders](https://github.com/noctalia-dev/community-umbriel-shaders) by kind, with
previews and a check on each kind with an effect in use; **Use** adds the include and the effect's selector to
your edits and replaces the effect of its kind that was on before, **Install** only adds it (to pick it per
window rule or display), **Remove all** clears a kind, and the save
puts the files in `shaders/community/` next to the config (a later save that drops them, the replaced one too,
removes them).
Nothing is downloaded until you press **Browse community shaders**. Uninstalling the app or plugin leaves
them there: to remove them by hand, delete their `shaders/community/…` entries from `[include] files`, then
the `shaders/community/` folder.

![Community shaders on the Effects page](../noctalia-plugin/umbriel-settings/screenshot-shaders.png)

### Outputs

Draws the connected displays as numbered tiles at their real size and position. Drag one by its
number onto an edge of another to place it there: displays snap to each other's center line, so two above a
main display are centered as a pair, and a corner shifts it half a display that way. The star marks the
default display (startup focus and XWayland's primary output). Click a display (or Tab to it and press
Enter) to give it a name for the overview and pick its resolution and refresh rate from the modes it
reports; looking without changing anything leaves no entry behind. **Try** saves display changes at once and
asks whether to keep them, on every page until you answer: without an answer within 15 seconds (say, a
display that shows nothing) the previous file comes back and the changes are unsaved again, also when the
panel was closed meanwhile. A small background watcher (the system's `python3`) restores the file 30 seconds
after the save even when the app was closed or Noctalia stopped (closing the app during a Try asks first),
unless the config was edited meanwhile or the session ended (logout, reboot); you get a notification either way. The page follows Umbriel as
monitors come and go.

![The Outputs page: three displays drawn to scale, the default one starred](../noctalia-plugin/umbriel-settings/screenshot-outputs.png)

### Pick from open windows and layers

**Pick from open windows** (window, workspace and security rules) and **Pick from open layers** (layer
rules) fill a rule's match with an exact pattern such as `^org\.gajim\.Gajim$`, optionally with the
window's title; the list updates as windows open and close. **Use the focused window** takes the app id of
the focused window (in the app: the one you switch to within 3 seconds).

### Names instead of typing

An animation's Curve opens a grid with a small graph per curve, your own named
Bézier and spring curves first, then all of Umbriel's built-in ones (the Animation curves page shows each curve, Umbriel's built-in ones too, as a small graph and plays it
(click the graph) next to Umbriel's easeout with a sliding dot and a growing square, optionally in slow motion; it adds ready-made examples with one
click and takes values without brackets: `0.05, 0.9, 0.1, 1` or `1.0, 900` for damping and stiffness), effect settings offer your effect presets and pools, and output settings (X11 primary
output, tablet/touch mapping, a rule's output) offer your configured and connected outputs, all still with
**Custom…**; effect settings only offer presets (and pools) of the right kind, a pool's preset names are one list per
row, a rule's workspace (a position, or a name you defined: `"4"` in quotes is the workspace named 4), scratchpad
and scrolling column offer the names you defined, and the output's workspaces setting is a choice of dynamic, a
count, names or global. Curves, presets and pools from your include files count too.
Values the system can list get a list too, with typing always possible: title/tab bar fonts (`fc-list`, the size is
kept), input device and keyboard model names, the GPU paths and PCI addresses to ignore, ICC profiles, MIME types of
the default apps, and, for a rule's match, the connected outputs and the XDG tags of open windows. A hot corner's action
opens the keybind action list. **Browse…** (a file browser of its
own, the same in the app and the panel) picks the files for includes, effect shaders (relative to the config
when inside its folder) and ICC color profiles. For
autostart commands it lists the installed apps like the default apps do (an app adds its command), with
**Browse files…** for any other program (added as its quoted path; a versioned AppImage such as `name-1.2.3-x86_64.AppImage` becomes a command that runs the
newest `name-*-x86_64.AppImage`, so updates keep autostarting).

![Animation curves: a curve plays next to Umbriel's easeout, in slow motion](../noctalia-plugin/umbriel-settings/screenshot-curves.webp)

### Cursor themes

The Theme setting (Input → Cursor) opens a list of the installed cursor themes, each with
a strip of its arrow, hand, text, busy, grab, move and crosshair shapes, plus **Refresh**.
**Browse cursor themes…** opens a store page like the Effects page's community shaders: the ~1200 X11 cursor
themes of the Pling store (gnome-look.org, store.kde.org), sorted and searchable, with previews. They are
community uploads, so a download is checked against the store's MD5, only the Xcursor images and `index.theme`
are kept and nothing from it is run. **Use** picks it; the save copies it into `~/.local/share/icons/`, where it
stays until you remove it. Every theme in your home folder and every download gets a remove button (the next
save deletes it; not the theme in use or Umbriel's default; system themes go with their package). The list is
read again each time it opens and after a save, so themes added or deleted meanwhile show up right away.

![Cursor themes: the installed ones with their shapes](../noctalia-plugin/umbriel-settings/screenshot-cursors.png)

![Browsing cursor themes of the Pling store](../noctalia-plugin/umbriel-settings/screenshot-cursor-store.png)

### Keyboard layouts

**Choose…** next to Layout, Variant and XKB options (also for input devices) picks
layouts in order, a variant for each and options from XKB's own list, and shows the active layout.

### Keybinds

In groups (a shortcut used twice shows **conflict**): build shortcuts from modifier chips or
**Record…** a key press (app only; shortcuts Umbriel already uses never reach a window), pick actions from a searchable catalog, set
repeat/locked options, and lock shortcuts against accidental changes. **Run now** (click twice) sends the
action to Umbriel once so you can see what it does; actions that end the session, close or kill the focused
window, turn screens off or enter a submap are refused. When an action takes an output, effect preset or
pool, submap, scratchpad, workspace or anchor, a list offers the choices, each argument with its own
list (`--output` too); `spawn` offers the installed apps. Workspace actions come in two forms, as in Umbriel 1.0 and
later: by name (with `--create` or `--pull`) or by position (`--index N`); a bare number is a name, so a keybind
such as `workspace-switch 3` that no workspace is named after gets a notice and a **Use --index 3** button. A keybind's submap is a list of the ones in use, or a new name. Drag groups and shortcuts by their
grip to reorder them, or move them into another group (↑/↓ buttons do the same without a mouse); the
`[keybinds]` table is saved in that order.

### Global shortcuts

Applications can register global shortcuts (push-to-talk, an overlay toggle…) with Umbriel. The **Global
shortcuts** page edits `[global_shortcuts."<application id>"] "<shortcut id>" = "<keys>"`, which replaces the
keys an application asks for. Pick an application and a shortcut from the ones Umbriel knows (`umbriel
global-shortcuts --json`: running applications are marked, earlier ones are remembered) or choose **Custom…**
and type the IDs. Write keys like `Mod+Shift+M`; an empty box disables the shortcut. Mouse buttons and the
wheel can't trigger one, and Umbriel refuses a whole config for a bad key, so the key is checked while you type.
An Umbriel that started before an update doesn't know the command: log out and back in, typing still works.

### User folders and default apps

With folder pickers, a searchable app list and per-MIME-type choices.

### Follows your theme

Noctalia, qt6ct or KDE colors (see [Theming](#theming)) and your locale's decimal separator.

### Title bars that follow Noctalia's palette

Title bars can follow Noctalia's palette at an opacity you choose ([details](#title-bar-colors)).

### About

Shows the version, the Umbriel version it is made for, which options of your Umbriel version have
no setting yet, and sets the editor for **Edit file**.

### Icon themes

Desktop → Icon theme (details under [Desktop settings](#desktop-settings)).

![Icon themes with six icons each](../noctalia-plugin/umbriel-settings/screenshot-icons.png)

![Browsing icon themes of the Pling store](../noctalia-plugin/umbriel-settings/screenshot-icon-store.png)

## Saving safely

Nothing is written until you press **Review & save** (Ctrl+S):

- The review lists every change in words, each with **Revert** and a link to its setting, and shows the file
  diff by section. With nothing to save, **Check now** validates the file as it is.
- **Check with Umbriel before writing** (on by default; `--no-validate` turns it off) runs
  `umbriel config validate` on a temporary copy. If Umbriel rejects it, nothing is written and each problem
  links to its setting. Skipped when `umbriel` isn't installed.
- **Tidy file layout** regroups the file in canonical order with section banners (may move comments). It is
  on by default only for files that already have banners; `--no-rebuild` turns it off.
- Every save or restore makes a timestamped backup (newest 10 kept, plus the one a running display **Try**
  goes back to). **Backups** compares, restores and
  deletes them; a restore is checked with Umbriel too and warns about problems. User folders, default apps
  and Noctalia's config get their own backups.
- Edits made while a save runs stay unsaved instead of being lost. If user folders save but default apps
  fail (or the other way round), only the part that failed stays pending.
- Unsaved edits are kept as a draft when you close (also on Ctrl+C or logout) and restored next time, unless the
  file changed meanwhile. Edits for another config file are kept until you open that file again.
- The window size (and maximized state) is remembered between runs.
- If the config changes on disk, it is reloaded: setting edits are kept, rule and keybind edits are dropped
  with a note. The app also notices changes to `user-dirs.dirs`, `mimeapps.list` and the icon theme's GTK/Qt/KDE
  files.
- An unexpected UI error is shown in the status bar, and the app clears any stuck “Saving…” or loading state.
- Symlinked files are refused; open the link's target instead.
- The app and the Noctalia plugin save one at a time, and a save is refused if the file changed since it was
  loaded.

## Install

There are two ways to get the app. The `umbriel` command is optional either way; with it, the app shows
defaults and ranges, checks your config before saving and compares its settings with your Umbriel version.

### Option 1: AppImage (easiest)

Download the latest `.AppImage` from the [releases](https://github.com/0rz0rz0rz/Umbriel-Settings/releases).
It bundles Python and every library, so nothing else needs to be installed; only a display **Try** (its
automatic rollback) and title bars that follow Noctalia also need the system's `python3`:

```sh
chmod +x Umbriel-Settings-*.AppImage
./Umbriel-Settings-*.AppImage
```

### Option 2: From source

You need Python 3.11 or newer, PySide6 with QtWebEngine, tomlkit and lupa. First get the code:

```sh
git clone https://github.com/0rz0rz0rz/Umbriel-Settings.git
cd Umbriel-Settings
```

Then install the dependencies with your package manager:

```sh
# Arch Linux
sudo pacman -S python pyside6 qt6-webengine python-tomlkit python-lupa

# Debian 13 or newer
sudo apt install python3 python3-pyside6.qtwidgets python3-pyside6.qtwebenginewidgets \
    python3-pyside6.qtwebchannel python3-tomlkit python3-lupa

# Fedora
sudo dnf install python3 python3-pyside6 python3-tomlkit python3-lupa
```

Package names differ between distributions. If one is missing, use a virtual environment instead; it works
everywhere:

```sh
python3 -m venv .venv
. .venv/bin/activate
pip install -r python/requirements.txt
```

To use the Noctalia plugin instead of (or next to) the app, see the plugin steps in the [README](../README.md#install).

## Running

```sh
python python/umbriel-settings.py [path/to/config.toml]
```

Without a path it opens the config used last, else `~/.config/umbriel/config.toml` (switch files at the
bottom of the home page). Options: `--config PATH`, `--no-validate`, `--no-rebuild`, `--check-schema`
(compare the app's fields with your Umbriel and exit), `--version`. Keys: Ctrl+F search, Ctrl+S review,
Ctrl+S again saves, Ctrl+Z undo and Ctrl+Y / Ctrl+Shift+Z redo (outside text fields), Alt+Left back, Esc
clears the search, cancels a shortcut recording or goes back.

Only one window runs at a time: starting the app again brings the open window to the front and opens the
config given on the command line, unless the current one has unsaved changes.

**Launch with a keybind** (in `[keybinds]` or on the Keybinds page; replace `/home/you`, quote paths with spaces):

```toml
# From a checkout (with a virtual environment, use .venv/bin/python instead of /usr/bin/python3)
"Mod+Shift+C" = "spawn /usr/bin/python3 /home/you/Applications/Umbriel-Settings/python/umbriel-settings.py"
# From the AppImage
"Mod+Shift+C" = "spawn /home/you/Applications/Umbriel-Settings-<version>-x86_64.AppImage"
# Works for any install: the desktop entry the app creates on first start
"Mod+Shift+C" = "spawn gio launch /home/you/.local/share/applications/umbriel-settings.desktop"
```

**AppImage build**: `appimage/build-appimage.sh` writes `dist/Umbriel-Settings-<version>-<arch>.AppImage`
(needs network, `python3` with `venv`, `curl`, `sha256sum`, `readelf` from binutils, and FUSE or `APPIMAGE_EXTRACT_AND_RUN=1`). Every
download is checked against the SHA-256 checksums in `appimage/` (`*.lock`, `pins.sh`) before use; after changing
`python/requirements.txt`, regenerate them with `python tools/update_appimage_pins.py`, then the license texts
in `appimage/licenses/` with `python tools/collect_licenses.py`. Parts of Qt and Python that exist only under the GPL are
left out, and the build stops if one of them is back. The desktop entry points
at the AppImage, so keep it at a stable path.

**Upgrading from `umbriel-config-gui`** (the old name): data moves to `$XDG_DATA_HOME/umbriel-settings`
automatically, and the desktop entry is replaced. By hand: point keybinds at `python/umbriel-settings.py`,
and change the Noctalia palette template's `output_path` (see below); until then the old palette file is
still read.

## Theming

The app uses the first available source and follows changes live:

1. **Noctalia's palette** (exact plugin colors). **About → Set up palette template** installs it for you
   (backing up `noctalia-config.toml`). By hand: save this as
   `~/.config/noctalia/templates/umbriel-settings-palette.conf`

   ```text
   # Written by Noctalia for Umbriel Settings; regenerated on every theme change.
   <* for name, value in colors *>
   {{ name }}={{ value.default.hex }}
   <* endfor *>
   ```

   and add to `~/.config/noctalia/noctalia-config.toml` (use full paths if your Noctalia doesn't expand
   `$XDG_CONFIG_HOME`):

   ```toml
   [theme.templates.user.umbriel_settings]
   input_path = "$XDG_CONFIG_HOME/noctalia/templates/umbriel-settings-palette.conf"
   output_path = "$XDG_CONFIG_HOME/umbriel-settings/noctalia-palette.conf"
   ```

2. **The qt6ct color scheme** (`color_scheme_path` in `~/.config/qt6ct/qt6ct.conf`, e.g. Noctalia's
   `noctalia.colors`).
3. **Your desktop's Qt palette.**

Font and corner roundness come from `font_family` and `corner_radius_scale` (0–2, like Noctalia) in
Noctalia's `[shell]` (its config, overridden by what its settings window saves in
`~/.local/state/noctalia/settings.toml`), and change live; the plugin panel follows the corner roundness too. The
app's own dialogs also follow qt6ct's style, font, icons and colors when `QT_QPA_PLATFORMTHEME` is
`qt6ct`/`qt5ct` (needed in the AppImage); `UMBRIEL_QT_THEME=none` disables that, `=qt6ct` forces it.

### Title-bar colors

Umbriel draws the title bars of server-side decorated windows (`prefer_no_csd = true`) from
`[colors.title_bar]`. On **Colors → Title bar**, **Background** and **Background unfocused** have an
**Opacity** slider (stored as the color's alpha: 0.84 → `D6`) and two buttons:

- **KDE**: Noctalia's `primary_container` (focused) / `surface` (unfocused), like KDE window decorations.
- **KDE header**: `surface_container` / `surface`, like KDE headers.

A button makes the color **follow Noctalia**: like any edit it is queued (Review shows it, Discard and Undo
drop it), and only the save starts following; from then on every palette change updates it, even with the app
closed. A fixed color or **Stop following** stops following with the next save. Each config file follows on
its own.

How it works: a Noctalia user template (`~/.config/noctalia/templates/umbriel-titlebar.toml`, entry
`umbriel_titlebar`) renders the colors to `~/.config/umbriel-settings/titlebar-colors.toml` and runs
`titlebar_apply.py`, which copies them into `[colors.title_bar]` of each following config and changes nothing
else. (An include can't do it: Noctalia's built-in umbriel template always loads `noctalia.toml` last.) It holds
the same write lock as the app and the panel, starts over when the config changed meanwhile and keeps an
owner-only backup of the config (`*.titlebar.bak`).

To stop, set a fixed color (or press **Stop following**) on every following field and save: once no config
follows, the entry, the template, the rendered colors, the script and its backups are removed (the configs keep
their last colors). Disabling the Noctalia plugin does the same for every config (uninstalling tries to, but
Noctalia may remove the plugin before it runs, so disable it first). Deleting the AppImage or checkout doesn't, so stop following first, or delete `[theme.templates.user.umbriel_titlebar]` from
`noctalia-config.toml`, `~/.config/noctalia/templates/umbriel-titlebar.toml` and `titlebar-colors.toml`,
`titlebar_apply.py` and `*.titlebar.bak` in `~/.config/umbriel-settings/` yourself.

## Desktop settings

**User folders** are stored in `$XDG_CONFIG_HOME/user-dirs.dirs`, **default apps** in the
`[Default Applications]` section of `$XDG_CONFIG_HOME/mimeapps.list` (custom desktop-file IDs work too).
Other entries and comments are kept. Folders are recorded, not created or moved.
*Audio player* and *Video player* also set less common formats (Vorbis, Opus, M4A, AAC, WMA, AIFF; MOV, AVI, MPEG,
WMV, FLV, 3GP, TS). A format saved for another app stays there if the chosen app doesn't list it, and is shown under
*Other file types*, where each can be set by itself. Until all of them agree, the role says that the apps differ.

**Icon theme** (Umbriel has no icon setting; apps take theirs from their toolkit) lists the installed icon
themes with six of their icons. Saving writes the pick into GNOME settings (`gsettings`, when installed) and
the files that exist of `~/.config/gtk-3.0/settings.ini`, `gtk-4.0/settings.ini`, `~/.gtkrc-2.0`,
`qt6ct/qt6ct.conf`, `qt5ct/qt5ct.conf` and `kdeglobals` (GTK 3's is created when no GTK file exists). Only
the theme lines change, each file is backed up first (`backups/toolkit/` in the data folder) and a symlinked
one is skipped with a warning. The trash button deletes a theme from your home folder on save; not the one
in use, a theme it builds on, or one that also holds a cursor theme. **Browse icon themes…** lists the Pling
store's icon themes (sorted and searchable, with previews, from `api.pling.com` and `images.pling.com` once
you ask) without downloading anything: **Open page** opens a theme's `www.pling.com` page in your browser
(`xdg-open`); extract the theme into `~/.local/share/icons/` and it shows up when you come back.

The **cursor theme** follows along: a save whose config sets `input.cursor.theme` also writes it (and the
size) into GNOME settings, GTK 2/3/4, `kcminputrc` and `~/.icons/default/index.theme`, where they name
another one, so GTK, Qt and X11 apps that draw their own cursor match Umbriel. Review lists it; with
“Umbriel default” these files stay as they are, and a display **Try** never touches them.

## Files

`$XDG_DATA_HOME` defaults to `~/.local/share`, `$XDG_CONFIG_HOME` to `~/.config`.

| Path | Contents |
| --- | --- |
| Your Umbriel config | Saved changes; custom keybind groups are TOML comments |
| `$XDG_DATA_HOME/umbriel-settings/` (0700, files 0600) | `gui-config-path` (last config), `configs/<id>/` (backups, rule names, keybind locks, `trial.json` while a display Try waits and `trial.result.json`), `backups/` (user folders, default apps), `noctalia-backups/`, `app-ui/` (drafts incl. `draft-other-config.json`, `run/` helper requests, cache, icons, `window.json` with the app window size), `community/` (the shader catalogue, previews and downloaded effect files), `editor-command`, `write.lock` (one writer at a time), `.migrated-v1`/`.private-v1` (one-time migrations) |
| Next to your config | `.umbriel-settings-*.toml` while `umbriel config validate` checks a save (removed afterwards); `shaders/community/` with the community shaders your config includes and `.umbriel-settings.json` (the files a save put there: only those are removed again, once unused and unchanged) |
| `$XDG_RUNTIME_DIR/umbriel-settings-<uid>.sock` (+ `.lock`) | Single instance: a second start hands over to the open window |
| `$XDG_CONFIG_HOME/umbriel-settings/` | `noctalia-palette.conf` (from Noctalia), `titlebar-colors.toml`, `titlebar_apply.py`, `*.titlebar.bak` (config before the script's last change) |
| `$XDG_CONFIG_HOME/noctalia/templates/` | `umbriel-settings-palette.conf`, `umbriel-titlebar.toml` (entries in `noctalia-config.toml`) |
| `$XDG_DATA_HOME/applications/umbriel-settings.desktop`, `…/icons/hicolor/128x128/apps/umbriel-settings.png` | Desktop entry and icon |

**Processes**: the app runs `umbriel` (`config validate`, `config schema --json`, `outputs`, `windows`,
`layers`, `keyboard-layouts`, `global-shortcuts` and `focused-window` with `--json`, `fc-list : family` for the font lists, `subscribe` for live pages, `msg` for **Run
now**), `gio launch`/your editor/`xdg-open` (also the cursor theme folder) on button press, and, for a display **Try**, a detached watcher
(the system's `python3 -I -c <umbriel_core/trial.py>`) that ends when the Try is answered or about 30 seconds
later, plus `notify-send` when it went back, and `gtk-update-icon-cache` when an icon cache in
`$XDG_DATA_HOME/icons/hicolor` is older than the app's icon. Noctalia runs `python3 titlebar_apply.py` on palette changes while
a title bar follows it. **Network**: only on request: the Effects page's community shaders from
`raw.githubusercontent.com` (catalogue, previews, effect files; checked against the catalogue's SHA-256), and the
Cursor themes page after **Browse**: `api.pling.com` (listing), `images.pling.com` (previews) and, on **Download**,
`files*.pling.com` (checked against the store's MD5); the Icon themes page only lists and previews (its **Open page**
links open in your browser). A save that picks a downloaded cursor theme writes it into
`~/.local/share/icons/<theme>/`.

The app writes the desktop entry for the install it was started from (the checkout's script or the AppImage
file), which is what the plugin's **Standalone app** button opens. With a checkout and an AppImage on one
system, the last one started wins. To keep one, add `X-Umbriel-Settings-Keep=true` to the entry: the app then
never rewrites it.

Custom icon: replace `python/umbriel_settings/assets/icon.png` with your own PNG (transparency is kept), or delete it
and add `icon.jpg`/`icon.jpeg`. The first of `icon.png`, `icon.jpg`, `icon.jpeg` that exists is used; the built-in
icon is used if none exists or the file is invalid.

## Development

```text
python/umbriel_core/               Shared logic: fields, schema, TOML edits, rules, keybinds, desktop files, backups, theme
noctalia-plugin/umbriel-settings/  lib/ ui/ pages/ (shared Luau UI), umbriel_settings.py (commands over the core),
                                   panel.luau + bar.luau (plugin), app.luau (app layout)
python/umbriel_settings/           The app: lupa runs the Luau UI (host/runtime.py), a web view draws it (host/web/)
appimage/  tools/  tests/  noctalia-plugin/tests/
```

```sh
python tools/check.py            # checks for your changed files, one line each
python tools/check.py all        # core, plugin (CPU budget, Lua/Luau parse, plugin lint, community validator),
                                 # app host (web render), schema, ruff, shellcheck
python tools/sync_plugin_core.py # after editing python/umbriel_core (the plugin bundles a copy)
```

CI runs the same checks (ruff and shellcheck once, the rest on Python 3.11, 3.12 and 3.13), except the two that need Umbriel or Noctalia installed
(schema coverage and the plugin lint; `check.py` reports those as skipped). Dependency ranges and lint
settings: `pyproject.toml`; AppImage pins: `python/requirements.txt` (checksums: `appimage/requirements.lock`). Icons: [Tabler Icons](https://tabler.io/icons)
(MIT, license in `host/web/fonts/`).
