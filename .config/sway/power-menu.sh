#!/usr/bin/env bash
# Power menu for sway, shown with fuzzel. Bound to $mod+Shift+e in the sway
# config. Escape closes it without doing anything.
# Location: ~/.config/sway/power-menu.sh

choice="$(printf '%s\n' Lock Logout Suspend Reboot "Power off" \
    | fuzzel --dmenu --prompt "Power: " --lines 5)" || exit 0

case "$choice" in
    Lock)        swaylock -f --color 002b36 ;;
    Logout)      swaymsg exit ;;
    # Lock first, so the machine is locked when it wakes up.
    Suspend)     swaylock -f --color 002b36 && systemctl suspend ;;
    Reboot)      systemctl reboot ;;
    "Power off") systemctl poweroff ;;
esac
