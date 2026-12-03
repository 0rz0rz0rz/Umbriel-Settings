"""Application shortcut overrides (`[global_shortcuts]`), their discovery and the dropdown sources."""

import os
import tempfile
import textwrap
import unittest
from unittest import mock

import tomlkit

from umbriel_core import entry_ops, live, shortcuts, sources, xkb

CONFIG = textwrap.dedent("""\
    # my config
    [general]
    mod_key = "Super"

    [global_shortcuts."org.example.App"]
    # talk
    "push-to-talk" = "Mod+Shift+M"
    "toggle-overlay" = ""

    [global_shortcuts."com.other.Tool"]
    "capture" = "Ctrl+Alt+P"
""")


def edit(text, *ops):
    doc = tomlkit.parse(text)
    for op in ops:
        entry_ops.apply_map_op(doc, shortcuts.EDITOR_ID, op)
    return doc


class ChordTests(unittest.TestCase):
    def test_valid_chords_and_the_disabled_empty_string(self):
        for chord in ("Mod+Shift+M", "ctrl+alt+Delete", "XF86AudioMute", "Super+1", "Win+F5"):
            self.assertEqual(shortcuts.check_chord(chord), chord)
        self.assertEqual(shortcuts.check_chord("  "), "")
        self.assertEqual(shortcuts.check_chord(" Mod+K "), "Mod+K")

    def test_rejected_chords(self):
        for chord in ("Mod", "Mod+Shift", "Mod+MouseLeft", "WheelUp", "Mod+wheeldown", "Mod++K", "Mod+A+B", "Mod + K",
                      "+K", 5, None):
            with self.subTest(chord=chord), self.assertRaises(ValueError):
                shortcuts.check_chord(chord)

    def test_ids_are_non_empty_and_at_most_256_bytes(self):
        self.assertEqual(shortcuts.check_id("shortcut", "x" * 256), "x" * 256)
        for value in ("", "  ", None, "x" * 257, "é" * 129):
            with self.subTest(value=value), self.assertRaises(ValueError):
                shortcuts.check_id("shortcut", value)


class EditTests(unittest.TestCase):
    def test_rows_keep_file_order(self):
        rows = shortcuts.rows(tomlkit.parse(CONFIG))
        self.assertEqual(rows, [["org.example.App", [["push-to-talk", "Mod+Shift+M"], ["toggle-overlay", ""]]],
                                ["com.other.Tool", [["capture", "Ctrl+Alt+P"]]]])
        self.assertEqual(shortcuts.rows(tomlkit.parse("[general]\n")), [])

    def test_set_changes_a_chord_and_keeps_comments(self):
        doc = edit(CONFIG, {"op": "set", "name": "org.example.App", "key": "push-to-talk", "value": "Mod+T"})
        text = tomlkit.dumps(doc)
        self.assertIn('"push-to-talk" = "Mod+T"', text)
        self.assertIn("# talk", text)
        self.assertIn("# my config", text)
        self.assertEqual(text.count("[global_shortcuts."), 2)

    def test_unchanged_value_leaves_the_text_alone(self):
        doc = edit(CONFIG, {"op": "set", "name": "org.example.App", "key": "toggle-overlay", "value": ""})
        self.assertEqual(tomlkit.dumps(doc), CONFIG)

    def test_new_application_with_dots_is_quoted_and_a_super_table_is_not_written(self):
        doc = edit("[general]\nmod_key = \"Mod\"\n",
                   {"op": "set", "name": "org.new.App", "key": "go", "value": "Mod+G"})
        text = tomlkit.dumps(doc)
        self.assertIn('[global_shortcuts."org.new.App"]', text)
        self.assertNotIn("[global_shortcuts]\n", text)
        self.assertEqual(tomllib_loads(text)["global_shortcuts"]["org.new.App"], {"go": "Mod+G"})

    def test_rename_a_shortcut_id_and_collisions(self):
        doc = edit(CONFIG, {"op": "set", "name": "org.example.App", "key": "ptt", "value": "Mod+Shift+M",
                            "from_key": "push-to-talk"})
        self.assertEqual([row[0] for row in shortcuts.rows(doc)[0][1]], ["toggle-overlay", "ptt"])
        with self.assertRaisesRegex(ValueError, "duplicate"):
            edit(CONFIG, {"op": "set", "name": "org.example.App", "key": "toggle-overlay", "value": "",
                          "from_key": "push-to-talk"})
        with self.assertRaisesRegex(ValueError, "no longer exists"):
            edit(CONFIG, {"op": "set", "name": "org.example.App", "key": "b", "value": "", "from_key": "gone"})

    def test_remove_a_shortcut_then_the_emptied_application_then_the_table(self):
        doc = edit(CONFIG, {"op": "remove", "name": "com.other.Tool", "key": "capture"})
        self.assertEqual([row[0] for row in shortcuts.rows(doc)], ["org.example.App"])
        doc = edit(CONFIG, {"op": "remove", "name": "org.example.App"},
                   {"op": "remove", "name": "com.other.Tool", "key": "capture"})
        self.assertNotIn("global_shortcuts", tomlkit.dumps(doc))
        edit(CONFIG, {"op": "remove", "name": "nobody"}, {"op": "remove", "name": "org.example.App", "key": "nope"})

    def test_bad_operations_are_refused(self):
        for op in ({"op": "set", "name": "", "key": "a", "value": ""},
                   {"op": "set", "name": "x", "key": "", "value": ""},
                   {"op": "set", "name": "x", "key": "a", "value": "Mod"},
                   {"op": "bogus", "name": "x"}):
            with self.subTest(op=op), self.assertRaises(ValueError):
                edit(CONFIG, op)
        with self.assertRaises(ValueError):
            edit('global_shortcuts = "x"\n', {"op": "set", "name": "a", "key": "b", "value": ""})


def tomllib_loads(text):
    import tomllib
    return tomllib.loads(text)


class DiscoveryTests(unittest.TestCase):
    ANSWER = [
        {"application": "org.zeta.App", "live": False, "shortcuts": [{"id": "z", "description": "Z", "trigger": None,
                                                                       "source": "stored", "conflict": "none"}]},
        {"application": "org.alpha.App", "live": True, "shortcuts": [
            {"id": "ptt", "description": "Push to talk", "trigger": "Mod+M", "source": "config", "conflict": "none"},
            {"id": "", "description": "bad"}, "junk"]},
        {"application": "", "shortcuts": []},
    ]

    def test_applications_are_sorted_and_cleaned(self):
        with mock.patch.object(live, "run_umbriel_json", return_value=self.ANSWER):
            found = live.global_shortcuts()
        self.assertEqual([item["app"] for item in found], ["org.alpha.App", "org.zeta.App"])
        self.assertTrue(found[0]["live"])
        self.assertEqual(found[0]["shortcuts"], [{"id": "ptt", "description": "Push to talk", "trigger": "Mod+M",
                                                   "source": "config", "conflict": "none"}])
        self.assertEqual(found[1]["shortcuts"][0]["trigger"], "")

    def test_an_old_compositor_gets_a_readable_error(self):
        error = RuntimeError("`umbriel global-shortcuts --json` failed: error: unknown command: global-shortcuts")
        with mock.patch.object(live, "run_umbriel_json", side_effect=error):
            with self.assertRaisesRegex(RuntimeError, "Log out and back in"):
                live.global_shortcuts()
        with mock.patch.object(live, "run_umbriel_json", side_effect=RuntimeError("boom")):
            with self.assertRaisesRegex(RuntimeError, "boom"):
                live.global_shortcuts()
        with mock.patch.object(live, "run_umbriel_json", return_value={"not": "a list"}):
            with self.assertRaises(ValueError):
                live.global_shortcuts()


PROC_INPUT = textwrap.dedent("""\
    I: Bus=0019 Vendor=0000 Product=0001 Version=0000
    N: Name="Power Button"
    H: Handlers=kbd event0

    I: Bus=0003 Vendor=046d Product=c52b Version=0111
    N: Name="Logitech USB Receiver Mouse"
    H: Handlers=mouse0 event5

    I: Bus=0003 Vendor=046d Product=c52b Version=0111
    N: Name="Logitech USB Receiver Mouse"
    H: Handlers=mouse1 event6
    """)


class SourceTests(unittest.TestCase):
    def test_unknown_source(self):
        with self.assertRaises(ValueError):
            sources.list_choices("nope")

    def test_font_families(self):
        text = "Fira Sans,Fira Sans Eight\nNoto Sans\nnoto sans\nDejaVu Sans\\-Bold\n\n"
        self.assertEqual(sources.parse_font_families(text), ["DejaVu Sans-Bold", "Fira Sans", "Fira Sans Eight",
                                                             "Noto Sans"])

    def test_input_devices_once_each_with_a_kind(self):
        items = sources.parse_input_devices(PROC_INPUT)
        self.assertEqual([(item["value"], item["detail"]) for item in items],
                         [("Power Button", "keyboard"), ("Logitech USB Receiver Mouse", "pointer")])
        self.assertEqual(sources.input_devices("/nonexistent/devices"), [])

    def test_drm_paths_and_pci_addresses(self):
        with tempfile.TemporaryDirectory() as root:
            by_path = os.path.join(root, "by-path")
            os.makedirs(by_path)
            for name in ("pci-0000:07:00.0-card", "pci-0000:07:00.0-render", "pci-0000:03:00.0-card"):
                os.symlink("../card1", os.path.join(by_path, name))
            items = sources.drm_paths(by_path)
            self.assertEqual(items[0]["value"], os.path.join(by_path, "pci-0000:03:00.0-card"))
            self.assertEqual([item["value"] for item in sources.pci_addresses(by_path, root)],
                             ["0000:03:00.0", "0000:07:00.0"])
            self.assertEqual(sources.drm_paths(os.path.join(root, "missing")), [])

    def test_icc_profiles_and_mime_types(self):
        with tempfile.TemporaryDirectory() as root:
            os.makedirs(os.path.join(root, "icc", "sub", "deep", "deeper", "deepest"))
            for relative in ("a.icc", "sub/B.ICM", "sub/readme.txt", "sub/deep/deeper/deepest/too-deep.icc"):
                with open(os.path.join(root, "icc", relative), "w") as handle:
                    handle.write("x")
            found = [item["label"] for item in sources.icc_profiles([os.path.join(root, "icc")])]
            self.assertEqual(sorted(found), ["B.ICM", "a.icc"])
            os.makedirs(os.path.join(root, "share", "mime"))
            with open(os.path.join(root, "share", "mime", "types"), "w") as handle:
                handle.write("text/plain\nimage/png\ntext/plain\nnot-a-type\n")
            self.assertEqual([item["value"] for item in sources.mime_types([os.path.join(root, "share")])],
                             ["image/png", "text/plain"])

    def test_live_patterns_for_rules(self):
        windows = [{"app_id": "firefox", "xdg_tag": "browser.main"}, {"app_id": "x", "xdg_tag": ""},
                   {"app_id": "kitty", "xdg_tag": "term.v1"}, {"app_id": "again", "xdg_tag": "browser.main"}, "junk"]
        outputs = [{"name": "DP-1", "config_name": "Acme GS32Q 123"}, {"name": "HDMI-A-1", "config_name": ""}]
        answers = {"windows": windows, "outputs": outputs}
        with mock.patch.object(live, "run_umbriel_json", side_effect=lambda argv, timeout: answers[argv[0]]):
            tags = sources.list_choices("xdg-tags")["items"]
            names = sources.list_choices("output-patterns")["items"]
        self.assertEqual([(item["label"], item["detail"]) for item in tags],
                         [("browser.main", "firefox"), ("term.v1", "kitty")])
        self.assertEqual(tags[0]["value"], live.regex_literal("browser.main"))
        self.assertEqual([item["label"] for item in names], ["DP-1", "Acme GS32Q 123", "HDMI-A-1"])
        self.assertEqual(names[0]["value"], live.regex_literal("DP-1"))

    def test_live_sources_never_fail(self):
        for error in (RuntimeError("unknown command"), OSError("no umbriel"), ValueError("bad json")):
            with mock.patch.object(live, "run_umbriel_json", side_effect=error):
                self.assertEqual(sources.list_choices("xdg-tags"), {"items": []})
        with mock.patch.object(live, "run_umbriel_json", return_value={"not": "a list"}):
            self.assertEqual(sources.list_choices("output-patterns"), {"items": []})

    def test_keyboard_models(self):
        text = ("! model\n  pc86            Generic 86-key PC\n  pc104           Generic 104-key PC\n"
                "! layout\n  us  English (US)\n")
        parsed = xkb.parse(text)
        self.assertEqual([model["name"] for model in parsed["models"]], ["pc86", "pc104"])
        with mock.patch.object(xkb, "catalog", return_value=parsed):
            items = sources.keyboard_models()
        self.assertEqual(items[0], {"value": "pc86", "label": "pc86: Generic 86-key PC", "detail": ""})


if __name__ == "__main__":
    unittest.main()
