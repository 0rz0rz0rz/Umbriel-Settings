"""Application icon and the per-user desktop entry that lets Wayland taskbars find it."""

import contextlib
import os
import re
import subprocess
import sys
import warnings

from PySide6.QtCore import QBuffer, QByteArray, QIODevice
from PySide6.QtGui import QIcon, QPixmap

from umbriel_core.launch import child_env
from umbriel_core.paths import DESKTOP_ENTRY, LEGACY_DIR_NAME, atomic_write, write_text_file, xdg_data_home

from . import APP_NAME

PACKAGE_DIR = os.path.dirname(os.path.abspath(__file__))
LAUNCHER_PATH = os.path.join(os.path.dirname(PACKAGE_DIR), "umbriel-settings.py")
APP_ICON_PATH = os.path.join(PACKAGE_DIR, "assets", "icon.png")
# An entry with `X-Umbriel-Settings-Keep=true` belongs to the user: no install rewrites it (e.g. to keep starting a
# checkout while an AppImage is also run).
KEEP_KEY = "X-Umbriel-Settings-Keep"


def create_app_icon():
    """The bundled icon; a null QIcon (with a warning) when it is missing or unreadable."""
    pixmap = QPixmap(APP_ICON_PATH)
    if pixmap.isNull():
        warnings.warn(f"Could not load the application icon {APP_ICON_PATH}", RuntimeWarning, stacklevel=2)
        return QIcon()
    return QIcon(pixmap)


def desktop_entry_quote(value):
    """Quote one executable path according to the desktop-entry Exec syntax."""
    value = value.replace("%", "%%")
    for character in ("\\", '"', "`", "$"):
        value = value.replace(character, "\\" + character)
    return f'"{value}"'


def launch_command():
    """The Exec line that starts this install again, or None when there is none to register: an unpacked
    AppImage ($APPDIR without $APPIMAGE: a temporary folder) or a launcher script that doesn't exist."""
    appimage_path = os.environ.get("APPIMAGE")
    if appimage_path:
        # Inside an AppImage, sys.executable and the package live on a temporary mount.
        return desktop_entry_quote(appimage_path)
    if os.environ.get("APPDIR") or not os.path.isfile(LAUNCHER_PATH):
        return None
    return f"{desktop_entry_quote(sys.executable)} {desktop_entry_quote(LAUNCHER_PATH)}"


def kept_by_user(entry):
    return entry is not None and re.search(rf"^{KEEP_KEY}\s*=\s*true\s*$", entry, re.M) is not None


def refresh_icon_cache(theme, icon_path):
    """Bring an icon cache older than the icon up to date: GTK shows a broken picture for an icon it doesn't list.
    No cache is made where there is none: it would go stale for other apps."""
    cache = os.path.join(theme, "icon-theme.cache")
    with contextlib.suppress(OSError, subprocess.SubprocessError):
        cached = os.stat(cache).st_mtime_ns
        if cached >= os.stat(icon_path).st_mtime_ns:
            return
        if os.stat(theme).st_mtime_ns <= cached:
            os.utime(theme)  # GTK ignores a cache older than its folder: enough where the tool is missing
        subprocess.run(["gtk-update-icon-cache", "-q", "-f", "-t", theme], stdin=subprocess.DEVNULL,
                       capture_output=True, timeout=5, env=child_env())


def install_desktop_icon(icon):
    """Install a matching per-user desktop entry for Wayland taskbar icon lookup (see `launch_command` and
    KEEP_KEY for when the entry is left as it is)."""
    if sys.platform != "linux":
        return
    data_home = xdg_data_home()
    icon_directory = os.path.join(data_home, "icons", "hicolor", "128x128", "apps")
    application_directory = os.path.join(data_home, "applications")
    icon_path = os.path.join(icon_directory, "umbriel-settings.png")
    desktop_path = os.path.join(application_directory, DESKTOP_ENTRY)
    os.makedirs(icon_directory, exist_ok=True)
    os.makedirs(application_directory, exist_ok=True)
    png = QByteArray()
    buffer = QBuffer(png)
    buffer.open(QIODevice.OpenModeFlag.WriteOnly)
    if not icon.pixmap(128, 128).save(buffer, "PNG"):
        raise OSError(f"Could not render the application icon for {icon_path}")
    try:
        with open(icon_path, "rb") as handle:
            unchanged = handle.read() == bytes(png)
    except OSError:
        unchanged = False
    if not unchanged:  # like the entry below: an unchanged icon is not rewritten on every start
        atomic_write(icon_path, bytes(png), 0o644)
    refresh_icon_cache(os.path.join(data_home, "icons", "hicolor"), icon_path)
    exec_line = launch_command()
    desktop_entry = exec_line and (
        "[Desktop Entry]\n"
        "Type=Application\n"
        f"Name={APP_NAME}\n"
        "Comment=Configure the Umbriel desktop environment\n"
        f"Exec={exec_line}\n"
        "Icon=umbriel-settings\n"
        "Terminal=false\n"
        "Categories=Settings;DesktopSettings;\n"
        "StartupNotify=true\n"
        "StartupWMClass=umbriel-settings\n"
    )
    try:
        with open(desktop_path, encoding="utf-8") as handle:
            current = handle.read()
    except (OSError, UnicodeError):
        current = None
    # An unchanged entry is left alone, so menus don't rescan on every start.
    if desktop_entry and current != desktop_entry and not kept_by_user(current):
        write_text_file(desktop_path, desktop_entry)
    # The entry and icon from before the rename point at a launcher that no longer exists.
    for legacy in (os.path.join(application_directory, LEGACY_DIR_NAME + ".desktop"),
                   os.path.join(icon_directory, LEGACY_DIR_NAME + ".png")):
        with contextlib.suppress(FileNotFoundError):
            os.remove(legacy)
