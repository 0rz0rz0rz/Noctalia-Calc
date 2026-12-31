#!/usr/bin/env bash
# Add Noctalia Calc to the menu, for this user only:
#
#   tools/install.sh                     run it from this folder (keep the folder)
#   tools/install.sh <file.AppImage>     run this AppImage (keep the file where it is)
#   tools/install.sh --remove            take all of it away again
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
data="${XDG_DATA_HOME:-$HOME/.local/share}"
command="$HOME/.local/bin/noctalia-calc"
entry="$data/applications/noctalia-calc.desktop"
icon="$data/icons/hicolor/256x256/apps/noctalia-calc.png"

# GTK shows a broken picture for an icon that an existing cache does not list. A cache older than its folder is ignored,
# which is enough where the tool is missing. No cache is made where there is none: it would go stale for other apps.
refresh_icons() {
    local theme="$data/icons/hicolor"
    if [ -d "$theme" ]; then touch "$theme"; fi
    if [ -f "$theme/icon-theme.cache" ] && command -v gtk-update-icon-cache >/dev/null; then
        gtk-update-icon-cache -q -f -t "$theme" || true
    fi
}

if [ -e "$command" ] && ! grep -q '^# Written by tools/install.sh' "$command"; then
    echo "$command exists and is not from this script; nothing was changed" >&2
    exit 1
fi
if [ "${1:-}" = "--remove" ]; then
    rm -f "$command" "$entry" "$icon"
    refresh_icons
    echo "Removed $command, $entry and $icon"
    exit 0
fi
if [ $# -gt 0 ]; then
    target="$(realpath -e "$1")"
    if [ ! -f "$target" ] || [ ! -x "$target" ]; then echo "Not an executable file: $target" >&2; exit 1; fi
    start="$(printf 'exec %q "$@"' "$target")"
else
    python=python3
    if [ -x "$root/.venv/bin/python" ]; then python="$root/.venv/bin/python"; fi
    start="$(printf 'exec %q %q "$@"' "$python" "$root/noctalia-calc-app/main.py")"
fi

mkdir -p "$(dirname "$command")" "$(dirname "$entry")" "$(dirname "$icon")"
printf '#!/usr/bin/env bash\n# Written by tools/install.sh of Noctalia Calc\n%s\n' "$start" > "$command"
chmod +x "$command"
# Quotes only where the path needs them.
run="$command"
[[ "$run" =~ ^[A-Za-z0-9_./+@:,-]+$ ]] || run="\"$command\""
sed "s|^Exec=noctalia-calc|Exec=$run|" "$root/appimage/recipe/noctalia-calc.desktop" > "$entry"
cp "$root/appimage/recipe/noctalia-calc.png" "$icon"
refresh_icons
echo "Installed $command and $entry"
