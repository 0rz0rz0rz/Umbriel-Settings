"""The settings of a config's include files as plain JSON for the UI, which shows them read-only.

`file` and `also` are 1-based positions in `files` (the UI is Lua). Empty parts are left out: the UI keeps all of this
in memory, and its garbage collector's pauses grow with the number of tables.
"""

import json
import os

from . import entry_ops, keybinds, shortcuts, values
from .community_shaders import effect_of
from .included import Leaf, origins, plain
from .tomlops import MISSING, getp, totext


def _shown(field, value):
    """The UI form of an included value; None when it has another shape than the field (Umbriel reports that)."""
    try:
        shown = values.to_ui(field, value)
        json.dumps(shown)
    except (TypeError, ValueError):
        return None
    return shown


def display_name(path, config_dir):
    """A short name: relative inside the config's folder, else with ~ for the home folder."""
    if path.startswith(config_dir.rstrip(os.sep) + os.sep):
        return os.path.relpath(path, config_dir)
    home = os.path.expanduser("~")
    return "~" + path[len(home):] if path.startswith(home + os.sep) else path


def _from(node):
    """{file[, also]}: the file that has the last word on a node, and the others that set parts of it."""
    files = origins(node)
    if not files:
        return None
    where = {"file": files[-1] + 1}
    if len(files) > 1:
        where["also"] = [file + 1 for file in files[:-1]]
    return where


def _entry(eid, table):
    return {"values": {
        path: shown for path, field in entry_ops.editor_fields(eid).items()
        if (value := getp(table, field.path)) is not MISSING and (shown := _shown(field, value)) is not None
    }}


def _editor(tree, eid, spec, own):
    """The included entries of one rule-style editor; `own` is the config itself."""
    path, mode = entry_ops.editor_path(eid), spec[3]
    node = getp(tree, path)
    if mode == "aot":
        if not isinstance(node, list) or getp(own, path) == []:  # an empty list in the config drops them all
            return []
        return [_entry(eid, item.value) | {"file": item.file + 1} for item in node]
    if not isinstance(node, dict):
        return []
    return [_entry(eid, plain(table)) | {"name": str(name)} | where for name, table in node.items()
            if isinstance(table, dict) and (where := _from(table))]


def _map(tree, eid, spec):
    if spec[3] == "nested":
        applications = getp(tree, shortcuts.PATH)
        applications = applications if isinstance(applications, dict) else {}
        return [{"name": name, "value": items} | where for name, items in shortcuts.rows(plain(tree))
                if (where := _from(applications[name]))]
    node = getp(tree, entry_ops.editor_path(eid))
    if not isinstance(node, dict):
        return []
    rows = []
    for name, item in node.items():
        value, where = plain(item), _from(item)
        if where:
            rows.append({"name": str(name), "value": str(value) if spec[3] == "string" else totext(value)} | where)
    return rows


def _keybinds(tree):
    node = getp(tree, ("keybinds",))
    if not isinstance(node, dict):
        return []
    found = keybinds.read_bindings({"keybinds": plain(node)})
    return [{"key": key, "action": action} | _from(node[key]) for key, (action, _) in found.items()]


def snapshot(includes, own, config_path, page_fields):
    """What the UI shows of `includes` (included.read_includes) next to `own`, the parsed config itself."""
    config_dir = os.path.dirname(config_path)
    files, managed = [], set()
    for index, item in enumerate(includes.files):
        community = effect_of(item["path"], config_dir) is not None  # the Effects page lists these itself
        if community:
            managed.add(index + 1)
        files.append({"path": item["path"], "name": display_name(item["path"], config_dir), "status": item["status"],
                      "optional": item["optional"], "error": item["error"], "managed": community})
    fields = {}
    for fid, (_, _, field) in page_fields.items():
        node = getp(includes.tree, field.path)
        if isinstance(node, (Leaf, dict, list)) and (where := _from(node)):
            shown = _shown(field, plain(node))
            if shown is not None:
                fields[fid] = {"value": shown} | where
    return {
        "files": files,
        "fields": fields,
        "editors": {eid: [item for item in _editor(includes.tree, eid, spec, own) if item["file"] not in managed]
                    for eid, spec in entry_ops.ENTRY_EDITORS.items()},
        "maps": {eid: _map(includes.tree, eid, spec) for eid, spec in entry_ops.MAP_EDITORS.items()},
        "keybinds": _keybinds(includes.tree),
    }
