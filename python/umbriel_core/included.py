"""The files a config includes, merged like Umbriel merges them, remembering which file set each value.

Mirrors Umbriel's `src/config/config_merge.cpp`: a file's includes are applied in list order (required ones, then
optional ones) and the file itself last; tables merge by key; non-empty arrays of tables ([[window_rule]]) collect
entries; anything else, also an empty array, replaces what came before; a file reached twice is read once. The
config itself stays the only file this app writes, so its own values are left out here.
"""

import os
import tomllib
from typing import NamedTuple

KINDS = {
    "effect_preset": ("effects", "preset"),
    "effect_pool": ("effects", "pool"),
    "beziers": ("animation", "beziers"),
    "springs": ("animation", "springs"),
}
MAX_FILES = 50
MAX_BYTES = 1 << 20
MAX_DEPTH = 32  # Umbriel's limit


class Leaf(NamedTuple):
    """A value and the file that set it (an index into Includes.files)."""
    value: object
    file: int


class Includes(NamedTuple):
    files: list  # {path, status: ok|missing|error, optional, error, data} in the order they are reached
    tree: dict  # the merged tables: key -> table | Leaf | list of Leaf (the entries of an array of tables)


def _table(data, path):
    for part in path:
        data = data.get(part) if isinstance(data, dict) else None
    return data if isinstance(data, dict) else {}


def _paths(files):
    return [item for item in files if isinstance(item, str)] if isinstance(files, list) else []


def include_lists(data):
    """The entries of `include.files` and `include.optional.files` in a parsed TOML file."""
    include = _table(data, ("include",))
    return _paths(include.get("files")) + _paths(_table(include, ("optional",)).get("files"))


def resolve(path, base):
    """The absolute path an include entry of a file in the folder `base` names."""
    path = os.path.expandvars(os.path.expanduser(path))
    return os.path.normpath(os.path.join(base, path))


# ------------------------------------------------------------------ merging
def _annotate(value, file):
    if isinstance(value, dict):
        return {key: _annotate(item, file) for key, item in value.items()}
    if isinstance(value, list) and value and all(isinstance(item, dict) for item in value):
        return [Leaf(item, file) for item in value]
    return Leaf(value, file)


def _merge(base, overlay):
    for key, value in overlay.items():
        old = base.get(key)
        if isinstance(value, dict) and isinstance(old, dict):
            _merge(old, value)
        elif isinstance(value, list) and isinstance(old, list):
            old.extend(value)
        else:
            base[key] = value


def plain(node):
    """The value of a merged tree node without its origins."""
    if isinstance(node, Leaf):
        return node.value
    if isinstance(node, dict):
        return {key: plain(item) for key, item in node.items()}
    return [item.value for item in node]


def origins(node):
    """The files that set a merged tree node, first to last as Umbriel applies them."""
    if isinstance(node, Leaf):
        return [node.file]
    found = []
    for item in node.values() if isinstance(node, dict) else node:
        found += [file for file in origins(item) if file not in found]
    return found


# ------------------------------------------------------------------ reading
def _parse(path):
    """(data, error) of one include file; never blocks on a FIFO or device and never raises."""
    if not os.path.isfile(path):
        return None, "Not a regular file."
    try:
        if os.path.getsize(path) > MAX_BYTES:
            return None, "Too large to read."
        with open(path, "rb") as handle:
            return tomllib.load(handle), None
    except (tomllib.TOMLDecodeError, UnicodeDecodeError) as error:
        return None, f"Not valid TOML: {error}"
    except RecursionError:
        return None, "Nested too deeply."
    except OSError as error:
        return None, error.strerror or str(error)


def read_includes(data, config_dir, config_path=None):
    """Read what `data` (a parsed config in the folder `config_dir`) includes, and what those files include."""
    files, seen = [], set()
    if config_path is not None:
        seen.add(os.path.realpath(config_path))

    def expand(parsed, base, depth):
        """The merged includes of one parsed file (without the file itself)."""
        merged = {}
        include = _table(parsed, ("include",))
        lists = ((include.get("files"), False), (_table(include, ("optional",)).get("files"), True))
        for entries, optional in lists:
            for entry in _paths(entries):
                path = resolve(entry, base) if "\0" not in entry else None
                real = path and os.path.realpath(path)
                if not path or real in seen or len(files) >= MAX_FILES:
                    continue
                seen.add(real)
                index = len(files)
                item = {"path": path, "status": "ok", "optional": optional, "error": None, "data": {}}
                files.append(item)
                if not os.path.exists(path):
                    item["status"] = "missing"
                    continue
                child, item["error"] = _parse(path)
                if child is None:
                    item["status"] = "error"
                    continue
                item["data"] = child
                result = expand(child, os.path.dirname(path), depth + 1) if depth < MAX_DEPTH else {}
                _merge(result, _annotate({key: value for key, value in child.items() if key != "include"}, index))
                _merge(merged, result)
        return merged

    return Includes(files, expand(data, config_dir, 0))


def names_of(includes):
    """{kind: [names]} the include files define (effect presets and pools, named curves), for choices."""
    names = {kind: [] for kind in KINDS}
    for item in includes.files:
        for kind, table_path in KINDS.items():
            names[kind] += [name for name in _table(item["data"], table_path) if name not in names[kind]]
    return names


def included_names(data, config_dir):
    """names_of() the files `data` (a parsed config) includes; unreadable files are skipped."""
    return names_of(read_includes(data, config_dir))
