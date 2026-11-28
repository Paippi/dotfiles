#!/usr/bin/env bash
# Caps Lock as Esc and Ctrl, using keyd (works under sway/Wayland, X11 and
# the text console, unlike the old xcape version):
#
#   Caps Lock tapped alone          -> Esc
#   Caps Lock held with another key -> Ctrl   (Caps+c = Ctrl+c)
#   Shift + Caps Lock               -> Caps Lock (on/off)
#
#   swap-caps-and-esc.sh                   turn it on (installs keyd if needed)
#   swap-caps-and-esc.sh 3434:0361 ...     turn it on, but leave these
#                                          keyboards alone
#   swap-caps-and-esc.sh --off             turn it off again
#
# Keyboards listed in SKIP_KEYBOARDS (or given as arguments) are never
# remapped, e.g. a keyboard that already does this in its own firmware.
# Every other keyboard is, whether the skipped one is plugged in or not.
#
# To find a keyboard's ID (vendor:product):
#   sudo keyd monitor      then press a key on it; the ID is in the output
#   lsusb                  the "ID xxxx:yyyy" of the keyboard's line
#
# keyd runs as a system service and applies to all users.
# Location: ~/bin/swap-caps-and-esc.sh

set -euo pipefail

# Keyboards to leave alone, as vendor:product IDs separated by spaces.
SKIP_KEYBOARDS=""

CONF=/etc/keyd/caps-esc.conf

if [ "${1:-}" = "--off" ]; then
    if [ -e "$CONF" ]; then
        sudo rm -- "$CONF"
        sudo keyd reload 2>/dev/null || sudo systemctl restart keyd
        echo "Caps Lock is back to normal."
    else
        echo "Nothing to turn off ($CONF doesn't exist)."
    fi
    exit 0
fi

if ! command -v keyd >/dev/null 2>&1; then
    echo "Installing keyd..."
    if command -v apt-get >/dev/null 2>&1; then
        sudo apt-get install -y keyd
    elif command -v pacman >/dev/null 2>&1; then
        sudo pacman --noconfirm --needed -S keyd
    else
        echo "Error: install keyd with your package manager first." >&2
        exit 1
    fi
fi

# Arguments override SKIP_KEYBOARDS. Check they look like IDs.
skip=("$@")
[ ${#skip[@]} -eq 0 ] && read -r -a skip <<< "$SKIP_KEYBOARDS"
for id in "${skip[@]}"; do
    if ! [[ "$id" =~ ^[0-9a-fA-F]{4}:[0-9a-fA-F]{4}$ ]]; then
        echo "Error: \"$id\" isn't a keyboard ID like 3434:0361." >&2
        exit 1
    fi
done

ids="*"
for id in "${skip[@]}"; do
    ids+=$'\n'"-${id,,}"
done

sudo mkdir -p /etc/keyd
sudo tee "$CONF" >/dev/null <<EOF
# Written by ~/bin/swap-caps-and-esc.sh
# "*" = every keyboard; lines starting with "-" are keyboards left alone.
[ids]
$ids

[main]
# Tap: Esc. Hold together with another key: Ctrl.
capslock = overload(control, esc)

[shift]
# Shift + Caps Lock: the real Caps Lock.
capslock = capslock
EOF
sudo chmod 644 "$CONF"

sudo systemctl enable --now keyd
# Pick up the new config if keyd was already running.
sudo keyd reload 2>/dev/null || sudo systemctl restart keyd

echo "Done: Caps Lock is now Esc when tapped and Ctrl when held; Shift+Caps Lock is Caps Lock."
if [ ${#skip[@]} -gt 0 ]; then
    echo "Left alone: ${skip[*]}"
fi
echo "Undo with: $0 --off"
