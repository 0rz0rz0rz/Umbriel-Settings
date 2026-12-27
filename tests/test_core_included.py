"""Include files: merged like Umbriel's config_merge.cpp, shown with the file each value comes from (no Qt)."""

import os
import tempfile
import textwrap
import unittest

from umbriel_core.included import plain, read_includes
from umbriel_core.session import ConfigSession


class IncludeTestCase(unittest.TestCase):
    def setUp(self):
        tempdir = tempfile.TemporaryDirectory()
        self.addCleanup(tempdir.cleanup)
        self.root = tempdir.name
        self.path = os.path.join(self.root, "config.toml")

    def write(self, name, text):
        path = os.path.join(self.root, name)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8") as handle:
            handle.write(textwrap.dedent(text))
        return path

    def merged(self, *files, optional=()):
        return read_includes({"include": {"files": list(files), "optional": {"files": list(optional)}}}, self.root,
                             self.path)

    def tree(self, *files, **options):
        return plain(self.merged(*files, **options).tree)

    def read(self, text):
        self.write("config.toml", text)
        return ConfigSession(self.path, os.path.join(self.root, "data")).read()


class MergeTests(IncludeTestCase):
    def test_tables_merge_and_the_last_file_wins(self):
        self.write("a.toml", "[layout]\ngap = 1\nouter = 2\n")
        self.write("b.toml", "[layout]\ngap = 5\n")
        self.write("late.toml", "[layout]\nouter = 9\n")
        self.assertEqual(self.tree("a.toml", "b.toml", optional=["late.toml"]), {"layout": {"gap": 5, "outer": 9}})

    def test_rule_lists_collect_and_plain_arrays_are_replaced(self):
        self.write("a.toml", "names = [1, 2]\n[[window_rule]]\nopacity = 0.1\n")
        self.write("b.toml", "names = [3]\n[[window_rule]]\nopacity = 0.2\n")
        self.assertEqual(self.tree("a.toml", "b.toml"),
                         {"names": [3], "window_rule": [{"opacity": 0.1}, {"opacity": 0.2}]})

    def test_an_empty_rule_list_drops_earlier_entries(self):
        self.write("a.toml", "[[window_rule]]\nopacity = 0.1\n")
        self.write("none.toml", "window_rule = []\n")
        self.write("c.toml", "[[window_rule]]\nopacity = 0.3\n")
        self.assertEqual(self.tree("a.toml", "none.toml"), {"window_rule": []})
        self.assertEqual(self.tree("a.toml", "none.toml", "c.toml"), {"window_rule": [{"opacity": 0.3}]})

    def test_a_files_own_includes_are_merged_before_it_is_applied(self):
        # nested.toml clears only what it includes itself, then adds a rule: a.toml's rule stays
        self.write("a.toml", "[[window_rule]]\nopacity = 0.1\n")
        self.write("sub/nested.toml", '[include]\nfiles = ["none.toml"]\n[[window_rule]]\nopacity = 0.2\n')
        self.write("sub/none.toml", "window_rule = []\n")  # relative to the file that includes it
        self.assertEqual(self.tree("a.toml", "sub/nested.toml"),
                         {"window_rule": [{"opacity": 0.1}, {"opacity": 0.2}]})

    def test_cycles_and_repeated_files_are_read_once(self):
        self.write("config.toml", "[layout]\ngap = 1\n")
        self.write("a.toml", '[include]\nfiles = ["a.toml", "config.toml"]\n[[window_rule]]\nopacity = 0.1\n')
        os.symlink("a.toml", os.path.join(self.root, "link.toml"))
        includes = self.merged("a.toml", "a.toml", "link.toml")
        self.assertEqual(plain(includes.tree), {"window_rule": [{"opacity": 0.1}]})
        self.assertEqual(len(includes.files), 1)

    def test_unreadable_files_are_reported_and_the_others_still_read(self):
        self.write("broken.toml", "this is = = not toml")
        self.write("good.toml", "[layout]\ngap = 5\n")
        os.mkfifo(os.path.join(self.root, "pipe.toml"))
        includes = self.merged("broken.toml", "pipe.toml", "gone.toml", "good.toml", optional=["later.toml"])
        self.assertEqual([(os.path.basename(f["path"]), f["status"], f["optional"]) for f in includes.files],
                         [("broken.toml", "error", False), ("pipe.toml", "error", False),
                          ("gone.toml", "missing", False), ("good.toml", "ok", False), ("later.toml", "missing", True)])
        self.assertIn("Not valid TOML", includes.files[0]["error"])
        self.assertEqual(plain(includes.tree), {"layout": {"gap": 5}})


class SnapshotTests(IncludeTestCase):
    def test_a_split_config_shows_every_kind_of_setting_with_its_file(self):  # issue #1
        self.write("config/binds.toml", """\
            [keybinds]
            "Mod+Return" = "spawn kitty"
            "Mod+Q" = { action = "window-close", repeat = false }
        """)
        self.write("config/look.toml", """\
            [input.cursor]
            size = 40
            [[window_rule]]
            match.app_id = "mpv"
            opacity = 0.9
            [output.DP-1]
            scale = 1.5
            [environment]
            QT_QPA_PLATFORM = "wayland"
            [animation.beziers]
            soft = [0.1, 0.9, 0.2, 1.0]
            [global_shortcuts."org.example.App"]
            talk = "Mod+M"
        """)
        state = self.read('[include]\nfiles = ["config/binds.toml", "config/look.toml"]\n')
        shown = state["includes"]
        self.assertEqual([f["name"] for f in shown["files"]], ["config/binds.toml", "config/look.toml"])
        self.assertEqual(shown["keybinds"], [
            {"key": "Mod+Return", "action": "spawn kitty", "file": 1, "also": []},
            {"key": "Mod+Q", "action": "window-close", "file": 1, "also": []}])
        self.assertEqual(shown["fields"], {"input.cursor.size": {"value": 40, "file": 2, "also": []}})
        self.assertEqual(shown["editors"]["window_rule"][0]["values"], {"match.app_id": "mpv", "opacity": 0.9})
        self.assertEqual((shown["editors"]["output"][0]["name"], shown["editors"]["output"][0]["file"]), ("DP-1", 2))
        self.assertEqual(shown["maps"]["environment"][0]["value"], "wayland")
        self.assertEqual(shown["maps"]["beziers"][0]["value"], "[0.1, 0.9, 0.2, 1.0]")
        self.assertEqual(shown["maps"]["global_shortcuts"][0]["value"], [["talk", "Mod+M"]])
        # the config itself has none of it: edits and saves still see only its own settings
        self.assertEqual(state["keybinds"]["rows"], [])
        self.assertEqual(state["editors"]["window_rule"], [])
        self.assertIsNone(state["fields"]["input.cursor.size"])

    def test_an_entry_set_in_two_files_names_both(self):
        self.write("a.toml", "[output.DP-1]\nscale = 1.5\n")
        self.write("b.toml", '[output.DP-1]\nmode = "1920x1080"\n')
        entry = self.read('include.files = ["a.toml", "b.toml"]\n')["includes"]["editors"]["output"][0]
        self.assertEqual((entry["file"], entry["also"]), (2, [1]))
        self.assertEqual(entry["values"], {"scale": 1.5, "mode": "1920x1080"})

    def test_an_empty_list_in_the_config_drops_included_rules(self):
        self.write("a.toml", "[[window_rule]]\nopacity = 0.1\n")
        shown = self.read('window_rule = []\ninclude.files = ["a.toml"]\n')["includes"]
        self.assertEqual(shown["editors"]["window_rule"], [])

    def test_wrong_shapes_in_an_include_never_break_reading_the_config(self):
        self.write("odd.toml", """\
            keybinds = 4
            window_rule = "x"
            output = [1]
            environment = "x"
            global_shortcuts = [{ a = 1 }]
            layout = 1979-05-27
            [input.cursor]
            size = 1979-05-27
            [animation.beziers]
            soft = 07:32:00
        """)
        state = self.read('include.files = ["odd.toml"]\n[general]\nmod_key = "Alt"\n')
        self.assertEqual(state["fields"]["general.mod_key"], "Alt")
        self.assertEqual(state["includes"]["keybinds"], [])
        self.assertNotIn("input.cursor.size", state["includes"]["fields"])

    def test_community_shader_presets_stay_on_the_effects_page(self):
        self.write("shaders/community/window/crt/effect.toml", '[effects.preset.crt]\nkind = "window"\n')
        shown = self.read('include.files = ["shaders/community/window/crt/effect.toml"]\n')
        self.assertTrue(shown["includes"]["files"][0]["managed"])
        self.assertEqual(shown["includes"]["editors"]["effect_preset"], [])
        self.assertEqual(shown["included"]["effect_preset"], ["crt"], "still offered as a choice")

    def test_a_save_writes_only_the_config(self):
        included = self.write("a.toml", "[layout]\ngap = 5\n")
        self.write("config.toml", 'include.files = ["a.toml"]\n')
        session = ConfigSession(self.path, os.path.join(self.root, "data"))
        report = session.save({"revision": session.read()["revision"], "fields": {"layout.gap": {"value": 7}}},
                              validate=False)
        self.assertTrue(report["saved"])
        with open(included, encoding="utf-8") as handle:
            self.assertEqual(handle.read(), "[layout]\ngap = 5\n")
        self.assertEqual(session.read()["fields"]["layout.gap"], 7)


if __name__ == "__main__":
    unittest.main()
