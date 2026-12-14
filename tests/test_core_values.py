"""Field value conversion, defaults, help coverage and keybind checks in umbriel_core (no Qt)."""

import unittest

import tomlkit

from umbriel_core import fields, fields_rules, keybinds
from umbriel_core.fields import F
from umbriel_core.help import FIELD_HELP, GROUP_HELP, setting_help_text
from umbriel_core.tomlops import getp, parse_toml_value
from umbriel_core.values import apply_value, from_ui, to_ui

SIZE = F("Floating size px", "default_floating_size_px", "table",
         {"width": 800, "height": 600}, ("width", "height"), True)
POSITION = F("Position", "position", "table", [0, 0], ("x", "y"), True)


def write(text, field, ui_value, schema_option=None):
    """Apply one UI value to a parsed document like a save does and return the resulting text."""
    doc = tomlkit.parse(text)
    value = None if ui_value is None else from_ui(field, ui_value, schema_option)
    apply_value(doc, field, value, field.default)
    return doc.as_string()


class ParseTomlValueTests(unittest.TestCase):
    def test_accepts_single_values(self):
        self.assertEqual(parse_toml_value("[0.333, 0.5]"), [0.333, 0.5])
        self.assertEqual(parse_toml_value("{ width = 800, height = 600 }"), {"width": 800, "height": 600})
        self.assertEqual(parse_toml_value('"dynamic" # comment'), "dynamic")

    def test_rejects_extra_keys_tables_and_invalid_toml(self):
        for text in ("1\nfoo = 2", "[1]\n[extra]\nkey = 1", "1\n[[window_rule]]", "[1, "):
            with self.subTest(text=text), self.assertRaises(ValueError):
                parse_toml_value(text)


class FromUiTests(unittest.TestCase):
    def test_raw_field_rejects_trailing_keys_instead_of_dropping_them(self):
        field = F("Position ([x, y])", "position", "raw", [0, 0], None, True)
        with self.assertRaisesRegex(ValueError, "Position"):
            from_ui(field, "[0, 0]\nscale = 2")
        self.assertEqual(from_ui(field, "[10, 20]"), [10, 20])
        self.assertEqual(from_ui(F("Open on workspace", "default_workspace", "raw", 1, None, True), '"music"'),
                         "music")

    def test_a_number_or_a_name_is_written_as_the_one_it_looks_like(self):
        field = F("Open on workspace", "default_workspace", "namenum", 1, None, True)
        self.assertEqual(from_ui(field, " 2 "), 2)
        self.assertEqual(from_ui(field, "music"), "music")
        self.assertEqual(from_ui(field, "2nd"), "2nd")
        self.assertEqual((to_ui(field, 3), to_ui(field, "music")), ("3", "music"))
        # a workspace named "4" (Umbriel 1.0 named workspaces) stays a name: quoted in the box, a string in TOML
        self.assertEqual(to_ui(field, "4"), '"4"')
        self.assertEqual(from_ui(field, '"4"'), "4")
        self.assertEqual(from_ui(field, '"music"'), "music")
        for bad in ("", "  ", None, 4, '""'):
            with self.assertRaises(ValueError):
                from_ui(field, bad)

    def test_numbers_respect_kind_and_schema_bounds(self):
        width = F("Border width", "border_width", "int", 2)
        self.assertEqual(from_ui(width, 4.0), 4)
        self.assertIsInstance(from_ui(width, 4.0), int)
        for bad in (2.5, True, "3", float("nan")):
            with self.subTest(value=bad), self.assertRaises(ValueError):
                from_ui(width, bad)
        with self.assertRaisesRegex(ValueError, "between 0 and 10"):
            from_ui(width, 11, {"min": 0, "max": 10})
        opacity = F("Opacity", "opacity", "float", 1.0)
        self.assertEqual(from_ui(opacity, -0.5, {"min": -1, "max": 1}), -0.5)
        self.assertEqual(from_ui(opacity, 2.0), 2.0)

    def test_colors_choices_and_lists(self):
        color = F("Color", "color", "color", "#112233")
        self.assertEqual(from_ui(color, " #aabbcc80 "), "#AABBCC80")
        for bad in ("aabbcc", "#abc", "#GGHHII"):
            with self.subTest(color=bad), self.assertRaises(ValueError):
                from_ui(color, bad)
        layout = F("Layout", "layout", "choice", "scrolling", fields.LAYOUTS)
        self.assertEqual(from_ui(layout, "master", {"values": fields.LAYOUTS}), "master")
        with self.assertRaisesRegex(ValueError, "choose one of"):
            from_ui(layout, "tiles", {"values": fields.LAYOUTS})
        # Lua encodes an empty list as an empty table, which arrives as {}.
        self.assertEqual(from_ui(F("Files", "files", "list", []), {}), [])
        self.assertEqual(from_ui(F("Files", "files", "list", []), [" a ", "", "b"]), ["a", "b"])
        self.assertEqual(from_ui(F("Run", "run", "command_list", []), [" a b ", "  "]), [" a b "])

    def test_table_fields_keep_integer_keys_and_fill_defaults(self):
        value = from_ui(SIZE, {"width": 1000.0})
        self.assertEqual(value, {"width": 1000, "height": 600})
        self.assertIsInstance(value["width"], int)
        self.assertEqual(from_ui(POSITION, {"x": 1920}), [1920, 0])
        with self.assertRaises(ValueError):
            from_ui(SIZE, {"width": True})


class ApplyValueTests(unittest.TestCase):
    def test_unchanged_partial_table_is_not_rewritten(self):
        text = "default_floating_size_px = {width = 1000}\n"
        current = to_ui(SIZE, getp(tomlkit.parse(text), SIZE.path))
        self.assertEqual(current, {"width": 1000})
        self.assertEqual(write(text, SIZE, {"width": 1000, "height": 700}),
                         "default_floating_size_px = {width = 1000, height = 700}\n")

    def test_enabling_writes_an_inline_table_and_disabling_removes_it(self):
        self.assertEqual(write("", SIZE, {}), "default_floating_size_px = {width = 800, height = 600}\n")
        self.assertEqual(write("default_floating_size_px = {width = 800, height = 600}\n", SIZE, None), "")
        self.assertEqual(write("", POSITION, {"x": 1920}), "position = [1920, 0]\n")

    def test_non_optional_default_is_not_written_and_comments_survive(self):
        width = F("Border width", "general.border_width", "int", 2)
        self.assertEqual(write("", width, 2), "")
        text = "[general]\n# keep me\nborder_width = 2 # inline\n"
        self.assertEqual(write(text, width, 4), "[general]\n# keep me\nborder_width = 4 # inline\n")


class HelpCoverageTests(unittest.TestCase):
    def test_help_text_includes_field_help(self):
        field = F("Enabled", "general.enabled", "bool", False, None, True)
        self.assertIn(FIELD_HELP["Enabled"], setting_help_text(field, "Session"))

    def test_every_window_rule_match_condition_has_its_own_help(self):
        for field in fields_rules.WINDOW_RULE:
            if field.label.startswith("Match "):
                with self.subTest(label=field.label):
                    self.assertIn(field.label, FIELD_HELP)
                    self.assertNotIn("rules rule", setting_help_text(field, "Match"))

    def test_help_keys_match_existing_labels_and_groups(self):
        """FIELD_HELP is keyed by label, so renaming a field silently orphans its help."""
        labels, groups = set(), set()

        def visit(value):
            if isinstance(value, fields.Field):
                labels.add(value.label)
            elif isinstance(value, (list, tuple)):
                if len(value) == 2 and isinstance(value[0], str) and isinstance(value[1], list):
                    groups.add(value[0])
                for item in value:
                    visit(item)
            elif isinstance(value, dict):
                for item in value.values():
                    visit(item)

        for module in (fields, fields_rules):
            for name, value in vars(module).items():
                if name.isupper():
                    visit(value)
        self.assertEqual(sorted(set(FIELD_HELP) - labels), [])
        self.assertEqual(sorted(set(GROUP_HELP) - groups), [])

    def test_labels_carry_no_bracket_notes(self):
        from umbriel_core.help import split_label
        from umbriel_core.meta import build_meta
        meta = build_meta({})
        self.assertEqual([f["label"] for f in meta["fields"].values() if "(" in f["label"]], [])
        self.assertEqual([g["title"] for page in meta["pages"].values() for g in page.get("groups", [])
                          if "(restart)" in g["title"]], [])
        self.assertEqual(split_label("Hide after inactivity (ms, 0 = never)"),
                         ("Hide after inactivity", {"unit": "ms", "special": {"value": 0, "label": "Never"}}))
        self.assertEqual(split_label("app_id (regex or [array])"),
                         ("App ID", {"hint": "regex or list of regexes"}))
        self.assertEqual(split_label("Buttons (comma separated)"), ("Buttons", {}))
        self.assertTrue(meta["fields"]["general.autostart"]["restart"])

    def test_every_group_has_help_that_fits_its_page(self):
        from umbriel_core.meta import build_meta
        meta = build_meta({})
        missing = [(page, group["title"]) for page, info in meta["pages"].items()
                   for group in info.get("groups", []) if not group["help"]]
        missing += [(editor["page"], group["title"]) for editor in meta["editors"].values()
                    for group in editor["groups"] if not group["help"]]
        self.assertEqual(missing, [])
        input_general = next(g for g in meta["pages"]["Input"]["groups"] if g["title"] == "General")
        self.assertNotIn("color", input_general["help"])


def schema_fields():
    """(schema path, field) for every page and entry-editor field, as meta describes them."""
    from umbriel_core import entry_ops
    for groups in fields.TABS.values():
        for _, group_fields in groups:
            for field in group_fields:
                yield ".".join(field.path), field
    for eid, (_, _, _, _, groups, _) in entry_ops.ENTRY_EDITORS.items():
        prefix = entry_ops.schema_prefix(eid)
        for _, group_fields in groups:
            for field in group_fields:
                yield f"{prefix}.{'.'.join(field.path)}", field


class DetailedHelpTests(unittest.TestCase):
    def test_every_setting_has_its_own_help(self):
        """No setting falls back to the generic "Set the x used by y." line."""
        from umbriel_core.help_paths import PATH_HELP
        generic = [path for path, field in schema_fields()
                   if path not in PATH_HELP and field.label not in FIELD_HELP
                   and not field.label.startswith("Match ") and field.path != ("input", "cursor", "theme")]
        self.assertEqual(generic, [])

    def test_help_paths_name_existing_settings(self):
        from umbriel_core.help_paths import PATH_HELP
        from umbriel_core.help_values import KEY_HELP, VALUE_HELP
        known = dict(schema_fields())
        sub_keys = {f"{path}.{key}" for path, field in known.items() if field.kind == "table"
                    for key in field.extra}
        self.assertEqual(sorted(set(PATH_HELP) - set(known)), [])
        self.assertEqual(sorted(set(VALUE_HELP) - set(known) - sub_keys), [])
        self.assertEqual(sorted(path for path in KEY_HELP if known.get(path) is None
                                or known[path].kind != "table"), [])
        for path, keys in KEY_HELP.items():
            self.assertEqual(sorted(set(keys) - set(known[path].extra)), [], path)

    def test_value_help_covers_exactly_the_choices(self):
        from umbriel_core.help_values import VALUE_HELP
        for path, field in schema_fields():
            if path in VALUE_HELP and field.kind in ("choice", "combo", "enumset", "list"):
                with self.subTest(path=path):
                    self.assertEqual(sorted(VALUE_HELP[path]), sorted(map(str, field.extra)))
                    self.assertNotIn("Options:", setting_help_text(field, "Group", path))

    def test_choice_help_lines_up_with_choices(self):
        from umbriel_core.meta import build_meta
        schema = {"appearance.title_bar.mode": {"type": "enum", "values": ["forced", "off", "on", "negotiated"]},
                  "window_rule[].default_position.anchor": {"type": "enum", "values": ["center", "top_left"]}}
        meta = build_meta(schema)["fields"]
        mode = meta["appearance.title_bar.mode"]
        self.assertEqual(mode["choices"], ["forced", "off", "on", "negotiated"])
        self.assertIn("Never", mode["choice_help"][1])
        self.assertIn("decoration negotiation", mode["search"])
        position = meta["window_rule:default_position"]
        self.assertEqual(position["key_labels"], ["X", "Y", "Anchor"])
        self.assertEqual(position["key_choices"], {"anchor": ["center", "top_left"]})
        self.assertEqual(position["key_choice_labels"]["anchor"], ["Center", "Top left"])
        self.assertIn("Top-left corner", position["key_choice_help"]["anchor"][1])
        self.assertIn("usable area", position["key_help"][2])
        self.assertNotIn("key_choices", meta["output:position"])

    def test_value_sets_offer_their_values(self):
        from umbriel_core.meta import build_meta
        meta = build_meta({})["fields"]
        layout = meta["window_rule:match.layout"]
        self.assertEqual((layout["kind"], layout["values"], layout["empty"]),
                         ("enumset", ["scrolling", "dwindle", "master", "stacking"], "unset"))
        self.assertEqual(meta["layout.new_exits_fullscreen"]["empty"], "array")  # [] = nothing exits fullscreen
        buttons = meta["window_rule:title_bar_buttons"]
        self.assertEqual((buttons["kind"], buttons["value_labels"]), ("list", ["Minimize", "Maximize", "Close"]))
        self.assertNotIn("values", meta["general.autostart"])
        # without a schema, the documented anchors still make a select
        self.assertEqual(len(meta["window_rule:default_position"]["key_choices"]["anchor"]), 9)


    def test_schema_check_names_values_without_help(self):
        from umbriel_core.schema import values_without_help
        schema = {"options": [
            {"path": "output.<name>.vrr", "type": "enum", "values": ["disabled", "always", "fullscreen", "game"]},
            {"path": "output.<name>.workspaces", "type": "int_or_string_array", "values": ["dynamic"]},
            {"path": "appearance.border_width", "type": "int"},
        ]}
        self.assertEqual(values_without_help(schema), ["output.<name>.vrr = game"])


class ValueSetTests(unittest.TestCase):
    EXITS = F("New window exits fullscreen", "layout.new_exits_fullscreen", "enumset", [],
              fields.EXITS_FULLSCREEN, True)
    BUTTONS = F("Title bar buttons", "title_bar_buttons", "list", ["close"], fields.TITLE_BAR_BUTTONS, True)

    def test_enumset_reads_a_single_name_as_a_list(self):
        self.assertEqual(to_ui(self.EXITS, tomlkit.string("floating")), ["floating"])
        self.assertEqual(to_ui(self.EXITS, parse_toml_value('["pinned", "tiled"]')), ["pinned", "tiled"])

    def test_enumset_writes_known_values_in_set_order(self):
        self.assertEqual(from_ui(self.EXITS, ["pinned", "tiled"]), ["tiled", "pinned"])
        self.assertEqual(from_ui(self.EXITS, {}), [])  # Lua's empty table
        with self.assertRaisesRegex(ValueError, "maximized is not one of"):
            from_ui(self.EXITS, ["maximized"])
        self.assertEqual(write("[layout]\n", self.EXITS, ["all", "floating"]),
                         '[layout]\nnew_exits_fullscreen = ["floating", "all"]\n')

    def test_a_list_of_fixed_values_keeps_its_order_but_refuses_unknown_and_repeated_values(self):
        self.assertEqual(from_ui(self.BUTTONS, ["close", "minimize"]), ["close", "minimize"])
        self.assertEqual(from_ui(self.BUTTONS, []), [])
        with self.assertRaisesRegex(ValueError, "once"):
            from_ui(self.BUTTONS, ["close", "close"])
        with self.assertRaisesRegex(ValueError, "not one of"):
            from_ui(self.BUTTONS, ["shade"])


class KeybindCheckTests(unittest.TestCase):
    def test_duplicate_shortcuts_are_rejected_ignoring_case_and_spaces(self):
        keybinds.check_shortcut_conflicts(["Super+Q", "Super+W", "", "  "])
        with self.assertRaisesRegex(ValueError, "duplicates"):
            keybinds.check_shortcut_conflicts(["Super+Q", " super+q "])

    def test_incomplete_actions_are_rejected(self):
        keybinds.check_action("Super+Return", "spawn kitty")
        keybinds.check_action("Super+Return", "spawn-floating kitty")
        for action in ("spawn", "spawn <cmd...>", "focus <direction>", "spawn-floating", "spawn-floating <cmd...>"):
            with self.subTest(action=action), self.assertRaises(ValueError):
                keybinds.check_action("Super+X", action)


if __name__ == "__main__":
    unittest.main()


class CurveValueTests(unittest.TestCase):
    def parse(self, editor, text):
        from umbriel_core.entry_ops import map_value_from_ui
        return map_value_from_ui(editor, "c", text)[1].as_string()

    def test_curves_need_no_brackets(self):
        self.assertEqual(self.parse("beziers", "0.05, 0.9, 0.1, 1"), "[0.05, 0.9, 0.1, 1]")
        self.assertEqual(self.parse("beziers", " 0.05 0.9  0.1 1 "), "[0.05, 0.9, 0.1, 1]")
        self.assertEqual(self.parse("beziers", "[0.2, 0, 0, 1]"), "[0.2, 0, 0, 1]")
        self.assertEqual(self.parse("springs", "1.0, 900"), "{ damping = 1.0, stiffness = 900 }")  # like spring:1,900
        self.assertEqual(self.parse("springs", "damping = 0.5, stiffness = 200"), "{ damping = 0.5, stiffness = 200 }")
        self.assertEqual(self.parse("springs", "{ damping = 1, stiffness = 900 }"), "{ damping = 1, stiffness = 900 }")

    def test_springs_need_both_values_in_range(self):
        for text, message in (("stiffness = 300", "need a damping"), ("1, 0", "stiffness must be"),
                              ("damping = 1, stiffness = 9, mass = 2", "not mass"), ("9, 900", "damping must be")):
            with self.subTest(text=text), self.assertRaisesRegex(ValueError, message):
                self.parse("springs", text)

    def test_curve_choices_offer_every_built_in_curve(self):
        from umbriel_core.fields import BUILTIN_CURVES, CURVES
        names = [name for name in CURVES if not name.startswith("spring:")]
        self.assertEqual(len(names), len(set(names)))
        self.assertEqual(sorted(set(names) - BUILTIN_CURVES), [])
        field = F("Curve", "animation.curve", "combo", "easeout", CURVES, True)
        self.assertNotIn("Options:", setting_help_text(field, "Defaults", "animation.curve"))

    def test_examples_are_valid_and_reach_meta(self):
        from umbriel_core.fields import BUILTIN_CURVES, MAP_EXAMPLES
        from umbriel_core.meta import build_meta
        for editor, examples in MAP_EXAMPLES.items():
            for name, value, _ in examples:
                with self.subTest(name=name):
                    self.assertEqual(self.parse(editor, value), value)
                    normalized = name.lower().replace("_", "").replace("-", "")
                    self.assertNotIn(normalized, BUILTIN_CURVES, "would replace Umbriel's built-in curve")
        maps = build_meta({})["maps"]
        self.assertEqual([e["name"] for e in maps["springs"]["examples"]], ["gentle", "crisp", "springy", "wobbly"])
        self.assertEqual(maps["environment"]["examples"], [])
        self.assertIn("overshoot", maps["beziers"]["builtin"])
        self.assertEqual(maps["springs"]["builtin"], maps["beziers"]["builtin"])
        self.assertEqual(maps["environment"]["builtin"], [])
