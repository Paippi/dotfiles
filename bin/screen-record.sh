#!/usr/bin/env bash
# Toggle screen recording. Bound to $mod+Shift+r in the sway config.
#   First press:  drag to select an area, or click a monitor to record all of it
#                 (Escape cancels).
#   Second press: stop. The video is saved in ~/videos.
# Notifications show in the recording; for none, first run
#   makoctl mode -a do-not-disturb      (off: makoctl mode -r do-not-disturb)
# Location: ~/bin/screen-record.sh

dir="$HOME/videos"

notify() {
    # Backgrounded so a missing notification daemon can't hold things up.
    notify-send -a "Screen recording" "$@" >/dev/null 2>&1 &
}

# Second press: stop. The first run (below) notices, cleans up and says so.
if pgrep -x wf-recorder >/dev/null; then
    pkill -INT -x wf-recorder
    exit 0
fi

geometry="$(slurp -o)" || exit 0
mkdir -p "$dir"
file="$dir/recording-$(date +%Y-%m-%d_%H-%M-%S).mp4"

notify -t 1500 "Recording starts" "Press Super+Shift+R again to stop"

# yuv420p so the video plays everywhere (browsers, Teams, phones).
wf-recorder -g "$geometry" --pixel-format yuv420p -f "$file" >/dev/null 2>&1

notify -t 4000 "Recording stopped" "Saved in $dir"
