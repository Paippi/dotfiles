#!/usr/bin/env bash
# Convert the selected flow id (e.g. 10.0.0.1:51234-10.0.0.2:443-6) into a
# Wireshark display filter and put it on the clipboard.
# Bound to $mod+Shift+w: select the flow id with the mouse, press the keys,
# then paste the filter into Wireshark with Ctrl+V.
# Location: ~/bin/convert-to-wireshark.sh

# The .py next to this script, by full path: sway's PATH may not include ~/bin.
here="$(dirname "$(readlink -f "$0")")"

notify() {
    # Backgrounded so a missing notification daemon can't hold things up.
    notify-send -a "Wireshark filter" "$@" >/dev/null 2>&1 &
}

# The primary selection is the text currently selected with the mouse.
input="$(wl-paste --primary --no-newline 2>/dev/null)"
if [ -z "$input" ]; then
    notify "Nothing selected" "Select a flow id first, then press Super+Shift+W."
    exit 1
fi

# The converter prints the input unchanged if it can't convert it.
filter="$(printf '%s\n' "$input" | "$here/convert-to-wireshark.py" 2>/dev/null)"
if [ -z "$filter" ] || [ "$filter" = "$input" ]; then
    notify "Not a flow id" "$input"
    exit 1
fi

printf '%s' "$filter" | wl-copy
notify "Copied to clipboard" "$filter"
