"""Pieces shared by the helper (`umbriel_settings.py`) and its command modules."""

import os

from umbriel_core import paths


class HelperError(Exception):
    def __init__(self, message, code="error"):
        super().__init__(message)
        self.code = code


def data_dir():
    return paths.default_gui_data_dir()


def saved_config_file():
    return os.path.join(data_dir(), "gui-config-path")


def config_path(request):
    """The config the request names, else the one the app or plugin last used, else the default."""
    requested = request.get("config")
    if isinstance(requested, str) and requested.strip():
        return paths.normalize_config_path(requested)
    return paths.load_saved_config_path(saved_config_file(), paths.DEFAULT_CONFIG_PATH)


def icon_settings():
    """The icon theme GTK/Qt/KDE apps use ({theme, revision, targets}: the files a save writes)."""
    from umbriel_core import toolkit_settings
    try:
        current = toolkit_settings.read()
    except (OSError, ValueError) as error:
        return {"theme": "", "revision": "unreadable", "targets": [], "error": str(error)}
    return {"theme": current["theme"], "revision": current["revision"], "targets": current["targets"]["icon"]}
