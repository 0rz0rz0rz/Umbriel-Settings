# Umbriel Settings for Noctalia

A Noctalia 5 plugin that edits your whole Umbriel configuration, XDG user folders and default apps from a
shell panel. The standalone app runs the same interface code (`lib/`, `ui/`, `pages/`) with a sidebar
(`app.luau`) and the same core (`python/umbriel_core`), so both edit the config the same way and share
backups, rule names and keybind locks.

Requirements and usage: [plugin README](umbriel-settings/README.md); files, processes and network: [DETAILS](umbriel-settings/DETAILS.md). This page covers
running it from a checkout and developing it.

| Item | Version |
| --- | --- |
| Plugin (same as the app) | `0.3.0` |
| Made for Umbriel | `0.1.0` |
| Needs Noctalia | `5.4.0` or newer (plugin API 43) |

## Run from a checkout

```sh
noctalia plugins lint /path/to/Umbriel-Settings/noctalia-plugin/umbriel-settings
noctalia msg plugins source add umbriel-settings path /path/to/Umbriel-Settings/noctalia-plugin
noctalia msg plugins enable 0rz0rz0rz/umbriel-settings
noctalia msg panel-toggle 0rz0rz0rz/umbriel-settings:main
```

Then add the `0rz0rz0rz/umbriel-settings:settings` widget to a bar. After changing `plugin.toml`, run
`noctalia msg config-reload`.

## Development

| Part | Used by |
| --- | --- |
| `lib/`, `ui/`, `pages/` (UI), `umbriel_settings.py` (helper) | plugin and app |
| `panel.luau`, `bar.luau`, `plugin.toml` | plugin |
| `app.luau` (not in `plugin.toml`, so Noctalia never loads it) | app |
| `umbriel_core/` (copy of `python/umbriel_core`: edit the original, then run `tools/sync_plugin_core.py`) | plugin |

How it works:

- The panel writes a JSON request file, runs `python3 -Xpycache_prefix=<data>/pycache umbriel_settings.py <command> --request F --response G`
  and reads the response file; the app calls the same commands in-process.
- Commands that write (save, restore, trial-end, desktop-save, titlebar-cleanup, …) hold `write.lock` in the shared
  data directory (waits up to 15 s; write commands get a 60 s timeout; reads that parse the config 20 s; commands
  that ask Umbriel 12 s; downloads 60 s). The Try watcher and the title-bar script take the same lock. Once a file
  is written, later failures are reported as `warnings`.
- **Try**: `save` with `trial` starts a detached watcher (`umbriel_core/trial.py`) before writing and records the
  backup, tried revision and deadline right before the write; Keep (`trial-end`) or Go back (`restore` with
  `trial`) claims the token, else the watcher restores the backup and records `trial.result.json`.
  `delete-backups` keeps that backup while the token is pending (`trial.pending_backup`).
- **Title bars**: following travels as a `follow` intent on `colors.title_bar.*` changes; only `save` applies it.
  `onExit` (disable; uninstall best effort) runs `titlebar-cleanup`.
- **Community shaders** (`pages/shaders.luau`, `umbriel_core/community_shaders.py`): `shaders`, `shader-previews`
  and `shader-prepare` only touch the private cache; `save` installs what the config includes (manifest, files,
  then config) and sweeps what it no longer uses (never during a Try); `restore` reinstalls what a backup includes.
- **Live refresh** is a long poll (`wait-live` runs `umbriel subscribe`, answers on the first change or after
  25 s). Noctalia runs at most 8 commands per plugin, so `lib/shell.luau` keeps one poll per event set and two at most.
- Shared UI code must parse as both Luau and Lua 5.4 (the app runs it with lupa), stay within Noctalia's 25 ms
  per-callback CPU budget, and use only the API the app host implements (`python/umbriel_settings/host/api.py`).

```sh
python tools/check.py plugin host   # plugin tests, Lua/Luau parse, plugin lint, community validator, app host tests
```

`test_panel.py` drives `panel.luau`, `app.luau` and `bar.luau` under plain `lua` with a mocked Noctalia API
(`tests/harness.lua`) and real helper output (`panel_test.lua`, `state_test.lua`, `app_test.lua`, `outputs_test.lua`,
`bar_test.lua`, `budget_test.lua`; shared Python fixtures in `tests/support.py`); live rendering and the real CPU budget need a
running Noctalia. One test file: `python tools/check.py test_panel`.
