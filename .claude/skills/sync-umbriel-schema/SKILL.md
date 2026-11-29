---
name: sync-umbriel-schema
description: "Use when Umbriel was updated or the GUI may be out of date: compare GUI fields with the installed Umbriel schema, add missing options, remove stale ones, and update the version."
---

# Sync the GUI with the installed Umbriel schema

1. `umbriel --version` to see the installed version.
2. `python tools/check.py schema` (or `python python/umbriel-settings.py --check-schema` for the full list) shows unsupported options, stale GUI fields and option values without help (a new enum value needs a line in `VALUE_HELP`, `umbriel_core/help_values.py`; a schema value that is typed rather than picked goes in `WITHOUT_VALUE_HELP`).
3. For each unsupported option, find a sibling field with `grep -n "<sibling path>" python/umbriel_core/fields.py` and add a new `F(...)` entry next to it in the same group (see `F` in `umbriel_core/fields.py`). Use `umbriel config schema --json` for the option's type, default and range, and the comment next to the key in `/usr/share/umbriel/config.toml` or Umbriel's `docs/user/*.md` (its source repo, or the clone an AUR helper keeps: `git show HEAD:docs/user/<page>.md`) for help text (see `add-setting-field`). The Umbriel version string can stay the same while the build hash in `umbriel --version` changes and adds options.
4. Remove or rename stale fields flagged by the check. Keep keybind actions in `umbriel_core/actions.py` in step with the schema.
5. Re-run the check until it reports `0 unsupported option(s), 0 stale GUI field(s), 0 value(s) without help`, then run `python tools/sync_plugin_core.py` and `python tools/check.py core plugin host schema`. Both frontends pick the fields up from the core.
6. If the Umbriel version changed, set `UMBRIEL_VERSION` in `python/umbriel_core/meta.py` and the **Made for Umbriel** rows of the three READMEs (`README.md`, `noctalia-plugin/README.md`, `noctalia-plugin/umbriel-settings/README.md`), then sync the core. Leave `__version__` alone: the next release raises MINOR (`build-appimage`).

Do not read `umbriel_core/fields.py` whole. Work from grep hits and short view ranges.
