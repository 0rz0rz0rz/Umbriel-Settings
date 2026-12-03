"""Helper commands for community shaders, the Pling cursor and icon stores and installed themes."""

import os
import time

from helper_base import HelperError, config_path, data_dir, icon_settings


def cmd_shaders(request):
    """The community shader catalogue as rows for the Effects page; `refresh` downloads it again (not `offline`).
    `loaded` is false until it was downloaded once; a failed refresh keeps the cached one and sets `error`."""
    from umbriel_core import community_shaders as shaders
    catalogue, fetched = shaders.load_catalogue(data_dir())
    error = None
    if request.get("refresh") and not request.get("offline"):
        try:
            catalogue, fetched = shaders.refresh_catalogue(data_dir()), time.time()
        except shaders.ShaderError as failure:
            if catalogue is None:
                raise HelperError(str(failure), "offline") from None
            error = str(failure)
    if catalogue is None:
        return {"loaded": False}
    folder = os.path.dirname(config_path(request))
    return {"loaded": True, "age": max(0, int(time.time() - fetched)), "error": error,
            "git": shaders.is_git_checkout(folder), "rows": shaders.entries(catalogue, folder)}


def cached_catalogue():
    from umbriel_core import community_shaders as shaders
    catalogue, _ = shaders.load_catalogue(data_dir())
    if catalogue is None:
        raise HelperError("The shader catalogue isn't downloaded yet.")
    return catalogue


def cmd_shader_previews(request):
    from umbriel_core import community_shaders as shaders
    ids = request.get("ids")
    return shaders.previews(cached_catalogue(), data_dir(), ids if isinstance(ids, list) else [],
                            bool(request.get("offline")))


def cmd_shader_prepare(request):
    """Download one effect and its dependencies into the cache; a save installs them next to the config."""
    from umbriel_core import community_shaders as shaders
    return shaders.prepare(cached_catalogue(), data_dir(), str(request.get("id") or ""), bool(request.get("offline")))


def store_call(function, *args):
    from umbriel_core import cursor_download, cursor_store
    try:
        return function(*args)
    except (cursor_store.StoreError, cursor_download.CursorError) as error:
        raise HelperError(str(error), getattr(error, "code", "error")) from None


def cmd_cursor_store(request):
    """One page of the Pling store's cursor themes; each file also says which of its themes are downloaded, each
    row which are installed (what can be removed comes from `cursor-themes`)."""
    from umbriel_core import cursor_download, cursor_store
    from umbriel_core.cursor_themes import installed_cursor_themes
    page = store_call(cursor_store.listing, str(request.get("sort") or "popular"), str(request.get("search") or ""),
                      request.get("page") or 0, bool(request.get("offline")))
    cursor_download.prune_stale(data_dir())  # downloads of an older extraction: downloaded again
    cached, installed = cursor_download.cached_themes(data_dir()), set(installed_cursor_themes())
    for row in page["rows"]:
        downloaded = []
        for file in row["files"]:
            record = cursor_download.read_complete(os.path.join(cursor_download.cache_dir(data_dir()),
                                                                cursor_store.cache_key(row["id"], file["file"])))
            file["themes"] = record["themes"] if record else []
            downloaded += [theme for theme in file["themes"] if theme in cached or theme in installed]
        row["installed"] = [theme for theme in downloaded if theme in installed]
    return page


def cmd_icon_store(request):
    """One page of the Pling store's icon themes: listed and linked only, nothing is downloaded for them."""
    from umbriel_core import cursor_store
    return store_call(cursor_store.listing, str(request.get("sort") or "popular"), str(request.get("search") or ""),
                      request.get("page") or 0, bool(request.get("offline")), "icon")


def cmd_cursor_store_previews(request):
    from umbriel_core import cursor_store
    items = request.get("items")
    return cursor_store.previews(data_dir(), items if isinstance(items, dict) else {}, bool(request.get("offline")))


def cmd_cursor_store_download(request):
    """Download one archive of a store item into the private cache (installed only by a save that picks it)."""
    from umbriel_core import cursor_store
    return store_call(cursor_store.download, data_dir(), request.get("id"), request.get("file"),
                      bool(request.get("offline")))


def cmd_icon_themes(request):
    """The installed icon themes with a few of their icons, and the one apps use now."""
    from umbriel_core import icon_themes
    return {**icon_themes.previews(), **{key: value for key, value in icon_settings().items()
                                          if key in ("theme", "targets")}}


def cmd_cursor_themes(request):
    """The installed cursor themes with preview strips (drawn once into the private cache)."""
    from umbriel_core import cursor_preview
    return cursor_preview.previews(data_dir())
