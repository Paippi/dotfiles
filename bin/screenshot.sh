#!/usr/bin/env bash
# Screenshot of a selected area to the clipboard. Bound to $mod+Shift+s.
# Location: ~/bin/screenshot.sh

# Escape while selecting: do nothing, and leave the clipboard as it was.
geometry="$(slurp)" || exit 0
grim -g "$geometry" - | wl-copy -t image/png
