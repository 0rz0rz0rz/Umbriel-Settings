"""Shared fixtures for the plugin tests: temp XDG dirs, a fake `umbriel`, and helper calls like the panel's."""

import json
import os
import subprocess
import sys
import tempfile
import textwrap
import unittest
from pathlib import Path

PLUGIN_ROOT = Path(__file__).resolve().parents[1]  # noctalia-plugin/
PLUGIN = PLUGIN_ROOT / "umbriel-settings"
HELPER = PLUGIN / "umbriel_settings.py"

CONFIG = textwrap.dedent("""\
    # my config
    [general]
    mod_key = "Super" # main modifier
    show_cheatsheet = true

    [environment]
    QT_QPA_PLATFORM = "wayland"

    [keybinds]
    # launchers
    "super+Return" = "spawn kitty"
    "super+q" = "window-close"

    [[window_rule]]
    match = { app_id = "^org.mozilla.firefox$" }
    opacity = 0.9
""")

FAKE_UMBRIEL = textwrap.dedent("""\
    import json, os, sys
    if sys.argv[1:3] == ["config", "schema"]:
        print(json.dumps({"version": "test", "revision": "r1", "options": [
            {"path": "general.mod_key", "type": "enum", "default": "Super",
             "values": ["Super", "Alt", "Ctrl", "Shift"]},
            {"path": "appearance.border_width", "type": "int", "default": 5, "min": 0, "max": 100},
            {"path": "general.show_cheatsheet", "type": "bool", "default": True},
        ]}))
        raise SystemExit(0)
    if sys.argv[1:] == ["windows", "--json"]:
        print(json.dumps([{"app_id": "firefox", "title": "Docs"}, {"app_id": "firefox", "title": "Mail"},
                          {"app_id": "org.gajim.Gajim", "title": "Gajim"}]))
        raise SystemExit(0)
    if sys.argv[1:] == ["layers", "--json"]:
        print(json.dumps([{"namespace": "noctalia-bar-default", "layer": "top", "output": "DP-1"}]))
        raise SystemExit(0)
    if sys.argv[1:] == ["focused-window", "--json"]:
        print(json.dumps({"app_id": "org.gajim.Gajim", "title": "Gajim (2)", "focused": True}))
        raise SystemExit(0)
    if sys.argv[1:2] == ["subscribe"]:  # each event's state, then $SUB_CHANGE's change (title-only ones first)
        import time
        for event in sys.argv[2].split(","):
            print(json.dumps({"event": event, "data": [{"app_id": "a", "title": "x"}]}), flush=True)
        change = os.environ.get("SUB_CHANGE")
        if change:
            print(json.dumps({"event": change, "data": [{"app_id": "a", "title": "y"}]}), flush=True)
            print(json.dumps({"event": change, "data": [{"app_id": "b", "title": "y"}]}), flush=True)
        time.sleep(30)
        raise SystemExit(0)
    if sys.argv[1:] == ["global-shortcuts", "--json"]:
        if os.environ.get("OLD_UMBRIEL"):
            print("error: unknown command: global-shortcuts", file=sys.stderr)
            raise SystemExit(1)
        print(json.dumps([{"application": "org.example.App", "live": True, "shortcuts": [
            {"id": "push-to-talk", "description": "Talk", "trigger": "Mod+M", "source": "stored", "conflict": "none",
             "session": 1, "pending": False}]}]))
        raise SystemExit(0)
    if sys.argv[1:] == ["keyboard-layouts", "--json"]:
        print(json.dumps({"current_index": 0, "names": ["German"]}))
        raise SystemExit(0)
    if sys.argv[1:2] == ["msg"]:
        with open(os.environ["MSG_LOG"], "a") as log:
            log.write(json.dumps(sys.argv[2:]) + "\\n")
        if os.environ.get("MSG_FAIL"):
            print("unknown action: " + sys.argv[2], file=sys.stderr)
            raise SystemExit(1)
        raise SystemExit(0)
    swap = os.environ.get("LINK_ON_VALIDATE")  # "<config>:<target>": a symlink replaces the config meanwhile
    if swap:
        config, target = swap.split(os.pathsep)
        os.symlink(target, config + ".link")
        os.replace(config + ".link", config)
    valid = os.environ.get("VALID", "yes") == "yes"
    print(json.dumps({"valid": valid, "diagnostics": [] if valid else
                      [{"severity": "error", "message": "bad value for general.mod_key", "line": 3}]}))
    raise SystemExit(0 if valid else 1)
""")


class HelperTestCase(unittest.TestCase):
    """A temp root holding XDG_DATA_HOME (data/), XDG_CONFIG_HOME (xdg-config/) and XDG_DATA_DIRS (share/)."""

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.env = {
            **os.environ,
            "XDG_DATA_HOME": str(self.root / "data"),
            "XDG_CONFIG_HOME": str(self.root / "xdg-config"),
            "XDG_DATA_DIRS": str(self.root / "share"),  # not the machine's installed apps
            "PYTHONDONTWRITEBYTECODE": "1",
            # a save writes the GTK/Qt cursor theme (toolkit_settings): never into the user's files or dconf
            "HOME": str(self.root / "home"),
            "GSETTINGS_BACKEND": "memory",
        }

    def reply(self, command, request=None, env=None):
        """Run the helper as the panel does and return its whole reply ({ok, result} or {ok, error, code})."""
        args = [sys.executable, "-B", str(HELPER), command]
        if request is not None:
            request_file = self.root / "request.json"
            request_file.write_text(json.dumps(request), encoding="utf-8")
            args += ["--request", str(request_file)]
        result = subprocess.run(args, env=env or self.env, capture_output=True, text=True, check=False)
        self.assertEqual(result.returncode, 0, result.stderr)
        return json.loads(result.stdout)

    def ok(self, command, request=None, env=None):
        reply = self.reply(command, request, env)
        self.assertTrue(reply["ok"], reply)
        return reply["result"]

    def fails(self, command, request=None, env=None):
        reply = self.reply(command, request, env)
        self.assertFalse(reply["ok"], reply)
        return reply

    def expect(self, command, request, success=True, env=None):
        """The result when `success`, else the error message."""
        return self.ok(command, request, env) if success else self.fails(command, request, env)["error"]


class DesktopTestCase(HelperTestCase):
    """HelperTestCase for one desktop file: FILE under XDG_CONFIG_HOME at `self.path`, its PART of the helper's
    `desktop`/`desktop-save` replies, backups in `self.backup`."""

    FILE = PART = None

    def setUp(self):
        super().setUp()
        self.path = self.root / "xdg-config" / self.FILE
        self.backup = self.root / "data" / "umbriel-settings" / "backups"

    def read(self, success=True):
        return self.expect("desktop", {}, success)[self.PART]

    def save(self, revision, changes, success=True):
        result = self.expect("desktop-save", {self.PART: {"revision": revision, "changes": changes}}, success)
        return result[self.PART] if success else result


class ConfigTestCase(HelperTestCase):
    """HelperTestCase plus CONFIG at `self.config` and FAKE_UMBRIEL first on PATH."""

    def setUp(self):
        super().setUp()
        self.config = self.root / "umbriel" / "config.toml"
        self.config.parent.mkdir()
        self.config.write_text(CONFIG, encoding="utf-8")
        bin_dir = self.root / "bin"
        bin_dir.mkdir()
        fake = bin_dir / "umbriel"
        fake.write_text(f"#!{sys.executable}\n" + FAKE_UMBRIEL)
        fake.chmod(0o755)
        self.env["PATH"] = str(bin_dir) + os.pathsep + os.environ.get("PATH", "")
