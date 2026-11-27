#!/usr/bin/env bash
# Toggle screen recording. Bound to $mod+Shift+r in the sway config.
#   First press:  drag to select an area, or click a monitor to record all of it
#                 (Escape cancels).
#   Second press: stop. The video is saved in ~/videos.
# Location: ~/.config/sway/screen-record.sh

dir="$HOME/videos"

notify() {
    # Backgrounded so a missing notification daemon can't hold things up.
    notify-send -a "Screen recording" "$@" >/dev/null 2>&1 &
}

if pgrep -x wf-recorder >/dev/null; then
    pkill -INT -x wf-recorder
    notify -t 4000 "Recording stopped" "Saved in $dir"
    exit 0
fi

geometry="$(slurp -o)" || exit 0
mkdir -p "$dir"
file="$dir/recording-$(date +%Y-%m-%d_%H-%M-%S).mp4"

notify -t 2000 "Recording started" "Press Super+Shift+R again to stop"
# yuv420p so the video plays everywhere (browsers, Teams, phones).
exec wf-recorder -g "$geometry" --pixel-format yuv420p -f "$file"
