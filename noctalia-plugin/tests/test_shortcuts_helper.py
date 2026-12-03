"""Application shortcut overrides and the dropdown sources through the helper."""

import unittest

from test_umbriel_settings import ConfigHelperTestCase


class GlobalShortcutsTests(ConfigHelperTestCase):
    def test_meta_describes_the_page_and_read_has_no_rows_yet(self):
        state = self.read()
        self.assertEqual(state["maps"]["global_shortcuts"], [])

    def test_save_adds_changes_and_removes_shortcuts(self):
        state = self.read()
        report = self.save(state, maps=[
            {"editor": "global_shortcuts", "op": "set", "name": "org.example.App", "key": "push-to-talk",
             "value": "Mod+Shift+M"},
            {"editor": "global_shortcuts", "op": "set", "name": "org.example.App", "key": "overlay", "value": ""},
        ])
        text = self.config.read_text()
        self.assertIn('[global_shortcuts."org.example.App"]', text)
        self.assertIn('push-to-talk = "Mod+Shift+M"', text)
        self.assertEqual(report["state"]["maps"]["global_shortcuts"],
                         [["org.example.App", [["push-to-talk", "Mod+Shift+M"], ["overlay", ""]]]])
        state = self.read()
        self.save(state, maps=[{"editor": "global_shortcuts", "op": "remove", "name": "org.example.App",
                                "key": "overlay"}])
        self.assertNotIn("overlay", self.config.read_text())
        state = self.read()
        self.save(state, maps=[{"editor": "global_shortcuts", "op": "remove", "name": "org.example.App"}])
        self.assertNotIn("global_shortcuts", self.config.read_text())

    def test_the_review_names_the_shortcut(self):
        state = self.read()
        reply = self.ok("preview", {"config": str(self.config), "changes": {"revision": state["revision"], "maps": [
            {"editor": "global_shortcuts", "op": "set", "name": "a.b", "key": "go", "value": "Mod+G"}]}})
        self.assertIn("set a.b / go = Mod+G", [item["label"] for item in reply["summary"]])

    def test_bad_chords_and_ids_are_refused_and_write_nothing(self):
        before = self.config.read_text()
        state = self.read()
        for key, value in (("a", "Mod"), ("a", "Mod+MouseLeft"), ("", "Mod+A"), ("x" * 257, "Mod+A")):
            with self.subTest(key=key, value=value):
                reply = self.fails("save", {"config": str(self.config), "changes": {
                    "revision": state["revision"], "maps": [
                        {"editor": "global_shortcuts", "op": "set", "name": "org.x", "key": key, "value": value}]}})
                self.assertTrue(reply["error"])
        self.assertEqual(self.config.read_text(), before)

    def test_discovery_lists_the_applications(self):
        applications = self.ok("global-shortcuts")["global-shortcuts"]
        self.assertEqual(applications[0]["app"], "org.example.App")
        self.assertEqual(applications[0]["shortcuts"][0]["id"], "push-to-talk")

    def test_an_umbriel_session_without_the_command_gives_a_readable_error(self):
        reply = self.fails("global-shortcuts", env={**self.env, "OLD_UMBRIEL": "1"})
        self.assertIn("Log out and back in", reply["error"])


class ListChoicesTests(ConfigHelperTestCase):
    def test_unknown_source_is_an_error(self):
        self.assertIn("Unknown source", self.fails("list-choices", {"source": "nope"})["error"])

    def test_sources_answer_items_even_when_the_data_is_missing(self):
        for source in ("fonts", "input-devices", "drm-paths", "pci-addresses", "icc-profiles", "mime-types",
                       "keyboard-models"):
            with self.subTest(source=source):
                items = self.ok("list-choices", {"source": source})["items"]
                self.assertIsInstance(items, list)
                for item in items[:3]:
                    self.assertEqual(sorted(item), ["detail", "label", "value"])

    def test_mime_types_come_from_the_data_dirs(self):
        mime = self.root / "share" / "mime"
        mime.mkdir(parents=True)
        (mime / "types").write_text("text/x-test\napplication/x-test\n")
        items = self.ok("list-choices", {"source": "mime-types"})["items"]
        self.assertTrue({"text/x-test", "application/x-test"} <= {item["value"] for item in items})


if __name__ == "__main__":
    unittest.main()
