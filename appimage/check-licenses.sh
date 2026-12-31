#!/usr/bin/env bash
# Check that licenses/ describes the versions the AppImage bundles.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=appimage/pins.sh
. "$here/pins.sh"
failed=0

need() {  # file text
    grep -qF -- "$2" "$here/licenses/$1" 2>/dev/null || { echo "licenses/$1 does not mention: $2" >&2; failed=1; }
}
locked() { sed -n "s/^$1==\([^ ]*\).*/\1/p" "$here/requirements.lock"; }

qt="$(locked PySide6)"
webengine="$(locked PySide6-WebEngine)"
python="${BASE_IMAGE_URL_x86_64##*/python}"
python="${python%%-cp*}"
runtime="${RUNTIME_URL_x86_64#*/download/}"
runtime="${runtime%%/*}"
need qt-third-party.txt "Qt $qt and PySide6 $qt"
need qtwebengine-third-party.txt "Qt WebEngine ${qt%%.*}.${webengine##*.}."
need THIRD-PARTY.md "| Qt | $qt |"
need THIRD-PARTY.md "| PySide6 and Shiboken6 | $qt |"
need THIRD-PARTY.md "| Qt WebEngine | ${qt%%.*}.${webengine##*.}."
need THIRD-PARTY.md "| Python | $python |"
need THIRD-PARTY.md "| lupa with Lua 5.4 | $(locked lupa) |"
need THIRD-PARTY.md "| tomlkit | $(locked tomlkit) |"
need THIRD-PARTY.md "| AppImage runtime | $runtime |"
need python.txt "Python"
need icu.txt "UNICODE"
need small-parts.txt "libfuse"
need lgpl-3.0.txt "GNU LESSER GENERAL PUBLIC LICENSE"
need gpl-3.0.txt "GNU GENERAL PUBLIC LICENSE"
need lgpl-2.1.txt "GNU LESSER GENERAL PUBLIC LICENSE"
exit "$failed"
