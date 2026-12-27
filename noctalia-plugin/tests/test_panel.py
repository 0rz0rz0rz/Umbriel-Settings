import json
import re
import shutil
import subprocess
import unittest

from support import CONFIG, PLUGIN, PLUGIN_ROOT, ConfigTestCase


class ManifestTests(unittest.TestCase):
    def test_plugin_directory_matches_manifest_id(self):
        manifest = (PLUGIN / "plugin.toml").read_text()
        match = re.search(r'^id\s*=\s*"([^"]+)"', manifest, re.MULTILINE)
        self.assertIsNotNone(match)
        self.assertEqual(match.group(1).split("/")[-1], PLUGIN.name)

    def test_manifest_declares_the_bar_widget_and_panel(self):
        manifest = (PLUGIN / "plugin.toml").read_text()
        self.assertRegex(manifest, r'\[\[widget\]\]\s+id\s*=\s*"settings"\s+entry\s*=\s*"bar\.luau"')
        self.assertRegex(manifest, r'\[\[panel\]\]\s+id\s*=\s*"main"')

    def test_every_command_the_helper_runs_is_a_declared_dependency(self):
        # community rule: plugin.toml `dependencies` (and README Requirements) name every command the plugin runs
        import tomllib
        declared = set(tomllib.loads((PLUGIN / "plugin.toml").read_text())["dependencies"])
        launch = re.compile(r'(?:subprocess\.(?:run|Popen|call|check_call|check_output)\(\s*\[\s*'
                            r'|shutil\.which\(\s*)"([A-Za-z0-9._-]+)"')
        sources = sorted(PLUGIN.glob("*.py")) + sorted((PLUGIN / "umbriel_core").glob("*.py"))
        for path in sources:
            for command in launch.findall(path.read_text(encoding="utf-8")):
                self.assertIn(command, declared, f"{path.name} runs {command}")
        readme = (PLUGIN / "README.md").read_text(encoding="utf-8").split("## Requirements", 1)[1].split("\n## ")[0]
        for command in declared - {"python-tomlkit"}:
            self.assertIn(f"`{command}`", readme, "README Requirements")

    def test_every_luau_file_starts_with_nonstrict(self):
        # the community-plugins convention, matching that repo's .luaurc (a plain comment to Lua)
        for path in sorted(PLUGIN.rglob("*.luau")):
            self.assertEqual(path.read_text(encoding="utf-8").split("\n", 1)[0], "--!nonstrict", path.name)


@unittest.skipUnless(shutil.which("lua"), "lua is required for the panel harness")
class PanelHarnessTests(ConfigTestCase):
    """Runs the Luau panel under plain Lua with a mocked API; helper replies come from the real helper."""

    def helper(self, command, request):
        return self.ok(command, request)

    def fixtures(self, config_text, saved=True):
        """Write the helper replies the Lua harness serves: meta, search index, state, desktop, save result."""
        self.config.write_text(config_text)
        fixtures = self.root / "fixtures"
        fixtures.mkdir(exist_ok=True)
        meta = self.helper("meta", {})
        (fixtures / "meta.json").write_text(json.dumps(meta["meta"]))
        (fixtures / "search.json").write_text(json.dumps(meta["search"]))
        state = self.helper("read", {"config": str(self.config)})
        (fixtures / "state.json").write_text(json.dumps(state))
        (fixtures / "desktop.json").write_text(json.dumps(self.helper("desktop", {})))
        if saved:
            saved = self.helper("save", {"config": str(self.config), "changes": {
                "revision": state["revision"], "fields": {"general.mod_key": {"value": "Alt"}}}})
        (fixtures / "saved.json").write_text(json.dumps(saved or state))
        return fixtures

    def run_lua(self, script, fixtures, marker, *extra):
        result = subprocess.run(["lua", str(PLUGIN_ROOT / "tests" / script), str(PLUGIN), str(fixtures), *extra],
                                capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn(marker, result.stdout)
        return result.stdout

    def test_panel_and_app_flows(self):
        fixtures = self.fixtures(CONFIG)
        for script, marker in (("panel_test.lua", "panel ok"), ("state_test.lua", "state ok"),
                               ("app_test.lua", "app ok"), ("outputs_test.lua", "outputs ok"),
                               ("shaders_test.lua", "shaders ok"), ("recovery_test.lua", "recovery ok"),
                               ("cursor_store_test.lua", "cursor store ok"),
                               ("cursor_themes_test.lua", "cursor themes ok"), ("icons_test.lua", "icons ok"),
                               ("icon_store_test.lua", "icon store ok"), ("shortcuts_test.lua", "shortcuts ok"),
                               ("sources_test.lua", "sources ok")):
            with self.subTest(script=script):
                self.run_lua(script, fixtures, marker)

    def test_settings_from_include_files(self):
        folder = self.config.parent / "config"
        folder.mkdir()
        (folder / "binds.toml").write_text('[keybinds]\n"Mod+Return" = "spawn kitty"\n"Mod+Q" = "window-close"\n')
        (folder / "look.toml").write_text('''\
[input.cursor]
size = 40
[environment]
INCLUDED_VAR = "yes"
[[window_rule]]
match.app_id = "mpv"
opacity = 0.9
''')
        fixtures = self.fixtures('''\
[include]
files = ["config/binds.toml", "config/look.toml", "config/gone.toml"]
optional.files = ["config/later.toml"]
[keybinds]
"mod+q" = "window-close"
''', saved=False)
        for layout in ("panel", "app"):
            with self.subTest(layout=layout):
                self.run_lua("included_test.lua", fixtures, "included ok", layout)

    @staticmethod
    def large_config(part, parts):
        """Every `parts`-th of the large config's settings, from number `part`, as TOML after CONFIG's own."""
        def each(count):
            return range(part, count, parts)
        environment = "".join(f'BUDGET_VAR_{i} = "value {i}"\n' for i in each(100))
        keybinds = "".join(f'"super+shift+alt+k{i}" = "spawn budget-command-{i}"\n' for i in each(400))
        text = CONFIG if part == 0 else "[environment]\n[keybinds]\n"
        text = text.replace("[environment]\n", "[environment]\n" + environment)
        text = text.replace("[keybinds]\n", "[keybinds]\n" + keybinds)
        text += "".join(f'\n[[window_rule]]\nmatch = {{ app_id = "^budget-entry-{i}$" }}\nopacity = 0.9\n'
                        for i in each(300))
        text += "".join(f'\n[[workspace]]\nindex = {i + 1}\n' for i in each(60))
        text += "".join(f'\n[output.BUDGET-{i}]\nscale = 1.0\n' for i in each(50))
        text += "\n[animation.beziers]\n" + "".join(f"budget_b{i} = [0.3, 1.4, 0.6, 1.0]\n" for i in each(60))
        text += "\n[animation.springs]\n" + "".join(
            f"budget_s{i} = {{ damping = 0.4, stiffness = {100 + i * 10} }}\n" for i in each(60))
        return text

    def check_budget(self, text):
        fixtures = self.fixtures(text, saved=False)
        for layout in ("panel", "app"):  # the app also redraws its sidebar with every callback
            with self.subTest(layout=layout):
                # CPU time on a shared runner is noisy: a real regression is slow in every run, noise is not
                runs = []
                for _ in range(3):
                    result = subprocess.run(["lua", str(PLUGIN_ROOT / "tests" / "budget_test.lua"), str(PLUGIN),
                                             str(fixtures), layout], capture_output=True, text=True)
                    runs.append(result)
                    if result.returncode == 0:
                        break
                self.assertEqual(runs[-1].returncode, 0, "\n---\n".join(run.stdout + run.stderr for run in runs))
                self.assertIn("budget ok", runs[-1].stdout)
                self.assertRegex(runs[-1].stdout, rf"budget {layout}: \d+ callbacks, slowest")

    def test_callbacks_stay_within_cpu_budget_on_a_large_config(self):
        self.check_budget(self.large_config(0, 1))

    def test_callbacks_stay_within_cpu_budget_on_a_large_split_config(self):  # as many settings, half of them included
        (self.config.parent / "more.toml").write_text(self.large_config(1, 2))
        self.check_budget('include.files = ["more.toml"]\n' + self.large_config(0, 2))

    def test_bar_shows_unsaved_count_and_toggles_panel(self):
        subprocess.run(["lua", str(PLUGIN_ROOT / "tests" / "bar_test.lua"), str(PLUGIN / "bar.luau")], check=True)


if __name__ == "__main__":
    unittest.main()
