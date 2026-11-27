#!/usr/bin/env bash
# Starts the work web apps and lays them out on their workspace:
#
#   +-----------+-----------+
#   |           |   Teams   |
#   |  Outlook  +-----------+
#   |           |   Zulip   |
#   +-----------+-----------+
#
# Called from ~/.config/sway/config.d/work-apps with the three app IDs
# (Outlook, Teams, Zulip). The for_window rules there move each window to
# the workspace; this script starts them in order and arranges them.
# Location: ~/.config/sway/work-apps.sh (outside config.d, which sway reads
# as config)
set -u

if [ $# -ne 3 ]; then
    echo "Usage: $0 OUTLOOK_ID TEAMS_ID ZULIP_ID" >&2
    exit 1
fi
outlook="$1" teams="$2" zulip="$3"

# Wait up to 60 seconds for a window with this app_id. The first one also
# has to wait for Firefox itself to start.
wait_for() {
    for _ in $(seq 120); do
        swaymsg -t get_tree | grep -Eq "\"app_id\": ?\"$1\"" && return 0
        sleep 0.5
    done
    echo "work-apps: window $1 didn't appear" >&2
    return 1
}

# Start one app and wait for its window. The extra second gives the
# for_window rule time to move it to the workspace before the next one opens,
# so they land in a known order: Outlook, Teams, Zulip.
launch() {
    gtk-launch "$1" && wait_for "$1" && sleep 1
}

launch "$outlook" || exit 1
launch "$teams"   || exit 1
launch "$zulip"   || exit 1

# The workspace is now [Outlook | Teams | Zulip] side by side.
# Put Teams in its own vertical split, move Zulip in under it, then give
# Outlook exactly half the width.
swaymsg "[app_id=\"$teams\"] split vertical, mark --add work_right" >/dev/null
swaymsg "[app_id=\"$zulip\"] move container to mark work_right" >/dev/null
swaymsg "[app_id=\"$teams\"] unmark work_right" >/dev/null
swaymsg "[app_id=\"$outlook\"] resize set width 50 ppt" >/dev/null
