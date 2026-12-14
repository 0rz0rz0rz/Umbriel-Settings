"""What each value of a fixed-choice setting does, and what each key of a table setting means, keyed by schema path.

The ⓘ panel lists these under the setting's help (meta `choice_help`, `value_help`, `key_help`, `key_choice_help`).
Written from Umbriel's user documentation (docs/user/*.md).
"""

TITLE_BAR_MODES = {
    "on": "Follow the app's decoration preference; show the bar when it states none.",
    "negotiated": "Show the bar on Wayland windows only when decoration negotiation picks server-side decorations.",
    "forced": "Always show the bar, even on apps that draw their own title bar.",
    "off": "Never show Umbriel's title bar.",
}
TITLE_ALIGN = {
    "left": "Align the title to the left.",
    "center": "Center the title.",
    "right": "Align the title to the right.",
}
LAYOUT_MODES = {
    "scrolling": "Fixed-width columns in a strip you scroll through; windows keep their size.",
    "dwindle": "Each new window splits an existing tile in half.",
    "master": "One or more main windows beside a stack of the others.",
    "stacking": "Freely placed, overlapping windows, like a classic desktop.",
}
TAB_DISPLAY = {
    "normal": "Show the windows of a column side by side.",
    "tabbed": "Start each column as a tab group showing one window at a time.",
}
NEW_TAB_POSITION = {
    "end": "Add the window after the last tab.",
    "after_active": "Add the window right after the active tab.",
}
DRAG_LOCK = {
    "off": "The drag ends when the finger lifts.",
    "timeout": "The drag ends shortly after the finger lifts, so you can reposition the finger.",
    "sticky": "The drag holds until the next tap.",
}
ACCEL_PROFILES = {
    "flat": "Constant pointer speed, no acceleration.",
    "adaptive": "Fast movements move the pointer further.",
}
SCROLL_METHODS = {
    "two_finger": "Scroll by moving two fingers.",
    "edge": "Scroll by moving one finger along the right or bottom edge.",
    "none": "No touchpad scrolling.",
}
CLICK_METHODS = {
    "button_areas": "The bottom of the touchpad is split into left, middle and right button areas.",
    "clickfinger": "The number of fingers decides the button: one left, two right, three middle.",
}
TAP_BUTTON_MAPS = {
    "left_right_middle": "One-finger tap left click, two fingers right click, three fingers middle click.",
    "left_middle_right": "One-finger tap left click, two fingers middle click, three fingers right click.",
}
SCROLL_BUTTONS = {
    "MouseLeft": "The left button.",
    "MouseRight": "The right button.",
    "MouseMiddle": "The middle button (wheel click).",
    "MouseBack": "The back side button.",
    "MouseForward": "The forward side button.",
}
CLIENT_MAXIMIZE = {
    "column": "Fill the column, like the window-toggle-maximize action.",
    "edges": "Fill the usable area without struts, gaps or borders, like window-toggle-maximize-to-edges.",
}
CENTER_FOCUSED = {
    "never": "Never center on focus; scroll only as far as needed.",
    "always": "Center every newly focused column.",
    "on_overflow": "Center the focused column only when it and the column focus came from don't fit on screen together.",
}
MASTER_POSITION = {
    "left": "Master area on the left, stack on the right.",
    "right": "Master area on the right, stack on the left.",
    "center": "Master area in the middle, stack windows on both sides.",
}
EXITS_FULLSCREEN = {
    "tiled": "A tiled window in the dwindle or master layout.",
    "floating": "A floating window that is not pinned.",
    "pinned": "A pinned window.",
    "all": "Any window.",
}
VRR_MODES = {
    "disabled": "Never use adaptive sync.",
    "always": "Keep adaptive sync on whenever the display supports it.",
    "fullscreen": "Use adaptive sync while the active workspace has a fullscreen window.",
}
OUTPUT_VRR_MODES = {
    **VRR_MODES,
    "fullscreen_any": "Use adaptive sync while any fullscreen window is shown on the output, on any workspace.",
}
FOLLOWS_MOUSE = {
    "off": "Focus changes only by click, keybind or new window.",
    "sloppy": "Moving onto a window focuses it; focus given elsewhere (keybind, new window) stays until the pointer moves.",
    "always": "Like sloppy, and focus also follows the pointer after layout and workspace changes without moving it.",
}
HDR_MODES = {
    "off": "Keep the output in SDR.",
    "on": "Keep the output in HDR.",
    "auto": "Switch to HDR for fullscreen content with HDR metadata.",
    "fullscreen": "Switch to HDR for any fullscreen content.",
}
TITLE_BAR_BUTTONS = {
    "minimize": "Minimize (an underscore); shown only while the window can minimize.",
    "maximize": "Maximize or restore (a square); disabled for fixed-size windows.",
    "close": "Close the window (an X).",
}
EFFECT_KINDS = {
    "animation": "Runs during a window, workspace or layer animation.",
    "border": "Draws the window border ring.",
    "window": "Draws over each window's content.",
    "backdrop": "Replaces the blur behind a window; a window rule picks it with Backdrop effect.",
    "screen": "Draws over a whole output.",
    "cursor": "Draws around the pointer.",
}
GESTURES = {
    "none": "Nothing. When all four directions of a finger count do nothing, its swipes go to the app.",
    "workspaces": "Along the workspace axis switch workspaces, across it scroll the strip; in the overview move it.",
    "overview": "Open the workspace overview.",
    "overview_spread": "Open the spread overview (every window side by side).",
}
DROP_ZONE_ACTIONS = {
    "region": "The window takes the half or quarter of the screen.",
    "maximize": "The window maximizes instead, filling the usable area.",
    "none": "The zone catches nothing; a drop there stays a free drop.",
}
ANCHORS = {  # schema order
    "top_left": "Top-left corner; x goes right, y goes down.",
    "top_right": "Top-right corner; x goes left from the right edge, y goes down.",
    "bottom_left": "Bottom-left corner; x goes right, y goes up from the bottom edge.",
    "bottom_right": "Bottom-right corner; x goes left, y goes up.",
    "top": "Middle of the top edge; y goes down.",
    "bottom": "Middle of the bottom edge; y goes up.",
    "left": "Middle of the left edge; x goes right.",
    "right": "Middle of the right edge; x goes left.",
    "center": "Center of the usable area; x and y move the window from there.",
}


def _shared(table, *paths):
    return {path: table for path in paths}


VALUE_HELP = {
    "general.mod_key": {
        "Super": "The Super (Windows) key.",
        "Alt": "The Alt key; handy when Umbriel runs nested in another session.",
        "Ctrl": "The Control key.",
        "Shift": "The Shift key.",
    },
    **_shared(TITLE_BAR_MODES, "appearance.title_bar.mode", "window_rule[].title_bar"),
    **_shared(TITLE_ALIGN, "appearance.tab_bar.title_align"),
    "appearance.title_bar.title_align": {
        "left": "Align the title beside the buttons, on the left.",
        "center": "Center the title on the whole bar, moved aside only as far as needed to clear the buttons.",
        "right": "Align the title beside the buttons, on the right.",
    },
    "appearance.title_bar.button_position": {
        "left": "Buttons on the left end of the bar.",
        "right": "Buttons on the right end of the bar.",
    },
    "appearance.title_bar.button_glyph": {
        "always": "Show the symbols at all times.",
        "hover": "Show a symbol only while its button is hovered or pressed.",
        "never": "Hide the symbols; only the colored backgrounds show.",
    },
    **_shared(TITLE_BAR_BUTTONS, "appearance.title_bar.buttons", "window_rule[].title_bar_buttons"),
    **_shared(GESTURES, *(f"input.touchpad.gestures.{fingers}_finger.{way}" for fingers in ("three", "four")
                          for way in ("up", "down", "left", "right"))),
    **_shared(DROP_ZONE_ACTIONS, *(f"layout.stacking.drop_zone_actions.{zone}" for zone in (
        "left", "right", "top", "bottom", "top_left", "top_right", "bottom_left", "bottom_right"))),
    "workspaces.cross_output_switch": {
        "focus": "Focus moves to the output that shows the named workspace.",
        "pull": "The named workspace moves to the output you are on and shows there.",
    },
    "appearance.tab_bar.style": {
        "titles": "Each slot shows its window's title.",
        "indicator": "Slots without text; pair it with a small height for a thin strip.",
    },
    "appearance.tab_bar.position": {
        "top": "Above the tab group, slots side by side.",
        "bottom": "Below the tab group, slots side by side.",
        "left": "Left of the tab group, a vertical tab list.",
        "right": "Right of the tab group, a vertical tab list.",
    },
    "appearance.tab_bar.overflow": {
        "scroll": "Keep the slot size and show a run of tabs around the active one, with ‹ and › buttons at the ends.",
        "shrink": "Narrow the slots until every tab fits.",
    },
    "input.window_drag_toggle": {
        "none": "Nothing; the drag continues unchanged.",
        "floating": "Toggle whether the dragged window will be tiled or floating.",
        "pinned": "Toggle whether the dragged window will be pinned.",
    },
    "input.mod_right_double_click": {
        "none": "Mod+right-click only drags a resize edge.",
        "maximize": "Toggle maximize, like double-clicking a title bar.",
    },
    "input.keyboard.track_layout": {
        "global": "One active layout for the whole session.",
        "window": "Remember the active layout for each window.",
    },
    **_shared(DRAG_LOCK, "input.touchpad.drag_lock", "input.device[].drag_lock"),
    **_shared(ACCEL_PROFILES, "input.touchpad.accel_profile", "input.mouse.accel_profile",
              "input.device[].accel_profile"),
    **_shared(SCROLL_METHODS, "input.touchpad.scroll_method", "input.device[].scroll_method"),
    **_shared(CLICK_METHODS, "input.touchpad.click_method", "input.device[].click_method"),
    **_shared(TAP_BUTTON_MAPS, "input.touchpad.tap_button_map", "input.device[].tap_button_map"),
    **_shared(SCROLL_BUTTONS, "input.mouse.scroll_button", "input.device[].scroll_button"),
    **_shared(LAYOUT_MODES, "layout.mode", "output.<name>.layout.mode", "workspace[].layout.mode",
              "window_rule[].match.layout"),
    **_shared(CLIENT_MAXIMIZE, "layout.client_maximize", "workspace[].layout.client_maximize"),
    **_shared(CENTER_FOCUSED, "layout.scrolling.center_focused", "workspace[].layout.scrolling.center_focused"),
    **_shared(MASTER_POSITION, "layout.master.position", "workspace[].layout.master.position"),
    **_shared(TAB_DISPLAY, "layout.tabs.default_display", "workspace[].layout.tabs.default_display",
              "window_rule[].default_column_display"),
    **_shared(NEW_TAB_POSITION, "layout.tabs.new_tab_position", "workspace[].layout.tabs.new_tab_position"),
    **_shared(EXITS_FULLSCREEN, "layout.new_exits_fullscreen", "workspace[].layout.new_exits_fullscreen"),
    "animation.windows_in.style": {
        "popin": "Grow from Scale to full size while fading in.",
        "zoom": "Zoom in.",
        "slide": "Slide in.",
        "fade": "Fade in.",
        "none": "Appear at once.",
    },
    "animation.windows_out.style": {
        "fade": "Fade out.",
        "slide": "Slide out.",
        "popin": "Shrink toward Scale while fading out.",
        "zoom": "Zoom out.",
    },
    "animation.workspaces.style": {
        "slide": "The workspaces slide past each other.",
        "reveal": "Both workspaces stay in place and a shader blends them; needs the bundled reveal effect included.",
    },
    "output.<name>.transform": {
        "normal": "No rotation.",
        "90": "Rotated by 90°.",
        "180": "Rotated by 180° (upside down).",
        "270": "Rotated by 270°.",
        "flipped": "Mirrored.",
        "flipped-90": "Mirrored, then rotated by 90°.",
        "flipped-180": "Mirrored, then rotated by 180°.",
        "flipped-270": "Mirrored, then rotated by 270°.",
    },
    **_shared(VRR_MODES, "window_rule[].vrr"),
    "output.<name>.vrr": OUTPUT_VRR_MODES,
    "input.focus.follows_mouse": FOLLOWS_MOUSE,
    **_shared(HDR_MODES, "output.<name>.hdr", "window_rule[].hdr"),
    "output.<name>.sdr_transfer": {
        "gamma22": "Gamma 2.2, keeping the familiar SDR look.",
        "srgb": "The piecewise sRGB curve: lighter dark shades; matches apps that convert SDR that way.",
    },
    "output.<name>.sdr_gamut": {
        "srgb": "Treat untagged SDR as sRGB and map it into the panel's colors (fixes oversaturation on wide-gamut panels).",
        "native": "No mapping; pixels stay as on an uncharacterized output.",
    },
    "output.<name>.color_profile": {
        "none": "No characterization of the panel.",
        "edid": "Use the color data the monitor reports (EDID).",
    },
    "output.<name>.workspace_axis": {
        "vertical": "Workspaces stack top to bottom; scrolling layouts run left to right.",
        "horizontal": "Workspaces sit side by side; scrolling layouts run top to bottom.",
    },
    "window_rule[].match.content_type": {
        "none": "The app declares no content type.",
        "photo": "Still images.",
        "video": "Video playback.",
        "game": "Games.",
    },
    "layer_rule[].match.layer": {
        "background": "Wallpapers, below everything.",
        "bottom": "Desktop widgets, below windows.",
        "top": "Panels and bars, above windows.",
        "overlay": "Lock screens, launchers and notifications, above everything, even fullscreen windows.",
    },
    "effects.preset.<name>.kind": EFFECT_KINDS,
    "effects.pool.<name>.kind": {kind: text for kind, text in EFFECT_KINDS.items()
                                 if kind not in ("animation", "backdrop")},
    "effects.pool.<name>.selection": {
        "unused_first": "Prefer presets that are not in use yet.",
        "round_robin": "Take the presets in order, one after another.",
        "random": "Pick a random preset each time.",
    },
    "window_rule[].default_position.anchor": ANCHORS,
}

# window rules override the Title bar settings with the same values
VALUE_HELP.update({"window_rule[].title_bar_" + key: VALUE_HELP["appearance.title_bar." + key]
                   for key in ("title_align", "button_position", "button_glyph")})
VALUE_HELP.update({path.replace("layout.", "workspace[].layout.", 1): table for path, table in list(VALUE_HELP.items())
                   if path.startswith("layout.stacking.drop_zone_actions.")})
VALUE_HELP.update({path.replace("workspace[]", "scratchpad[]", 1): table for path, table in list(VALUE_HELP.items())
                   if path.startswith("workspace[].layout.")})

# Schema values that aren't a choice in the UI (typed in a text box), so they need no line of their own.
WITHOUT_VALUE_HELP = {"output.<name>.workspaces"}

# Table settings: what each key means.
KEY_HELP = {
    "window_rule[].default_position": {
        "x": "Horizontal offset in logical pixels, measured inward from the anchor's side.",
        "y": "Vertical offset in logical pixels, measured inward from the anchor's side.",
        "anchor": "The point of the output's usable area that the offset starts from.",
    },
    "window_rule[].default_floating_size_px": {
        "width": "Width in logical pixels.",
        "height": "Height in logical pixels.",
    },
    "window_rule[].default_floating_size": {
        "width": "Width as a fraction of the usable area, 0.1 to 1.",
        "height": "Height as a fraction of the usable area, 0.1 to 1.",
    },
    "output.<name>.position": {
        "x": "Left edge in logical compositor coordinates.",
        "y": "Top edge in logical compositor coordinates.",
    },
}
