"""Shortcut overrides for applications: `[global_shortcuts."<application id>"] "<shortcut id>" = "<chord>"`.

An application registers shortcuts with the compositor; this table overrides their keys by exact application ID
and shortcut ID. An empty chord disables a shortcut. Umbriel refuses the whole configuration for a bad entry, so
the rules below mirror its loader; `umbriel config validate` stays the final check.
"""

import tomlkit

from .tomlops import MISSING, delp, getp, py

EDITOR_ID = "global_shortcuts"
PATH = ("global_shortcuts",)
MAX_ID_BYTES = 256
MODIFIERS = {"mod", "shift", "ctrl", "control", "alt", "super", "logo", "win"}
POINTER_KEYS = {"wheelup", "wheeldown", "wheelleft", "wheelright",
                "mouseleft", "mouseright", "mousemiddle", "mouseback", "mouseforward"}


def check_id(kind, value):
    """`value` is a usable application or shortcut ID: non-empty text of at most 256 bytes."""
    if not isinstance(value, str) or not value.strip():
        raise ValueError(f"Enter the {kind} ID.")
    if len(value.encode("utf-8")) > MAX_ID_BYTES:
        raise ValueError(f"The {kind} ID can be at most {MAX_ID_BYTES} bytes.")
    return value


def check_chord(chord):
    """The chord as stored: "" (the shortcut is disabled) or modifiers plus exactly one keyboard key."""
    if not isinstance(chord, str):
        raise ValueError("The key must be text, or empty to disable the shortcut.")
    chord = chord.strip()
    if not chord:
        return ""
    if any(character.isspace() for character in chord):
        raise ValueError(f'"{chord}" is not a key combination: write it like Mod+Shift+M, without spaces.')
    parts = chord.split("+")
    if any(not part for part in parts):
        raise ValueError(f'"{chord}" is not a key combination: write it like Mod+Shift+M.')
    keys = [part for part in parts if part.casefold() not in MODIFIERS]
    if not keys:
        raise ValueError(f'"{chord}" only has modifiers: add a key, like Mod+Shift+M.')
    if len(keys) > 1:
        raise ValueError(f'"{chord}" has more than one key: use modifiers plus one key.')
    if keys[0].casefold() in POINTER_KEYS:
        raise ValueError(f'"{chord}": mouse buttons and the wheel can\'t trigger an application shortcut.')
    return chord


def rows(doc):
    """[[application, [[shortcut id, chord], ...]], ...] in file order; anything that isn't a text chord in a
    table of tables is left out (Umbriel would refuse such a file anyway)."""
    table = getp(doc, PATH)
    if table is MISSING or not isinstance(table, dict):
        return []
    found = []
    for application, shortcuts in table.items():
        if not isinstance(shortcuts, dict):
            continue
        items = [[str(shortcut), py(chord)] for shortcut, chord in shortcuts.items() if isinstance(py(chord), str)]
        found.append([str(application), items])
    return found


def apply_op(doc, op):
    """`set {name: application, key: shortcut id, value: chord[, from_key]}` adds or changes a shortcut (from_key:
    the id it had, for a rename inside the same application); `remove {name[, key]}` drops one shortcut, or the whole
    application without a key. Emptied tables are removed so the file doesn't keep `[global_shortcuts."x"]` husks."""
    kind = op.get("op")
    if kind == "remove":
        _remove(doc, op.get("name"), op.get("key"))
        return
    if kind != "set":
        raise ValueError(f"Unknown map operation: {kind}")
    application = check_id("application", op.get("name"))
    shortcut = check_id("shortcut", op.get("key"))
    chord = check_chord(op.get("value"))
    old = op.get("from_key")
    top = getp(doc, PATH)
    if top is MISSING:
        top = tomlkit.table(is_super_table=True)
        doc["global_shortcuts"] = top
    elif not isinstance(top, dict):
        raise ValueError("global_shortcuts is not a table in the config; fix it in the file first.")
    table = top.get(application)
    if table is None:
        table = tomlkit.table()
        top[application] = table
    elif not isinstance(table, dict):
        raise ValueError(f"global_shortcuts.{application} is not a table in the config; fix it in the file first.")
    if old not in (None, shortcut):
        if shortcut in table:
            raise ValueError(f"{shortcut}: duplicate shortcut")
        if old not in table:
            raise ValueError(f"{old}: no longer exists")
        del table[old]  # like the other editors: a renamed row is re-added at the end
        table[shortcut] = chord
        return
    if shortcut in table and py(table[shortcut]) == chord:
        return
    table[shortcut] = chord


def _remove(doc, application, shortcut):
    top = getp(doc, PATH)
    if top is MISSING or not isinstance(top, dict) or application not in top:
        return
    if shortcut is None:
        del top[application]
    else:
        table = top[application]
        if isinstance(table, dict) and shortcut in table:
            del table[shortcut]
        if isinstance(table, dict) and len(table) == 0:
            del top[application]
    if len(top) == 0:
        delp(doc, PATH)
