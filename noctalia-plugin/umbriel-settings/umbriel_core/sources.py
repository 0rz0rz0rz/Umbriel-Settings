"""Values the system can list for settings that otherwise take free text (the dropdown sources).

`list_choices(source)` answers `{"items": [{"value", "label", "detail"}]}`. Every source reads local files or
runs one short command, never writes, and answers an empty list when its data is missing: the setting then keeps
its plain text box.
"""

import glob
import os
import re
import subprocess

from . import live, xkb

MAX_ITEMS = 3000
PCI_ADDRESS = re.compile(r"\b([0-9a-fA-F]{4}:[0-9a-fA-F]{2}:[0-9a-fA-F]{2}\.[0-7])\b")
ICC_ROOTS = ("/usr/share/color/icc", "/usr/local/share/color/icc", "~/.local/share/color/icc", "~/.local/share/icc",
             "~/.color/icc")
ICC_DEPTH = 3
FONT_TIMEOUT = 5


def _item(value, label=None, detail=""):
    return {"value": value, "label": label or value, "detail": detail}


def _data_dirs(environ=None):
    """XDG data directories, the user's first."""
    env = os.environ if environ is None else environ
    home = env.get("XDG_DATA_HOME") or os.path.join(os.path.expanduser("~"), ".local", "share")
    system = (env.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")
    return [home] + [directory for directory in system if directory]


def parse_font_families(text):
    """Family names from `fc-list : family` (one line per face; several names comma separated), sorted, once each."""
    families = {}
    for line in text.splitlines():
        for name in line.split(","):
            name = name.replace("\\", "").strip()
            if name:
                families.setdefault(name.casefold(), name)
    return [families[key] for key in sorted(families)]


def fonts():
    try:
        done = subprocess.run(["fc-list", ":", "family"], capture_output=True, encoding="utf-8", errors="replace",
                              timeout=FONT_TIMEOUT, check=False, stdin=subprocess.DEVNULL)
    except (OSError, subprocess.TimeoutExpired):
        return []
    return [_item(name) for name in parse_font_families(done.stdout)] if done.returncode == 0 else []


def parse_input_devices(text):
    """Devices from /proc/bus/input/devices: `N: Name="..."` plus the kinds its `H: Handlers=` line names."""
    devices, name, handlers = {}, None, ""

    def finish():
        if name and name not in devices:
            kinds = [word for word in ("kbd", "mouse", "js") if re.search(rf"\b{word}\d*\b", handlers)]
            devices[name] = {"kbd": "keyboard", "mouse": "pointer", "js": "joystick"}.get(kinds[0], "") if kinds else ""

    for line in text.splitlines():
        if line.startswith("N: Name="):
            finish()
            name, handlers = line[8:].strip().strip('"'), ""
        elif line.startswith("H: Handlers=") and name is not None:
            handlers = line[12:]
        elif not line.strip():
            finish()
            name = None
    finish()
    return [_item(device, detail=kind) for device, kind in devices.items()]


def input_devices(path="/proc/bus/input/devices"):
    try:
        with open(path, encoding="utf-8", errors="replace") as handle:
            return parse_input_devices(handle.read())
    except OSError:
        return []


def drm_paths(by_path="/dev/dri/by-path"):
    """Stable links to the DRM card and render nodes (what Umbriel's `drm.ignored_devices` asks for)."""
    try:
        names = sorted(os.listdir(by_path))
    except OSError:
        return []
    items = []
    for name in names:
        full = os.path.join(by_path, name)
        items.append(_item(full, name, os.path.basename(os.path.realpath(full))))
    return items


def pci_addresses(by_path="/dev/dri/by-path", sys_drm="/sys/class/drm"):
    """PCI addresses of the GPUs, from the by-path links, else from /sys/class/drm."""
    found = {}
    try:
        for name in sorted(os.listdir(by_path)):
            match = PCI_ADDRESS.search(name)
            if match:
                target = os.path.realpath(os.path.join(by_path, name))
                found.setdefault(match.group(1).lower(), os.path.basename(target))
    except OSError:
        pass
    if not found:
        for card in sorted(glob.glob(os.path.join(sys_drm, "card[0-9]*"))):
            if "-" in os.path.basename(card):
                continue
            match = PCI_ADDRESS.search(os.path.realpath(os.path.join(card, "device")))
            if match:
                found.setdefault(match.group(1).lower(), os.path.basename(card))
    return [_item(address, detail=card) for address, card in found.items()]


def icc_profiles(roots=None):
    """ICC profiles (`.icc`/`.icm`) under the standard colord and user folders, a few levels deep."""
    items, seen = [], set()
    for root in (ICC_ROOTS if roots is None else roots):
        root = os.path.expanduser(root)
        base_depth = root.rstrip(os.sep).count(os.sep)
        for folder, subdirs, files in os.walk(root):
            if folder.count(os.sep) - base_depth >= ICC_DEPTH:
                subdirs[:] = []
            for file in sorted(files):
                if file.lower().endswith((".icc", ".icm")):
                    full = os.path.join(folder, file)
                    if full not in seen:
                        seen.add(full)
                        items.append(_item(full, file, folder))
            subdirs.sort()
    return items


def mime_types(data_dirs=None):
    """MIME types the shared-mime-info database lists, once each."""
    found = set()
    for directory in (_data_dirs() if data_dirs is None else data_dirs):
        try:
            with open(os.path.join(directory, "mime", "types"), encoding="utf-8", errors="replace") as handle:
                found.update(line.strip() for line in handle if "/" in line)
        except OSError:
            continue
    return [_item(name) for name in sorted(found)]


def keyboard_models():
    return [_item(model["name"], f'{model["name"]}: {model["desc"]}' if model["desc"] != model["name"] else None)
            for model in xkb.catalog().get("models", [])]


def _live(command, timeout=5):
    """What `umbriel <command> --json` lists, or [] when Umbriel doesn't answer (a source never fails)."""
    try:
        data = live.run_umbriel_json([command, "--json"], timeout)
    except (OSError, RuntimeError, ValueError):
        return []
    return [item for item in data if isinstance(item, dict)] if isinstance(data, list) else []


def xdg_tags():
    """XDG toplevel tags of the open windows, as regex literals for `match.xdg_tag`."""
    found = {}
    for window in _live("windows"):
        tag, app_id = window.get("xdg_tag"), window.get("app_id")
        if isinstance(tag, str) and tag and tag not in found:
            found[tag] = app_id if isinstance(app_id, str) else ""
    return [_item(live.regex_literal(tag), tag, app_id) for tag, app_id in sorted(found.items())]


def output_patterns():
    """Connected outputs as regex literals for `match.output`: the connector, and the monitor name when it has one."""
    items = []
    for output in _live("outputs"):
        name, monitor = output.get("name"), output.get("config_name")
        if isinstance(name, str) and name:
            items.append(_item(live.regex_literal(name), name, monitor if isinstance(monitor, str) else ""))
        if isinstance(monitor, str) and monitor:
            items.append(_item(live.regex_literal(monitor), monitor, "monitor of " + str(name)))
    return items


SOURCES = {
    "fonts": fonts,
    "input-devices": input_devices,
    "drm-paths": drm_paths,
    "pci-addresses": pci_addresses,
    "icc-profiles": icc_profiles,
    "mime-types": mime_types,
    "keyboard-models": keyboard_models,
    "xdg-tags": xdg_tags,
    "output-patterns": output_patterns,
}


def list_choices(source):
    """`{"items": [...]}` for a known source; ValueError for an unknown name."""
    reader = SOURCES.get(source)
    if reader is None:
        raise ValueError("Unknown source: " + ", ".join(sorted(SOURCES)) + ".")
    return {"items": reader()[:MAX_ITEMS]}
