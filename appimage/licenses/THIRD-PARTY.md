# Software inside the AppImage

Umbriel Settings itself is under the [MIT License](../../LICENSE). The AppImage also contains the software below, which stays
under its own licenses. Inside the AppImage, this file and all license texts are in `usr/share/licenses/Umbriel-Settings/`.

| Part | Version | License | License text | Source code |
| --- | --- | --- | --- | --- |
| Qt | 6.12.0 | LGPL 3 | [lgpl-3.0.txt](lgpl-3.0.txt), [gpl-3.0.txt](gpl-3.0.txt) | [download.qt.io](https://download.qt.io/official_releases/qt/6.12/6.12.0/) |
| Qt WebEngine | 6.140.0 | LGPL 3, with Chromium parts under BSD, LGPL 2.1 and others | as for Qt, and [lgpl-2.1.txt](lgpl-2.1.txt) | [download.qt.io](https://download.qt.io/official_releases/qtwebengine/6.140/6.140.0/src/) |
| PySide6 and Shiboken6 | 6.12.0 | LGPL 3 | as for Qt | [download.qt.io](https://download.qt.io/official_releases/QtForPython/pyside6/PySide6-6.12.0-src/) |
| Third-party code inside Qt and PySide6 | | mostly MIT, BSD and Apache 2.0 | [qt-third-party.txt](qt-third-party.txt) | part of the Qt source code |
| Third-party code inside Qt WebEngine | | mostly BSD, MIT and Apache 2.0; FFmpeg and WebKit parts LGPL 2.1 | [qtwebengine-third-party.txt](qtwebengine-third-party.txt) | part of the Qt WebEngine source code |
| ICU | 73 | Unicode License | [icu.txt](icu.txt) | [unicode-org/icu](https://github.com/unicode-org/icu/tree/release-73-2) |
| Python | 3.12.15 | PSF License | [python.txt](python.txt), which also covers OpenSSL, libffi and others | [python.org](https://www.python.org/downloads/release/python-31215/) |
| lupa with Lua 5.4 | 2.8 | MIT | next to the package, in `lupa-2.8.dist-info/licenses/` | [scoder/lupa](https://github.com/scoder/lupa) |
| tomlkit | 0.15.2 | MIT | next to the package, in `tomlkit-0.15.2.dist-info/licenses/` | [python-poetry/tomlkit](https://github.com/python-poetry/tomlkit) |
| packaging | 26.3 | Apache 2.0 or BSD | next to the package, in `packaging-26.3.dist-info/licenses/` | [pypa/packaging](https://github.com/pypa/packaging) |
| Tabler Icons | | MIT | `umbriel_settings/host/web/fonts/LICENSE-tabler-icons.txt` | [tabler/tabler-icons](https://github.com/tabler/tabler-icons) |
| bzip2, python-appimage | | BSD-like, MIT | [small-parts.txt](small-parts.txt) | [bzip2](https://sourceware.org/bzip2/), [python-appimage](https://github.com/niess/python-appimage) |
| XZ (liblzma), SQLite | | public domain | | [xz](https://tukaani.org/xz/), [sqlite.org](https://www.sqlite.org/) |
| AppImage runtime | 20251108 | MIT, with libfuse under LGPL 2.1 | [small-parts.txt](small-parts.txt) | [AppImage/type2-runtime](https://github.com/AppImage/type2-runtime/tree/20251108) |

The Qt, PySide6 and Python files are the official builds from [PyPI](https://pypi.org/project/PySide6/) and
[python-appimage](https://github.com/niess/python-appimage). They are not modified; parts that the app doesn't need are left
out.

## Using another version of Qt

The LGPL gives you the right to replace the LGPL libraries. They are separate files, so this works without rebuilding the app:

```sh
./Umbriel-Settings-*.AppImage --appimage-extract
# replace files in squashfs-root/opt/python3.12/lib/python3.12/site-packages/PySide6/
squashfs-root/AppRun
```

You can also run the app from its [source code](https://github.com/0rz0rz0rz/Umbriel-Settings) with any PySide6. You may
modify these libraries for your own use, and reverse engineer the app to debug such changes.
