#!/usr/bin/env bash
# Convert a flow id (e.g. 10.0.0.1:51234-10.0.0.2:443-6) into a Wireshark
# display filter and put it on the clipboard. Bound to $mod+Shift+w.
#
# Where the flow id is taken from, first one that converts wins:
#   1. the text selected with the mouse (primary selection)
#   2. the clipboard, e.g. after yanking it in Neovim or pressing Ctrl+Shift+C
# Then paste the filter into Wireshark with Ctrl+V.
# Location: ~/bin/convert-to-wireshark.sh

# The .py next to this script, by full path: sway's PATH may not include ~/bin.
here="$(dirname "$(readlink -f "$0")")"

notify() {
    # Backgrounded so a missing notification daemon can't hold things up.
    notify-send -a "Wireshark filter" "$@" >/dev/null 2>&1 &
}

# Print the filter for $1, or fail if $1 isn't a flow id. The converter
# prints its input unchanged when it can't convert it.
convert() {
    local text="$1" filter
    [ -n "$text" ] || return 1
    filter="$(printf '%s\n' "$text" | "$here/convert-to-wireshark.py" 2>/dev/null)"
    [ -n "$filter" ] && [ "$filter" != "$text" ] || return 1
    printf '%s' "$filter"
}

selection="$(wl-paste --primary --no-newline 2>/dev/null)"
clipboard="$(wl-paste --no-newline 2>/dev/null)"

if filter="$(convert "$selection")"; then
    source="selection"
elif filter="$(convert "$clipboard")"; then
    source="clipboard"
else
    notify "No flow id found" "Neither the selected text nor the clipboard is a flow id."
    exit 1
fi

printf '%s' "$filter" | wl-copy
notify "Copied to clipboard (from $source)" "$filter"
