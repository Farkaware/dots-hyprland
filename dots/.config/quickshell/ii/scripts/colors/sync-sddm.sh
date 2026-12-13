#!/usr/bin/env bash
# Mirror the current wallpaper, Material colors and UI font into /var/lib/ii-sddm,
# where the SDDM greeter (which can't read $HOME) picks them up.
# The installer creates that directory owned by the user; without it this is a no-op.
set -euo pipefail

DEST=/var/lib/ii-sddm
[[ -w "$DEST" ]] || exit 0

GEN="${XDG_STATE_HOME:-$HOME/.local/state}/quickshell/user/generated"
wallpaper="${1:-$(cat "$GEN/wallpaper/path.txt" 2>/dev/null || true)}"

# Wallpaper (first frame for video wallpapers)
if [[ -f "$wallpaper" ]]; then
    if [[ "$(file -b --mime-type "$wallpaper")" == video/* ]]; then
        ffmpeg -loglevel error -y -i "$wallpaper" -frames:v 1 -f image2 -c:v png "$DEST/.wallpaper.tmp"
    else
        cp -f "$wallpaper" "$DEST/.wallpaper.tmp"
    fi
    chmod 644 "$DEST/.wallpaper.tmp"
    mv -f "$DEST/.wallpaper.tmp" "$DEST/wallpaper"
fi

# Font
font="$(fc-list -f '%{file}\n' 'Google Sans Flex' | head -n1)"
if [[ -f "$font" ]] && ! cmp -s "$font" "$DEST/font.ttf"; then
    install -m 644 "$font" "$DEST/font.ttf"
fi

# Colors: every key of colors.json becomes a theme option
if [[ -f "$GEN/colors.json" ]]; then
    { echo "[General]"; jq -r 'to_entries[] | "\(.key)=\"\(.value)\""' "$GEN/colors.json"; } > "$DEST/.theme.conf.tmp"
    chmod 644 "$DEST/.theme.conf.tmp"
    mv -f "$DEST/.theme.conf.tmp" "$DEST/theme.conf"
fi
