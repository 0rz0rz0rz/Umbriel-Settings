"""Help text keyed by schema path, for settings whose label is shared or too short to look up (see help.py).

Written from Umbriel's user documentation (docs/user/*.md) and the comments in its packaged config.toml.
"""

STRUTS = "Reserve extra logical pixels at the {edge} edge for tiled windows, inside panel exclusive zones; negative values let tiles reach under panels. Floating windows ignore struts."
TABS = {
    "default_display": "How new columns and master areas show their windows: normally, or as a tab group from the start.",
    "new_tab_position": "Where a window that joins a tab group (consumed, pulled or dropped in) is placed.",
    "wrap_focus": "Wrap the next and previous tab actions around at the ends of a tab group.",
    "scroll_switches_tabs": "Step through tabs with the mouse wheel over the tab bar.",
    "middle_click_closes": "Close a tab with a middle click on its slot in the tab bar.",
}
LAYOUT_MODE = "Layout mode: a scrollable strip of columns, recursive splits, a master area beside a stack, or freely placed windows."
CENTER_PICKED = "Center the column picked in the overview when the overview closes, whatever Center focused says."
DROP_ZONE_ACTION = "Drop zone {zone}: what a window dropped in it does. Umbriel's defaults: top maximizes, the rest take their half or quarter."
DROP_ZONES = "Show half-screen and quarter-screen previews when dragging a window to an edge or corner in the stacking layout, and place it there on release."
BLUR_POPUPS = "Blur behind the popup menus this surface opens as well."
BLUR_IGNORE_ALPHA = "Skip blur behind pixels whose opacity is below this threshold (0 to 1), so fully transparent areas stay sharp."
BLUR_OPTIMIZED = "Override the global choice of sharing one cached background blur instead of blurring each surface on its own."
REGEX_LIST = "A regular expression matched against the whole {what}, or a list of them (any one matching is enough)."
KEYBOARD = {
    "layout": "XKB layouts, comma separated (for example us,de). With no layout, variant, options or model set, Umbriel uses the system keymap from localectl.",
    "variant": "XKB variant for each layout, comma separated in the same order (for example nodeadkeys).",
    "options": "XKB options, comma separated, such as caps:escape or compose:ralt.",
    "model": "XKB keyboard model, such as pc105; usually left unset.",
}
DEVICE = "Override for this device only: "
DRAG_LOCK = "Keep dragging after the finger lifts during a tap-and-drag."
TAP = "Tap the touchpad to click."
TAP_AND_DRAG = "Keep dragging after a tap when the finger stays down and moves."
ACCEL = "Pointer acceleration: flat keeps the speed constant, adaptive speeds up fast movements; a custom libinput curve is also accepted (for example custom 0.2 0.0 0.5 1.0 2.0). Unset keeps the device default."
SCROLL_BUTTON = "Hold this button and move the pointer to scroll."
SCROLL_BUTTON_LOCK = "Press the scroll button once to turn scrolling on and again to turn it off, instead of holding it."
EFFECT_NAME = "A {kind} effect preset or pool from the Effects page{extra}."
CURSOR_EFFECT_RADIUS = "Padding around the pointer (or its retained motion path) that the cursor effect may draw in, in logical pixels; 0 covers the whole output."


def _struts(prefix):
    return {f"{prefix}.struts.{edge}": STRUTS.format(edge=edge) for edge in ("left", "right", "top", "bottom")}


def _tabs(prefix):
    return {f"{prefix}.tabs.{key}": text for key, text in TABS.items()}


def _drop_zone_actions(prefix):
    return {f"{prefix}.stacking.drop_zone_actions.{zone}": DROP_ZONE_ACTION.format(zone=zone.replace("_", " "))
            for zone in ("left", "right", "top", "bottom", "top_left", "top_right", "bottom_left", "bottom_right")}


PATH_HELP = {
    # General
    "events.lid_close": "Command run when the laptop lid closes, for example to lock the session.",
    "events.lid_open": "Command run when the laptop lid opens.",
    "screencast.disable_dynamic_confirmation": "Apply screencast set and follow actions immediately instead of asking first. An accidental key press can then show another window or output.",
    "general.mod_key": "The modifier key that Mod stands for in keybinds. Umbriel uses Super, or Alt when it runs nested in another session.",

    # Appearance
    "appearance.border_width": "Width of the inner window border in logical pixels.",
    "appearance.outer_border_width": "Width of the optional outer ring around the border in logical pixels; 0 hides it.",
    "appearance.corner_radius": "Corner radius of the whole decorated window, in logical pixels.",
    "appearance.blur.optimized": "Share one cached background blur across all surfaces on an output; cheaper, but surfaces don't blur each other.",
    "appearance.title_bar.mode": "When Umbriel draws its own title bar on windows. A window rule can override this per app.",
    "appearance.title_bar.height": "Title-bar height in logical pixels, 16 to 128.",
    "appearance.title_bar.font": "Title font as a Pango font description, such as \"Inter Bold 9\".",
    "appearance.title_bar.button_position": "Side of the title bar the buttons sit on.",
    "appearance.title_bar.button_background": "Draw the colored button backgrounds. Off leaves only the symbols; with Button glyph set to never too, the buttons disappear and the title gets their space.",
    "appearance.title_bar.button_glyph": "When the button symbols (X, square, underscore) are drawn. Buttons stay clickable either way.",
    "appearance.title_bar.button_corner_radius": "Corner radius of the buttons in logical pixels; 0 gives squares, large values circles. Follow window uses the window's corner radius.",
    "appearance.title_bar.buttons": "Title-bar buttons from the title outward: the last one sits at the bar's edge. Leave a button out to hide it, or remove all of them for a bar without buttons.",
    "appearance.tab_bar.style": "What a tab slot shows.",
    "appearance.tab_bar.height": "Thickness in logical pixels (2 to 400): the bar's height on the top or bottom, its width on the left or right. A side bar with titles needs room, such as 160.",
    "appearance.tab_bar.font": "Tab title font as a Pango font description, such as \"Inter Bold 9\".",
    "appearance.tab_bar.padding": "Space a title keeps from either end of its slot, in logical pixels.",
    "appearance.tab_bar.tab_gap": "Space between neighbouring tab slots, in logical pixels.",
    "appearance.tab_bar.gap": "Space between the tab bar and its window, 0 to 500 logical pixels. Follow layout uses the layout gap.",
    "appearance.tab_bar.corner_radius": "Corner radius of the tab slots. Follow window uses the window corner radius.",
    "appearance.tab_bar.title_align": "Where the title sits within its tab slot.",
    "appearance.tab_bar.visible": "Draw tab bars. Off hides them for every group that hasn't shown its own bar with a keybind; tabs keep working from the keyboard.",
    "appearance.tab_bar.hide_when_single": "Draw no tab bar, and reserve no space, while a tab group holds a single window. It stays a group, so the next window joins as a tab.",
    "appearance.tab_bar.overflow": "What a tab bar does with more tabs than Max tabs allows.",

    # Colors
    "colors.background": "Background of Umbriel's own panels and banners, such as the cheatsheet.",
    "colors.text_primary": "Primary text in Umbriel's panels.",
    "colors.text_muted": "Secondary help and status text in Umbriel's panels.",
    "colors.accent_primary": "Titles, key chords and primary emphasis. Palette-enabled effects use it too.",
    "colors.accent_secondary": "Secondary emphasis and group headings. Palette-enabled effects use it too.",
    "colors.warning": "Warning text and borders. Palette-enabled effects use it too.",
    "colors.error": "Error text and confirmation borders. Palette-enabled effects use it too.",
    "colors.insert_hint": "Preview of the drop target while dragging a window.",
    "colors.backdrop": "Background behind fullscreen windows, and the color of the emergency lock blank.",
    "colors.shadow": "Color of window shadows.",
    "colors.border.focused": "Inner border of the focused window.",
    "colors.border.unfocused": "Inner border of other windows.",
    "colors.border.outer": "The optional outer border ring (see Outer border width on Appearance).",
    "colors.overview.background_tint": "Tint over the desktop behind the overview.",
    "colors.overview.workspace_background": "Background behind each workspace preview in the overview.",
    "colors.overview.badge": "Shortcut badges on the overview's workspace previews.",
    "colors.tab_bar.background": "Slots of tabs that are neither active nor urgent.",
    "colors.tab_bar.text": "Titles of tabs that are neither active nor urgent.",
    "colors.tab_bar.active": "Slot of the active tab in the focused column.",
    "colors.tab_bar.active_text": "Title of the active tab in the focused column.",
    "colors.tab_bar.active_unfocused": "Slot of the active tab in every other column.",
    "colors.tab_bar.active_unfocused_text": "Title of the active tab in every other column.",
    "colors.tab_bar.urgent": "Slot of a hidden tab that asks for attention.",
    "colors.tab_bar.urgent_text": "Title of a hidden tab that asks for attention.",
    "colors.title_bar.background": "Title-bar background of the focused window. Some transparency (alpha) shows the blurred backdrop.",
    "colors.title_bar.background_unfocused": "Title-bar background of other windows.",
    "colors.title_bar.text": "Title text of the focused window.",
    "colors.title_bar.text_unfocused": "Title text of other windows.",
    "colors.title_bar.close": "Background of the close button.",
    "colors.title_bar.maximize": "Background of the maximize button.",
    "colors.title_bar.minimize": "Background of the minimize button.",
    "colors.title_bar.close_glyph": "The close button's X while not hovered.",
    "colors.title_bar.close_glyph_hover": "The close button's X while hovered or pressed.",
    "colors.title_bar.maximize_glyph": "The maximize button's square while not hovered.",
    "colors.title_bar.maximize_glyph_hover": "The maximize button's square while hovered or pressed.",
    "colors.title_bar.minimize_glyph": "The minimize button's underscore while not hovered.",
    "colors.title_bar.minimize_glyph_hover": "The minimize button's underscore while hovered or pressed.",

    # Input
    "input.client_window_drag": "Let applications start window moves, such as dragging a client-side title bar or the tab strip of a browser. Off leaves moving to Mod+drag, keybinds and Umbriel's title bar.",
    "input.window_drag_toggle": "What pressing another mouse button does while you drag a window.",
    "input.mod_right_double_click": "What a second Mod+right-click on the same window (within 300 ms and 8 px) does.",
    "input.keyboard.layout": KEYBOARD["layout"],
    "input.keyboard.variant": KEYBOARD["variant"],
    "input.keyboard.options": KEYBOARD["options"],
    "input.keyboard.model": KEYBOARD["model"],
    "input.keyboard.numlock_toggle": "Turn NumLock on for the first physical keyboard that connects.",
    "input.touchpad.tap": TAP,
    "input.touchpad.tap_and_drag": TAP_AND_DRAG,
    "input.touchpad.drag_lock": DRAG_LOCK,
    "input.touchpad.accel_profile": ACCEL,
    "input.touchpad.scroll_factor": "Multiplier for two-finger scrolling in applications, 0.1 to 10. A table sets each axis: { horizontal = 2.0, vertical = 1.5 }.",
    "input.mouse.accel_profile": ACCEL,
    "input.mouse.scroll_factor": "Multiplier for mouse-wheel scrolling in applications, 0.1 to 10. A table sets each axis: { horizontal = 2.0, vertical = 1.5 }.",
    "input.mouse.scroll_button": SCROLL_BUTTON,
    "input.mouse.scroll_button_lock": SCROLL_BUTTON_LOCK,
    "input.cursor.size": "Cursor size in logical pixels, 1 to 512.",
    "input.cursor.follows_focus": "Move the pointer along when the keyboard moves focus to another window.",
    "input.cursor.warp_on_open": "Move the pointer to the center of a new window that takes focus as it opens, so a window opened on another output brings the pointer along. Dialogs attached to a parent and windows opened while a button is held don't move it.",
    "input.tiled_edge_resize": "Resize tiled windows by dragging their border, the gap beside them or their outermost pixels, without a modifier. Double-clicking the gap between two windows gives them equal sizes.",
    "input.x11_input_allow": "Let every X11 app control keyboard and pointer (such as Steam's desktop controller mappings) without asking first.",
    **{f"input.touchpad.gestures.{fingers}_finger.{way}": f"What a {fingers}-finger swipe {way} does. The direction is the way the fingers move, whatever natural scroll says; a swipe the other way closes the overview it opened."
       for fingers in ("three", "four") for way in ("up", "down", "left", "right")},
    "input.drag_edge_scroll.trigger_zone": "Width of the zone at each end of the layout where a drag starts scrolling, in logical pixels.",
    "input.drag_edge_scroll.delay_ms": "Time the pointer must stay in the zone before scrolling starts; 0 starts at once.",
    "input.drag_edge_scroll.max_speed": "Scroll speed at the outer edge of the zone, in logical pixels per second; it rises from zero at the inner edge.",
    "input.focus.follows_mouse": "When pointer movement moves keyboard focus: not at all, to the window under the pointer (sloppy), or also after layout and workspace changes (always).",
    "input.focus.hover_raise_delay_ms": "How long the pointer must stay over a window before hovering raises it, 0 to 10000 ms; focus still changes at once. Try 500 for overlapping floating windows.",
    "input.focus.follows_mouse_max_scroll": "How far the layout may scroll to reveal a window that focus-follows-mouse picks, in viewport widths; 0 allows only fully visible windows. Unset means no limit.",

    # Layout
    "layout.mode": LAYOUT_MODE,
    "layout.new_exits_fullscreen": "Kinds of newly arriving window that make a fullscreen window on the workspace leave fullscreen. None picked: fullscreen stays.",
    **_struts("layout"),
    "layout.scrolling.center_on_overview_select": CENTER_PICKED,
    "layout.stacking.drop_zones": DROP_ZONES,
    **_drop_zone_actions("layout"),
    "layout.scrolling.scroll_step": "Distance in logical pixels that the layout-scroll actions move the strip per step, 1 to 1000; scrolling inside applications is unaffected.",
    **_tabs("layout"),

    # Workspaces, hot corners
    "overview.scroll_factor_horizontal": "Sensitivity of horizontal gestures and the wheel in the overview.",
    "overview.scroll_factor_vertical": "Sensitivity of vertical gestures and the wheel in the overview.",
    "overview.background_blur": "Blur the desktop behind the overview.",
    "overview.workspace_wallpaper": "Show each output's wallpaper inside its workspace previews.",
    "overview.shortcuts": "Show keyboard shortcut badges on the workspace previews and accept their keys.",
    "overview.titles": "Show each window's title along the bottom of its card (also in the spread overview).",
    "overview.close_buttons": "Show a close button on each window card (also in the spread overview).",
    "overview.right_button_pan": "Also navigate the overview by dragging with the right mouse button, like the middle button.",
    "overview.spread.all_workspaces": "Spread the windows of every workspace; off spreads only each output's active workspace with its pinned windows.",
    "overview.spread.all_outputs": "Gather the windows of every output onto the output the spread opens on; off spreads each output's windows on that output.",
    "overview.spread.workspace_strip": "Show live miniatures of the output's workspaces along its edge: click one to switch, drop a window card on it to move the window.",
    "workspaces.cross_output_switch": "What switching to a named workspace shown on another output does, for every switch by name (keybinds, umbriel msg and panels).",
    **{f"hot_corners.{corner}.delay_ms": "How long the pointer must rest in the corner before the action runs, 0 to 10000 ms."
       for corner in ("top_left", "top_right", "bottom_left", "bottom_right")},

    # Animation, effects
    "animation.windows_in.style": "How a window appears when it opens. Ignored while an animation effect is selected.",
    "animation.windows_in.scale": "For pop-in: the size an opening window grows from, as a fraction of its full size.",
    "animation.windows_out.style": "How a window disappears when it closes. Ignored while an animation effect is selected.",
    "animation.windows_out.scale": "For pop-in: the size a closing window shrinks toward, as a fraction of its full size.",
    "animation.workspaces.style": "How the screen changes when switching workspaces.",
    "animation.overview.workspace_curve": "Curve of the overview's filmstrip after wheel, keyboard or touchpad navigation. A spring keeps the speed of a released touchpad swipe; other curves start from rest.",
    "animation.scratchpad.dim": "Opacity of the black layer over the output behind a visible scratchpad, 0 to 1. Stays without a fade when animation is off.",
    "animation.scratchpad.blur": "Blur the output behind a visible scratchpad (needs blur enabled on the Appearance page).",
    "animation.dialogs.dim": "Opacity of the shade over a window while a modal dialog is attached to it, 0 to 1.",
    "animation.dim_unfocused.dim": "How strongly windows without focus are darkened, 0 to 1; it also shades the unselected window cards in the overviews.",
    "animation.windows_minimize.scale": "Size a minimizing floating window shrinks to toward the bottom center of the output while it fades out; 1 fades without shrinking.",
    "effects.border": EFFECT_NAME.format(kind="border", extra=", drawn on the focused window (or every window with Border effect on unfocused windows)"),
    "effects.window": EFFECT_NAME.format(kind="window", extra=", applied to every window"),
    "effects.screen": EFFECT_NAME.format(kind="screen", extra=", applied to every output"),
    "effects.cursor": EFFECT_NAME.format(kind="cursor", extra=", shared across outputs"),
    "effects.in_capture": "Include window, screen and cursor effects in screenshots and recordings. Border effects always appear.",
    "effects.max_fps": "Frame-rate cap (0 to 240) for frames drawn only because an effect animates; No limit follows each output's refresh rate.",

    # Outputs
    "output.<name>.focus_at_startup": "Move the mouse cursor to this monitor when Umbriel starts.",
    "output.<name>.workspaces": "What this output holds: \"dynamic\" (the default) grows and shrinks, always ending in an empty workspace; a number keeps that many; \"global\" holds only named workspaces; a list such as [\"1\", \"2\"] names this output's own named workspaces, in that order. Keybinds reach positions with --index N and named workspaces by name.",
    "output.<name>.scale": "Output scale from 0.25 to 4; 2 draws everything twice as large.",
    "output.<name>.vrr": "Variable refresh rate (adaptive sync) policy for this output.",
    "output.<name>.tearing": "Let eligible fullscreen windows present immediately (tearing) for lower latency, when they ask for it.",
    "output.<name>.sdr_transfer": "Transfer curve used for untagged SDR content while this output is in HDR.",
    "output.<name>.screen_cast_effect": "Screen effect preset or pool that replaces the global screen-cast effect on this output, or off to disable it here.",
    "output.<name>.layout.scrolling.default_extent_fraction": "Initial scrolling-column width on this output, as a fraction of the output (0.1 to 4; above 1 spans several screens).",
    "output.<name>.screen_effect": "Screen effect preset or pool that replaces the global screen effect on this output, or off to disable it here.",

    # Window rules
    "window_rule[].match.app_id": REGEX_LIST.format(what="application ID (Wayland app_id or X11 class)"),
    "window_rule[].match.title": REGEX_LIST.format(what="window title"),
    "window_rule[].match.xdg_tag": REGEX_LIST.format(what="XDG toplevel tag the application sets"),
    "window_rule[].match.output": REGEX_LIST.format(what="output the window is on (connector such as HDMI-A-1, or the monitor descriptor `umbriel outputs` prints)"),
    "window_rule[].match.content_type": "Match the content type the application declares for the window.",
    "window_rule[].match.layout": "Match windows whose workspace uses one of the picked layouts. None picked: any layout.",
    "window_rule[].default_scrolling_column": "Join matching windows into one named column in the scrolling layout.",
    "window_rule[].default_scrolling_column_order": "Order of this window inside its named scrolling column; lower numbers come first.",
    "window_rule[].default_column_display": "Show the column the window opens in normally or as a tab group.",
    "window_rule[].default_position": "Where a floating window opens: an offset in logical pixels from an anchor point of the output's usable area.",
    "window_rule[].opacity": "Opacity of the window's surface, 0 (invisible) to 1 (opaque).",
    "window_rule[].blur": "Blur behind the window, including a translucent Umbriel title bar.",
    "window_rule[].blur_popups": BLUR_POPUPS,
    "window_rule[].blur_ignore_alpha": BLUR_IGNORE_ALPHA,
    "window_rule[].blur_optimized": BLUR_OPTIMIZED,
    "window_rule[].border_color_focused": "Inner border color while the window is focused, instead of the Colors page's.",
    "window_rule[].border_color_unfocused": "Inner border color while the window is not focused, instead of the Colors page's.",
    "window_rule[].border_color_outer": "Outer border ring color, instead of the Colors page's.",
    "window_rule[].border_width": "Inner border width in logical pixels (0 to 100), instead of the Appearance page's.",
    "window_rule[].outer_border_width": "Outer border ring width in logical pixels (0 to 100), instead of the Appearance page's.",
    "window_rule[].title_bar": "When matching windows get Umbriel's title bar, instead of the Appearance page's mode.",
    "window_rule[].title_bar_buttons": "Title-bar buttons for matching windows, from the title outward, instead of the Appearance page's; remove all of them for none.",
    "window_rule[].corner_radius": "Corner radius in logical pixels (0 to 100), instead of the Appearance page's.",
    "window_rule[].shadow": "Draw a shadow behind matching windows, instead of the Appearance page's choice.",
    "window_rule[].border_effect": "Border effect preset or pool for matching windows instead of the global one, or off to disable it.",
    "window_rule[].window_effect": "Window effect preset or pool for matching windows instead of the global one, or off to disable it.",
    "window_rule[].backdrop_effect": "A backdrop effect preset that replaces the blur behind the window, its translucent title bar and its popups, or off for the usual blur. Works with blur off too.",
    "window_rule[].blur_client_requests": "Let the app turn blur on or off for its surfaces itself (ext-background-effect), instead of the Appearance page's choice. Off leaves blur to Blur and Blur popups.",
    "window_rule[].windowed_fullscreen": "When the app asks for fullscreen, keep it inside its window: the app draws as fullscreen while the window keeps its size. Fullscreen keybinds still go real fullscreen.",
    "window_rule[].allow_shortcuts_inhibit": "Let the application ask to receive all key presses (remote desktops, VMs), which pauses Umbriel's shortcuts while it has focus. Off keeps the shortcuts working.",
    "window_rule[].background_render": "Keep the window drawing while it is hidden on another workspace, in a hidden tab or scratchpad. Helps apps that stall when suspended.",
    "window_rule[].vrr": "Variable refresh rate policy while this window is focused, instead of the output's.",
    "window_rule[].tearing": "On asks for immediate (tearing) presentation for this window, off forbids it.",

    # Layer rules
    "layer_rule[].match.namespace": REGEX_LIST.format(what="layer-shell namespace (see the live list of open layers)"),
    "layer_rule[].match.layer": "Match surfaces on one layer-shell layer.",
    "layer_rule[].blur": "Blur behind matching layer surfaces, such as a translucent panel.",
    "layer_rule[].blur_popups": BLUR_POPUPS,
    "layer_rule[].blur_ignore_alpha": BLUR_IGNORE_ALPHA,
    "layer_rule[].blur_optimized": BLUR_OPTIMIZED,
    "layer_rule[].block_capture": "Leave matching surfaces (such as notifications) out of screenshots and recordings; they stay visible on screen.",

    # Workspace rules
    "workspace[].name": "Declare a named workspace, or select the one with this exact name (case-sensitive). A named workspace exists once across all outputs; keybinds reach it by name, a bare number included.",
    "workspace[].home_output": "Home output of the named workspace (connector or monitor name): it is created there and workspace-return-home brings it back.",
    "workspace[].persistent": "Keep the named workspace when it is empty. Off creates it when you switch to it or a rule sends a window there, and removes it once empty and left.",
    "workspace[].order": "Place of the named workspace in its output's list; without it, workspaces follow the order they are declared in.",
    "workspace[].index": "Select the workspace at this one-based position, 1 to 64.",
    "workspace[].output": "Apply the rule only on this output (connector or monitor name).",
    "workspace[].layout.new_exits_fullscreen": "Kinds of newly arriving window that make a fullscreen window on this workspace leave fullscreen, instead of the Layout page's.",
    **_struts("workspace[].layout"),
    "workspace[].layout.scrolling.center_on_overview_select": CENTER_PICKED,
    "workspace[].layout.stacking.drop_zones": DROP_ZONES,
    **_drop_zone_actions("workspace[].layout"),
    **_tabs("workspace[].layout"),
    "workspace[].layout.mode": LAYOUT_MODE,

    # Security rules
    "security_context_rule[].match.app_id": REGEX_LIST.format(what="application ID of a sandboxed app"),
    "security_context_rule[].match.sandbox_engine": REGEX_LIST.format(what="sandbox engine name, such as org.flatpak"),
    "security_context_rule[].allow_globals": "Extra Wayland protocol globals that matching sandboxed apps may use, such as zwlr_data_control_manager_v1. Rules add up; restart the app after a change.",

    # Scratchpads
    "scratchpad[].name": "Name of the scratchpad, used by scratchpad keybinds and window rules.",
    "scratchpad[].capture_launches": "Apps launched while the scratchpad is shown join it. Off opens them on the workspace below; such a pad without a spawn command stays closed while empty.",
    "scratchpad[].proportional_size": "Keep each window's width and height as a proportion of the usable area when it moves to another monitor, instead of its pixel size.",

    # Input devices
    "input.device[].layout": DEVICE + KEYBOARD["layout"],
    "input.device[].variant": DEVICE + KEYBOARD["variant"],
    "input.device[].model": DEVICE + KEYBOARD["model"],
    "input.device[].repeat_rate": DEVICE + "key repeats per second while a key is held; 0 disables repeat.",
    "input.device[].repeat_delay": DEVICE + "milliseconds a key must be held before it repeats.",
    "input.device[].options": DEVICE + KEYBOARD["options"],
    "input.device[].tap": DEVICE + TAP[:1].lower() + TAP[1:],
    "input.device[].tap_and_drag": DEVICE + TAP_AND_DRAG[:1].lower() + TAP_AND_DRAG[1:],
    "input.device[].drag_lock": DEVICE + DRAG_LOCK[:1].lower() + DRAG_LOCK[1:],
    "input.device[].scroll_button_lock": DEVICE + SCROLL_BUTTON_LOCK[:1].lower() + SCROLL_BUTTON_LOCK[1:],
    "input.device[].accel_profile": DEVICE + ACCEL[:1].lower() + ACCEL[1:],
    "input.device[].scroll_button": DEVICE + SCROLL_BUTTON[:1].lower() + SCROLL_BUTTON[1:]
                                    + " Setting it takes the device's scrolling away from the touchpad scroll method.",

    # Effect presets
    "effects.preset.<name>.palette": "Give the shader the accent and status colors of the Colors page (accent primary, accent secondary, warning, error).",
    "effects.preset.<name>.padding": "Transparent space around the border ring that the effect may paint, 0 to 1024 logical pixels.",
    "effects.preset.<name>.speed": "Multiplier on the effect's clock, 0 to 10; 0 holds it at zero.",
    "effects.preset.<name>.animated": "Run the effect's clock; off freezes it at zero for a still effect.",
    "effects.preset.<name>.overlay": "A window effect preset drawn on the window while this border effect applies.",
    "effects.preset.<name>.light.spread": "How far light from the border ring spills onto the surroundings, 1 to 256 logical pixels. Setting any light value turns the light on.",
    "effects.preset.<name>.light.intensity": "Gain of the spilled light, 0 to 4.",
    "effects.preset.<name>.light.threshold": "Brightness a ring pixel needs before it emits light, 0 to 1.",
    "effects.preset.<name>.radius": CURSOR_EFFECT_RADIUS,
}

# A [[scratchpad]] takes the same layout keys as a [[workspace]].
PATH_HELP.update({path.replace("workspace[]", "scratchpad[]", 1): text for path, text in list(PATH_HELP.items())
                  if path.startswith("workspace[].layout.")})
PATH_HELP.update({
    "scratchpad[].modal": "A shown scratchpad holds its output's pointer and keyboard and hides when a window behind it would get them; off keeps it up.",
    "scratchpad[].sticky": "Keep a shown scratchpad up when its output switches workspace instead of hiding it.",
    "window_rule[].match.is_fullscreen": "Match fullscreen windows.",
    "window_rule[].match.is_maximized": "Match maximized windows, including those maximized to the edges.",
    "window_rule[].border_effect_unfocused": "Override effects.border_unfocused for these windows.",
})
