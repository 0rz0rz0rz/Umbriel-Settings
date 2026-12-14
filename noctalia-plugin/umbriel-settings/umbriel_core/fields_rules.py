"""Entry-editor fields: window, layer, workspace and security rules, outputs, input devices, scratchpads and
effect presets/pools, their groups, and `ENTRY_EDITORS`."""

from .fields import (
    ACCEL,
    HDR,
    LAYOUTS,
    ON_OFF,
    OUTPUT_VRR,
    TABS,
    TITLE_BAR_BUTTONS,
    VRR,
    F,
    dwindle,
    layout_fields,
    master,
    scrolling,
    stacking,
    struts,
)

MATCH_BOOLS = [("focused", "is_focused"), ("floating", "is_floating"), ("maximized to edges", "is_maximized_to_edges"),
               ("pinned", "is_pinned"), ("in scratchpad", "is_scratchpad"), ("only tiled window", "is_alone"),
               ("fullscreen", "is_fullscreen"), ("maximized", "is_maximized"),
               ("only window on workspace", "is_only_window"), ("is dialog", "is_dialog"),
               ("is cast target", "is_cast_target"), ("at startup (first 60 s)", "at_startup")]



def _title_bar_overrides():
    """{window-rule key: the Title bar setting or color it overrides}: `title_bar_<key>` for each of them, except
    the mode and the buttons, whose rule keys (`title_bar`, `title_bar_buttons`) are older and listed on their own."""
    groups = [dict(TABS["Appearance"])["Title bar"], dict(TABS["Colors"])["Title bar"]]
    return {"title_bar_" + field.path[-1]: field for fields in groups for field in fields
            if field.path[-1] not in ("mode", "buttons")}


# window-rule key -> the global Field it overrides (help.py words the help from the global setting's)
TITLE_BAR_OVERRIDES = _title_bar_overrides()


def _override(key, field):
    label = field.label if field.kind != "color" else field.label + " color"
    return F("Title bar " + label[:1].lower() + label[1:], key, field.kind, field.default, field.extra, True)


WINDOW_RULE = (
    [F("app_id (regex or [array])", "match.app_id", "strorlist", "", None, True),
     F("title (regex or [array])", "match.title", "strorlist", "", None, True),
     F("xdg_tag (regex or [array])", "match.xdg_tag", "strorlist", "", None, True),
     F("output (regex or [array])", "match.output", "strorlist", "", None, True),
     F("content_type", "match.content_type", "choice", "none", ["none", "photo", "video", "game"], True),
     F("layout", "match.layout", "enumset", None, LAYOUTS, True)]
    + [F("Match " + lbl, "match." + k, "bool", True, None, True) for lbl, k in MATCH_BOOLS]
    + [F("Open on output", "default_output", "str", "", None, True),
       F("Open on workspace", "default_workspace", "namenum", 1, None, True),
       F("Open in scratchpad", "default_scratchpad", "str", "", None, True),
       F("Open fullscreen", "default_fullscreen", "bool", True, None, True),
       F("Open floating", "default_floating", "bool", True, None, True),
       F("Open maximized", "default_maximize", "bool", True, None, True),
       F("Open maximized to edges", "default_maximize_to_edges", "bool", True, None, True),
       F("Takes focus", "default_focused", "bool", True, None, True),
       F("Open pinned", "default_pinned", "bool", True, None, True),
       F("Named scrolling column", "default_scrolling_column", "str", "", None, True),
       F("Column order", "default_scrolling_column_order", "int", 0, (-2147483648, 2147483647), True),
       F("Column display", "default_column_display", "choice", "normal", ["normal", "tabbed"], True),
       F("Attach modal dialogs to parent", "attach_to_parent", "bool", True, None, True),
       F("Floating size px", "default_floating_size_px", "table", {"width": 800, "height": 600}, ("width", "height"), True),
       F("Floating size fraction", "default_floating_size", "table", {"width": 0.5, "height": 0.5}, ("width", "height"), True),
       F("Scrolling extent px", "default_scrolling_extent_px", "int", 800, (1, 100000), True),
       F("Scrolling extent fraction", "default_scrolling_extent", "float", 0.5, (0.1, 4.0), True),
       F("Floating position", "default_position", "table", {"x": 0, "y": 0, "anchor": "center"}, ("x", "y", "anchor"), True),
       F("Opacity", "opacity", "float", 1.0, (0.0, 1.0), True),
       F("Dim behind", "dim_behind", "float", 0.0, (0.0, 1.0), True),
       F("Border effect when unfocused", "border_effect_unfocused", "bool", False, None, True),
       F("Blur", "blur", "bool", True, None, True),
       F("Blur popups", "blur_popups", "bool", True, None, True),
       F("Blur ignore alpha", "blur_ignore_alpha", "float", 0.4, (0.0, 1.0), True),
       F("Blur optimized", "blur_optimized", "bool", True, None, True),
       F("Confine pointer", "confine_pointer", "bool", False, None, True),
       F("Touchpad scroll factor", "touchpad_scroll_factor", "float", 1.0, (0.1, 10.0), True),
       F("Block screen capture", "block_capture", "bool", True, None, True),
       F("Allow shortcuts inhibit", "allow_shortcuts_inhibit", "bool", True, None, True),
       F("Background render", "background_render", "bool", False, None, True),
       F("Focus on activate", "focus_on_activate", "bool", False, None, True),
       F("VRR", "vrr", "choice", "always", VRR, True),
       F("Tearing", "tearing", "bool", True, None, True),
       F("HDR", "hdr", "choice", "auto", HDR, True),
       F("Border color focused", "border_color_focused", "color", "#7AA3FFFF", None, True),
       F("Border color unfocused", "border_color_unfocused", "color", "#292933FF", None, True),
       F("Border color outer", "border_color_outer", "color", "#1A1A1FFF", None, True),
       F("Border width", "border_width", "int", 2, (0, 100), True),
       F("Outer border width", "outer_border_width", "int", 0, (0, 100), True),
       F("Title bar", "title_bar", "choice", "on", ON_OFF, True),
       F("Title bar buttons", "title_bar_buttons", "list", ["close"], TITLE_BAR_BUTTONS, True)]
    + [_override(key, field) for key, field in TITLE_BAR_OVERRIDES.items()]
    + [       F("Corner radius", "corner_radius", "int", 10, (0, 100), True),
       F("Shadow", "shadow", "bool", True, None, True),
       F("Border effect", "border_effect", "str", "", None, True),
       F("Window effect", "window_effect", "str", "", None, True),
       F("Backdrop effect", "backdrop_effect", "str", "", None, True),
       F("Honor app blur requests", "blur_client_requests", "bool", True, None, True),
       F("Fullscreen inside the window", "windowed_fullscreen", "bool", True, None, True)])

LAYER_RULE = [
    F("namespace (regex or [array])", "match.namespace", "strorlist", "", None, True),
    F("layer", "match.layer", "choice", "top", ["background", "bottom", "top", "overlay"], True),
    F("Match at startup (first 60 s)", "match.at_startup", "bool", True, None, True),
    F("Blur", "blur", "bool", True, None, True),
    F("Blur popups", "blur_popups", "bool", True, None, True),
    F("Blur ignore alpha", "blur_ignore_alpha", "float", 0.4, (0.0, 1.0), True),
    F("Blur optimized", "blur_optimized", "bool", True, None, True),
    F("Dim behind", "dim_behind", "float", 0.0, (0.0, 1.0), True),
    F("Block screen capture", "block_capture", "bool", True, None, True),
]

WORKSPACE_RULE = (
    [F("Name", "name", "str", "", None, True), F("Index (1-64)", "index", "int", 1, (1, 64), True),
     F("Output", "output", "str", "", None, True), F("Home output", "home_output", "str", "", None, True),
     F("Keep when empty", "persistent", "bool", True, None, True),
     F("Order", "order", "int", 0, (-100000, 100000), True)]
    + layout_fields("layout", True) + struts("layout", True)
    + scrolling("layout", True) + master("layout", True) + dwindle("layout", True)
    + stacking("layout", True)
    + [F("Tab default display", "layout.tabs.default_display", "choice", "normal", ["normal", "tabbed"], True),
       F("Tab new position", "layout.tabs.new_tab_position", "choice", "end", ["end", "after_active"], True),
       F("Tab wrap focus", "layout.tabs.wrap_focus", "bool", True, None, True),
       F("Tab wheel switches tabs", "layout.tabs.scroll_switches_tabs", "bool", True, None, True),
       F("Tab middle click closes", "layout.tabs.middle_click_closes", "bool", False, None, True)])

SECURITY_RULE = [
    F("app_id (regex or [array])", "match.app_id", "strorlist", "", None, True),
    F("sandbox_engine (regex or [array])", "match.sandbox_engine", "strorlist", "", None, True),
    F("Allowed protocol globals (comma separated)", "allow_globals", "list", [], None, True),
]

OUTPUT = [
    F("Enabled", "enabled", "bool", True, None, True),
    F("Focus cursor here at startup", "focus_at_startup", "bool", False, None, True),
    F("Mode (e.g. 2560x1440@144)", "mode", "str", "", None, True),
    F("Position", "position", "table", [0, 0], ("x", "y"), True),
    F("Scale", "scale", "float", 1.0, (0.25, 4.0), True),
    F("Transform", "transform", "choice", "normal",
      ["normal", "90", "180", "270", "flipped", "flipped-90", "flipped-180", "flipped-270"], True),
    F("VRR", "vrr", "choice", "disabled", OUTPUT_VRR, True),
    F("Tearing", "tearing", "bool", False, None, True),
    F("Direct scanout", "direct_scanout", "bool", True, None, True),
    F("HDR", "hdr", "choice", "off", HDR, True),
    F("SDR white (cd/m2)", "sdr_white", "float", 203.0, (80.0, 1000.0), True),
    F("SDR transfer", "sdr_transfer", "choice", "gamma22", ["gamma22", "srgb"], True),
    F("SDR gamut", "sdr_gamut", "choice", "native", ["srgb", "native"], True),
    F("Color profile (none, edid or ICC path)", "color_profile", "combo", "none", ["none", "edid"], True),
    F("Bit depth", "bit_depth", "int", 8, (8, 10), True),
    F("Screen-cast effect", "screen_cast_effect", "str", "", None, True),
    F("Workspaces (\"dynamic\", \"global\", 5 or [\"A\",\"B\"])", "workspaces", "raw", "dynamic", None, True),
    F("Min workspaces", "min_workspaces", "int", 1, (1, 64), True),
    F("Cyclic workspaces", "cyclic_workspaces", "bool", False, None, True),
    F("Workspace axis", "workspace_axis", "choice", "vertical", ["vertical", "horizontal"], True),
    F("Layout mode", "layout.mode", "choice", "scrolling", LAYOUTS, True),
    F("Scrolling default width fraction", "layout.scrolling.default_extent_fraction", "float", 0.5, (0.1, 4.0), True),
    F("Screen effect", "screen_effect", "str", "", None, True),
]

INPUT_DEVICE = [
    F("Device name (exact, from libinput list-devices)", "name", "str", "", None, True),
    F("Enabled", "enabled", "bool", True, None, True),
    F("Keyboard layout", "layout", "str", "", None, True),
    F("Keyboard variant", "variant", "str", "", None, True),
    F("Keyboard model", "model", "str", "", None, True),
    F("Repeat rate", "repeat_rate", "int", 25, (0, 1000), True),
    F("Repeat delay", "repeat_delay", "int", 600, (0, 10000), True),
    F("XKB options", "options", "str", "", None, True),
    F("Tap to click", "tap", "bool", True, None, True),
    F("Tap and drag", "tap_and_drag", "bool", False, None, True),
    F("Drag lock", "drag_lock", "choice", "off", ["off", "timeout", "sticky"], True),
    F("Tap button map", "tap_button_map", "choice", "left_right_middle", ["left_right_middle", "left_middle_right"], True),
    F("Disable while typing", "disable_while_typing", "bool", True, None, True),
    F("Scroll button lock", "scroll_button_lock", "bool", False, None, True),
    F("Natural scroll", "natural_scroll", "bool", False, None, True),
    F("Left handed", "left_handed", "bool", False, None, True),
    F("Acceleration profile", "accel_profile", "combo", "flat", ACCEL, True),
    F("Sensitivity", "sensitivity", "float", 0.0, (-1.0, 1.0), True),
    F("Scroll method", "scroll_method", "choice", "two_finger", ["two_finger", "edge", "none"], True),
    F("Click method", "click_method", "choice", "clickfinger", ["button_areas", "clickfinger"], True),
    F("Scroll button", "scroll_button", "choice", "MouseBack",
      ["MouseLeft", "MouseRight", "MouseMiddle", "MouseBack", "MouseForward"], True),
]

SCRATCHPAD = [F("Name", "name", "str", "", None, True),
              F("Spawn when empty (command)", "spawn_when_empty", "str", "", None, True),
              F("Keep window size proportional across monitors", "proportional_size", "bool", False, None, True),
              F("Hide when empty", "hide_when_empty", "bool", False, None, True),
              F("Hide when a window behind it is used", "modal", "bool", True, None, True),
              F("Stay up across workspace switches", "sticky", "bool", False, None, True),
              F("Catch apps launched while shown", "capture_launches", "bool", True, None, True)]

EFFECT_KINDS = ["animation", "border", "window", "backdrop", "screen", "cursor"]
EFFECT_PRESET_GROUPS = [
    ("Preset", [
        F("Kind", "kind", "choice", "window", EFFECT_KINDS),
        F("Shader file (relative to this config)", "shader", "str", "", None, True),
        F("Enable palette uniforms", "palette", "bool", False, None, True),
    ]),
    ("Border-only settings", [
        F("Padding (px)", "padding", "int", 0, (0, 1024), True),
        F("Speed", "speed", "float", 1.0, (0.0, 10.0), True),
        F("Animated", "animated", "bool", True, None, True),
        F("Window overlay preset", "overlay", "str", "", None, True),
        F("Light spread (px)", "light.spread", "int", 80, (1, 256), True),
        F("Light intensity", "light.intensity", "float", 1.0, (0.0, 4.0), True),
        F("Light threshold", "light.threshold", "float", 0.5, (0.0, 1.0), True),
    ]),
    ("Cursor-only settings", [
        F("Radius (px; 0 covers the output)", "radius", "int", 0, (0, 4096), True),
    ]),
]
EFFECT_POOL_GROUPS = [
    ("Pool", [
        F("Kind", "kind", "choice", "window", ["border", "window", "screen", "cursor"]),
        F("Preset names", "choose", "list", [], None),
        F("Selection policy", "selection", "choice", "unused_first",
          ["unused_first", "round_robin", "random"], True),
    ]),
]


def regroup(fields, rules):
    """Split a flat field list into titled groups; the first matching rule wins.

    `rules` is [(title, predicate(path) -> bool), ...]. Empty groups are dropped.
    """
    out = {t: [] for t, _ in rules}
    for f in fields:
        for t, pred in rules:
            if pred(f.path):
                out[t].append(f)
                break
    return [(t, fs) for t, fs in out.items() if fs]


LOOK_KEYS = ("opacity", "dim_behind", "corner_radius", "shadow", "outer_border_width", "window_effect",
             "backdrop_effect")
WINDOW_RULE_GROUPS = regroup(WINDOW_RULE, [
    ("Match (which windows)", lambda p: p[0] == "match"),
    ("Open placement", lambda p: p[0].startswith("default_") or p[0] == "attach_to_parent"),
    ("Look (opacity, blur, borders, title bar)",
     lambda p: p[0] in LOOK_KEYS or p[0].startswith(("blur", "border", "title_bar"))),
    ("Behavior (pointer, VRR, HDR, ...)", lambda p: True),
])
WORKSPACE_RULE_GROUPS = regroup(WORKSPACE_RULE, [
    ("Identity", lambda p: p[0] in ("name", "index", "output", "home_output", "persistent", "order")),
    ("Struts", lambda p: "struts" in p),
    ("Scrolling layout", lambda p: "scrolling" in p),
    ("Master layout", lambda p: "master" in p),
    ("Dwindle layout", lambda p: "dwindle" in p),
    ("Stacking layout", lambda p: "stacking" in p),
    ("Tab groups", lambda p: "tabs" in p),
    ("Layout", lambda p: True),
])
# A scratchpad takes the same layout keys as a [[workspace]] (Umbriel defaults it to stacking when no mode is set).
SCRATCHPAD_LAYOUT_GROUPS = [(t if t != "Layout" else "Layout (as in workspace rules)", fs)
                            for t, fs in WORKSPACE_RULE_GROUPS if t != "Identity"]
OUTPUT_GROUPS = regroup(OUTPUT, [
    ("Basics", lambda p: p[0] in ("enabled", "focus_at_startup", "mode", "position", "scale", "transform")),
    ("Display features (VRR, HDR, ...)",
     lambda p: p[0] in ("vrr", "tearing", "direct_scanout", "hdr", "sdr_white", "sdr_transfer",
                       "sdr_gamut", "color_profile", "bit_depth", "screen_cast_effect")),
    ("Workspaces and layout", lambda p: True),
])


# Entry editors (plain data here, so schema checks need no tomlkit; entry_ops edits them).
# id: (page, title, TOML path, mode, groups, collapsible)
ENTRY_EDITORS = {
    "output": ("Outputs", "Outputs (connector or monitor)", "output", "map", OUTPUT_GROUPS, True),
    "window_rule": ("Window rules", "[[window_rule]]", "window_rule", "aot", WINDOW_RULE_GROUPS, True),
    "layer_rule": ("Layer rules", "[[layer_rule]]", "layer_rule", "aot", [("Layer rule", LAYER_RULE)], False),
    "workspace": ("Workspace rules", "[[workspace]]", "workspace", "aot", WORKSPACE_RULE_GROUPS, True),
    "security_context_rule": ("Security rules", "[[security_context_rule]]", "security_context_rule", "aot",
                              [("Security context rule", SECURITY_RULE)], False),
    "scratchpad": ("Scratchpads", "[[scratchpad]]", "scratchpad", "aot", [("Scratchpad", SCRATCHPAD)] + SCRATCHPAD_LAYOUT_GROUPS, False),
    "input_device": ("Input devices", "[[input.device]]", "input.device", "aot",
                     [("Device override", INPUT_DEVICE)], False),
    "effect_preset": ("Effects", "Effect presets", "effects.preset", "map", EFFECT_PRESET_GROUPS, True),
    "effect_pool": ("Effects", "Effect pools", "effects.pool", "map", EFFECT_POOL_GROUPS, True),
}


def schema_prefix(editor_id):
    """Schema path prefix of an entry editor's fields, e.g. 'window_rule[]' or 'output.<name>'."""
    _, _, path, mode, _, _ = ENTRY_EDITORS[editor_id]
    return path + (".<name>" if mode == "map" else "[]")
