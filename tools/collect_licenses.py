#!/usr/bin/env python3
"""Collect the license texts of everything the AppImage bundles into appimage/licenses/.

    python3 tools/collect_licenses.py

Run it after changing PySide6 in python/requirements.txt or a version in update_appimage_pins.py, and commit the
result: the build only copies the files. The texts come from the source archives of exactly the bundled Qt version,
checked against Qt's checksums, and from the official pages of Qt, Python and ICU. Downloads are kept in
appimage/cache/licenses/.
"""

import concurrent.futures
import hashlib
import html
import json
import os
import posixpath
import re
import sys
import tarfile
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "appimage", "licenses")
CACHE = os.path.join(ROOT, "appimage", "cache", "licenses")
QT_MODULES = ("qtbase", "qtdeclarative", "qtimageformats", "qtpositioning", "qtsvg", "qtwayland",
              "qtwebchannel", "qtwebsockets")
QT = "https://download.qt.io/official_releases"
DOCS = "https://doc.qt.io/qt-6/"
ICU_VERSION = "73"
# Parts of Qt's sources that are not in a Linux build, or belong to Qt modules the AppImage leaves out.
GNU = {"lgpl-3.0.txt": "LGPL-3.0-only.txt", "gpl-3.0.txt": "GPL-3.0-only.txt", "lgpl-2.1.txt": "LGPL-2.1-or-later.txt"}
RAW = "https://raw.githubusercontent.com"
SMALL = (  # what the Python base image and the AppImage runtime add
    ("bzip2", "https://sourceware.org/git/?p=bzip2.git;a=blob_plain;f=LICENSE;hb=HEAD"),
    ("python-appimage (start script and sitecustomize.py)",
     f"{RAW}/niess/python-appimage/master/python_appimage/data/LICENSE"),
    ("AppImage type2-runtime", f"{RAW}/AppImage/type2-runtime/main/LICENSE"),
    ("squashfuse, in the AppImage runtime", f"{RAW}/vasi/squashfuse/master/LICENSE"),
    ("Zstandard, in the AppImage runtime", f"{RAW}/facebook/zstd/dev/LICENSE"),
    ("zlib, in the AppImage runtime", f"{RAW}/madler/zlib/master/LICENSE"),
    ("musl libc, in the AppImage runtime", f"{RAW}/kraj/musl/master/COPYRIGHT"),
    ("libfuse, in the AppImage runtime  [LGPL-2.1]", f"{RAW}/libfuse/libfuse/master/LGPL2.txt"),
)
NOT_SHIPPED = re.compile(r"Qt Test module|D3D12|Direct 3D|macOS\.|for macOS|for Windows|Android platform|"
                         r"WebAssembly|build system")
RULE = "=" * 100


def fetch(url, name=None, md5=None):
    path = os.path.join(CACHE, name or url.rsplit("/", 1)[1])
    if not os.path.exists(path):
        with urllib.request.urlopen(url, timeout=60) as reply:
            data = reply.read()
        with open(path + ".part", "wb") as out:
            out.write(data)
        os.replace(path + ".part", path)
    with open(path, "rb") as handle:
        data = handle.read()
    if md5 and hashlib.md5(data, usedforsecurity=False).hexdigest() != md5:
        os.unlink(path)
        sys.exit(f"Checksum mismatch: {url}")
    return path, data


def pinned(package):
    with open(os.path.join(ROOT, "appimage", "requirements.lock"), encoding="utf-8") as handle:
        return re.search(rf"^{package}==(\S+)", handle.read(), re.M).group(1)


def write(name, text):
    with open(os.path.join(OUT, name), "w", encoding="utf-8") as out:
        out.write(text.rstrip() + "\n")
    print(f"{name}: {len(text) // 1024} KiB")


def grouped(title, entries):
    """`entries` are (heading, license text) pairs; components with the same text share it."""
    texts = {}
    for heading, text in entries:
        texts.setdefault(re.sub(r"\s+", " ", text).strip(), (text.strip("\n"), []))[1].append(heading)
    parts = [title]
    for text, headings in texts.values():
        parts.append(RULE + "\n" + "\n".join(headings) + "\n" + RULE + "\n\n" + text + "\n")
    return "\n".join(parts)


def attributions(archive):
    """Third-party components that a Qt source archive declares in its qt_attribution.json files."""
    entries = []
    with tarfile.open(archive) as tar:
        files = {member.name: member for member in tar.getmembers() if member.isfile()}
        top = next(iter(files)).split("/", 1)[0]

        def read(name):
            return tar.extractfile(files[name]).read().decode("utf-8", "replace") if name in files else None

        for name in sorted(files):
            if not name.endswith("/qt_attribution.json"):
                continue
            found = json.loads(read(name), strict=False)
            for item in found if isinstance(found, list) else [found]:
                if "libs" not in item.get("QtParts", ["libs"]) or NOT_SHIPPED.search(item.get("QtUsage", "")):
                    continue
                listed = item.get("LicenseFiles") or item.get("LicenseFile") or []
                paths = [posixpath.normpath(posixpath.join(posixpath.dirname(name), file))
                         for file in ([listed] if isinstance(listed, str) else listed)]
                ids = re.findall(r"[A-Za-z][\w.+-]+", re.sub(r"\b(AND|OR|WITH)\b", " ", item.get("LicenseId", "")))
                if not paths:
                    paths = [f"{top}/LICENSES/{one}.txt" for one in ids]
                texts = [read(path) for path in paths]
                if None in texts or not texts:
                    if "Public-Domain" not in item.get("LicenseId", "") and "blessing" not in ids:
                        sys.exit(f"No license text for {item['Name']} in {name}: {paths}")
                    texts = ["Public domain."]
                copyrights = item.get("Copyright", "")
                heading = f"{item['Name']} {item.get('Version', '')}".strip()
                heading += f"  [{item.get('LicenseId') or item.get('License')}]"
                note = copyrights if isinstance(copyrights, str) else "\n".join(copyrights)
                heading += "".join(f"\n    {line.strip()}" for line in note.splitlines() if line.strip())
                entries.append((heading, "\n\n".join(texts)))
    return entries


def plain(fragment):
    return html.unescape(html.unescape(re.sub(r"<[^>]+>", "", fragment)))  # Qt's pages are escaped twice


def webengine():
    """The third-party components of Chromium inside Qt WebEngine, from Qt's official license pages."""
    index = fetch(DOCS + "qtwebengine-licensing.html")[1].decode("utf-8")
    documented = re.search(r"Qt WebEngine (6\.\d+)\.\d+", index)
    bundled = pinned("PySide6-WebEngine").rsplit(".", 1)[1]  # 6.12.0.140 carries Qt WebEngine 6.140.0
    if documented.group(1) != f"6.{bundled}":
        sys.exit(f"Qt's license pages describe {documented.group(0)}, but the AppImage bundles 6.{bundled}")
    pages = list(dict.fromkeys(re.findall(r'href="(qtwebengine-3rdparty[^"]+\.html)"', index)))
    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        bodies = list(pool.map(lambda page: fetch(DOCS + page)[1].decode("utf-8"), pages))
    entries = []
    for page, body in zip(pages, bodies, strict=True):
        name = plain(re.search(r'<h1 class="title">(.*?)</h1>', body, re.S).group(1)).strip()
        listed = re.search(rf'href="{re.escape(page)}">.*?</a>.*?<p>(.*?)</p>', index, re.S)
        text = "\n\n".join(plain(block) for block in re.findall(r"<pre[^>]*>(.*?)</pre>", body, re.S))
        home = re.search(r'<a href="([^"]+)">Project Homepage</a>', body)
        if not text.strip():
            sys.exit(f"No license text on {page}")
        label = "" if "chromium-global" in page else f"  [{' '.join(plain(listed.group(1)).split())}]"
        entries.append((name + label + (f"\n    {home.group(1)}" if home else ""), text))
    return documented.group(0), entries


def main():
    os.makedirs(CACHE, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    version = pinned("PySide6")
    base = f"{QT}/qt/{version.rsplit('.', 1)[0]}/{version}/submodules"
    sums = dict(reversed(line.split()) for line in
                fetch(f"{base}/md5sums.txt", f"md5sums-{version}.txt")[1].decode().splitlines() if line.strip())
    names = [f"{module}-everywhere-src-{version}.tar.xz" for module in QT_MODULES]
    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        archives = [path for path, _ in pool.map(lambda name: fetch(f"{base}/{name}", md5=sums[name]), names)]
    pyside = f"pyside-setup-everywhere-src-{version}.tar.xz"
    archives.append(fetch(f"{QT}/QtForPython/pyside6/PySide6-{version}-src/{pyside}")[0])
    with concurrent.futures.ProcessPoolExecutor(4) as pool:
        entries = [entry for found in pool.map(attributions, archives) for entry in found]
    write("qt-third-party.txt", grouped(f"Third-party components inside Qt {version} and PySide6 {version}\n", entries))

    documented, entries = webengine()
    print(f"{len(entries)} components in {documented}")
    write("qtwebengine-third-party.txt", grouped(
        f"Third-party components inside Qt WebEngine (Chromium)\n\nSource: Qt's license pages for {documented},\n"
        f"{DOCS}qtwebengine-licensing.html\n", entries))

    with open(os.path.join(ROOT, "appimage", "pins.sh"), encoding="utf-8") as handle:
        python = re.search(r"python(3\.\d+\.\d+)-cp", handle.read()).group(1)
    write("python.txt", fetch(f"{RAW}/python/cpython/v{python}/Doc/license.rst", f"python-{python}.rst")[1].decode())
    icu = f"{RAW}/unicode-org/icu/release-{ICU_VERSION}-2/icu4c/LICENSE"
    write("icu.txt", fetch(icu, f"icu-{ICU_VERSION}.txt")[1].decode())
    write("small-parts.txt", grouped("Small parts of the AppImage\n", [
        (name, fetch(url, f"small-{index}.txt")[1].decode()) for index, (name, url) in enumerate(SMALL)]))
    with tarfile.open(archives[0]) as tar:
        for name, source in GNU.items():
            write(name, tar.extractfile(f"qtbase-everywhere-src-{version}/LICENSES/{source}").read().decode())


if __name__ == "__main__":
    main()
