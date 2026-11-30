#!/usr/bin/env bash
# Stage a showcase of the desktop on workspace 9 and capture it for the README.
#
#   readme-demo.sh              screenshot only  -> ~/pictures/readme/screenshot.png
#   readme-demo.sh --record     screenshot + short recording
#                                                -> ~/pictures/readme/demo.gif
#
# Personal details are kept out of the pictures: the bar shows made-up values
# while the script runs, the terminals show a "demo" prompt instead of your
# username, and the wallpaper is replaced by a plain background. Everything is
# put back afterwards (sway reload).
#
# Needs: grim, wf-recorder and ffmpeg (for --record).
# Location: ~/bin/readme-demo.sh

set -euo pipefail

RECORD=0
[ "${1:-}" = "--record" ] && RECORD=1

OUT="$HOME/pictures/readme"
WS="9"
DEMO="$(mktemp -d /tmp/readme-demo.XXXX)"
mkdir -p "$OUT"

for tool in grim swaymsg foot nvim fuzzel; do
    command -v "$tool" >/dev/null || { echo "Missing: $tool" >&2; exit 1; }
done
if [ "$RECORD" -eq 1 ]; then
    for tool in wf-recorder ffmpeg; do
        command -v "$tool" >/dev/null || { echo "Missing: $tool (needed for --record)" >&2; exit 1; }
    done
fi

# Workspace 9 must be empty, so nothing private ends up in the pictures.
if swaymsg -t get_tree | grep -q "\"name\": \"$WS\""; then
    if [ "$(swaymsg -t get_workspaces | python3 -c "
import json,sys
ws=[w for w in json.load(sys.stdin) if w['name']=='$WS']
print(len(ws[0]['nodes'])+len(ws[0]['floating_nodes']) if ws else 0)")" != "0" ]; then
        echo "Workspace $WS isn't empty; close its windows first." >&2
        exit 1
    fi
fi

original_ws="$(swaymsg -t get_workspaces | python3 -c "
import json,sys; print([w['name'] for w in json.load(sys.stdin) if w['focused']][0])")"
output="$(swaymsg -t get_outputs | python3 -c "
import json,sys; print([o['name'] for o in json.load(sys.stdin) if o['focused']][0])")"
bar_id="$(swaymsg -t get_bar_config | python3 -c "import json,sys; print(json.load(sys.stdin)[0])")"

cleanup() {
    swaymsg '[app_id="^readme-demo"] kill' >/dev/null 2>&1 || true
    pkill -x fuzzel 2>/dev/null || true
    pkill -INT -x wf-recorder 2>/dev/null || true
    rm -r -- "$DEMO"
    # Reload restores the real bar and, with the exec_always wallpaper line
    # in the sway config, the real wallpaper; then go back where we were.
    [ -n "${plain_bg_pid:-}" ] && kill "$plain_bg_pid" 2>/dev/null || true
    makoctl mode -r readme-demo >/dev/null 2>&1 || true
    swaymsg reload >/dev/null
    sleep 1
    swaymsg workspace "$original_ws" >/dev/null
    if ! pgrep -x swaybg >/dev/null; then
        echo "Note: the wallpaper didn't come back by itself. Your sway config" >&2
        echo "probably still starts swaybg with 'exec' instead of 'exec_always'." >&2
        echo "Log out and back in, or start it again by hand." >&2
    fi
}
trap cleanup EXIT

# --- Demo content ------------------------------------------------------------

mkdir -p "$DEMO/dotfiles"
(
    cd "$DEMO/dotfiles"
    mkdir -p .config pictures scripts
    touch README.md notes.md wallpaper.jpg screenshot.png backup.tar.gz .zshrc
    printf '#!/bin/sh\n' > setup.sh && chmod +x setup.sh
    ln -s README.md readme-link
)

cat > "$DEMO/example.py" <<'PY'
"""Small example to show the editor colours."""
from dataclasses import dataclass


@dataclass
class Window:
    app_id: str
    workspace: int = 1
    floating: bool = False

    def move_to(self, workspace: int) -> None:
        # Like sway's "move container to workspace"
        self.workspace = workspace


def tile(windows: list[Window]) -> dict[int, list[str]]:
    layout: dict[int, list[str]] = {}
    for window in windows:
        layout.setdefault(window.workspace, []).append(window.app_id)
    return layout


if __name__ == "__main__":
    apps = [Window("foot"), Window("firefox", 2), Window("spotify", 10)]
    print(tile(apps))
PY

# A prompt in the powerline style, with "demo" instead of your username.
cat > "$DEMO/prompt.sh" <<'SH'
prompt() {
    printf '\033[1;38;2;208;208;208;48;2;85;139;46m demo \033[0m'
    printf '\033[38;2;85;139;46;48;2;88;88;88m\356\202\260\033[0m'
    printf '\033[38;2;208;208;208;48;2;88;88;88m ~/dotfiles \033[0m'
    printf '\033[38;2;88;88;88m\356\202\260\033[0m %s\n' "$1"
}
SH

cat > "$DEMO/term.sh" <<'SH'
source "$1/prompt.sh"
cd "$1/dotfiles"
eval "$(dircolors -b ~/.dircolors 2>/dev/null || dircolors -b)"
# -g and -o leave out the owner and group, so your username isn't shown.
prompt "ls -go"
ls -go --color=always | tail -n +2
echo
prompt "colortest.sh"
if command -v colortest.sh >/dev/null; then
    colortest.sh | tail -n +17
fi
prompt ""
sleep 600
SH

# Third terminal: a made-up git log (fixed text, so nothing personal shows).
cat > "$DEMO/log.sh" <<'SH'
source "$1/prompt.sh"
cd "$1/dotfiles"
prompt "git log --oneline --graph"
y=$'\033[33m'; g=$'\033[32m'; c=$'\033[36m'; r=$'\033[0m'
printf '%s\n' \
    "* ${y}a538cd9${r} ${c}(HEAD -> main)${r} Reimplement swap-caps-and-esc for wayland" \
    "* ${y}747b0f4${r} Add missing files to readme" \
    "* ${y}33f86b5${r} Add picture, video and automate the presentation" \
    "* ${y}6b38b2f${r} Add exec bit to deb setup" \
    "* ${y}c7d084d${r} Change image viewer to swayimg" \
    "* ${y}3087111${r} Remove i3/X11 leftovers"
echo
prompt ""
sleep 600
SH

# --- Staging -----------------------------------------------------------------

# Only the demo's own notifications while capturing: the [mode=readme-demo]
# sections in ~/.config/mako/config hide everything else (e.g. chat messages).
SHOW_NOTIFICATIONS=0
if command -v makoctl >/dev/null && grep -qs '^\[mode=readme-demo\]' "$HOME/.config/mako/config" \
    && makoctl mode -a readme-demo >/dev/null 2>&1; then
    SHOW_NOTIFICATIONS=1
else
    echo "Note: mako's readme-demo mode isn't set up, so notifications are left out." >&2
fi

demo_notification() {
    [ "$SHOW_NOTIFICATIONS" -eq 1 ] || return 0
    notify-send -a readme-demo -t "$1" "Copied to clipboard (from selection)" \
        "ip.addr == 10.0.0.12 && tcp.port == 51234 && ip.addr == 10.0.0.40 && tcp.port == 443"
}

# Plain background while capturing, so the wallpaper (which may not be yours
# to publish) never shows up in the pictures.
pkill -x swaybg 2>/dev/null || true
swaybg -c '#1c1c1c' >/dev/null 2>&1 &
plain_bg_pid=$!

swaymsg workspace "$WS" >/dev/null

# Made-up status bar values while capturing, sent as separate blocks with the
# same colours and spacing as the real i3blocks bar (IP and strong Wi-Fi in
# the border green, everything else in the normal text colour).
cat > "$DEMO/status.sh" <<'SH'
#!/usr/bin/env bash
blocks='[
 {"full_text":" MEM 4.2G","separator":false,"separator_block_width":15},
 {"full_text":" SWAP 0B","separator":false,"separator_block_width":15},
 {"full_text":" HOME 41%","separator_block_width":15},
 {"full_text":" 10.0.0.12","color":"#558b2e","separator":false,"separator_block_width":15},
 {"full_text":" wifi: 82%","color":"#558b2e","separator_block_width":15},
 {"full_text":" ⚡ 87%","separator_block_width":15},
 {"full_text":" ♪ 35%","separator_block_width":15},
 {"full_text":" 2026-01-15 09:41:00","separator_block_width":15}
]'
echo '{"version":1}'
echo '['
echo "$blocks"
while sleep 1; do echo ",$blocks"; done
SH
swaymsg "bar $bar_id status_command bash $DEMO/status.sh" >/dev/null

open_terminal() {
    # Started in the demo folder, so e.g. NERDTree doesn't list your home folder.
    foot --app-id="readme-demo-$1" --working-directory="$DEMO/dotfiles" "${@:2}" >/dev/null 2>&1 &
    for _ in $(seq 40); do
        swaymsg -t get_tree | grep -q "\"app_id\": \"readme-demo-$1\"" && return 0
        sleep 0.25
    done
}

# Layout: one terminal on the left, the editor and a second terminal stacked
# on the right, so the borders between windows are easy to see.
stage() {
    open_terminal term bash "$DEMO/term.sh" "$DEMO"
    sleep 0.6
    open_terminal editor nvim "$DEMO/example.py"
    sleep 0.6
    swaymsg '[app_id="readme-demo-editor"] split vertical' >/dev/null
    open_terminal log bash "$DEMO/log.sh" "$DEMO"
    sleep 0.8
    swaymsg '[app_id="readme-demo-term"] focus' >/dev/null
    sleep 0.6
    swaymsg '[app_id="readme-demo-log"] focus' >/dev/null
    sleep 0.6
    swaymsg '[app_id="readme-demo-editor"] focus' >/dev/null
    sleep 1.5
}

show_launcher() {
    printf 'Firefox\nFiles\nfoot\nNeovim\nPavucontrol\nRanger\nSpotify\n' \
        | fuzzel --dmenu --lines 7 >/dev/null 2>&1 &
    sleep "$1"
}

# --- Recording ---------------------------------------------------------------

if [ "$RECORD" -eq 1 ]; then
    wf-recorder -o "$output" --pixel-format yuv420p -f "$DEMO/demo.mp4" >/dev/null 2>&1 &
    sleep 1
    stage
    show_launcher 2.5
    pkill -x fuzzel || true
    sleep 0.5
    demo_notification 3000
    sleep 3.5
    swaymsg layout tabbed >/dev/null;       sleep 1.5
    swaymsg layout toggle split >/dev/null; sleep 1.5
    pkill -INT -x wf-recorder || true
    sleep 1

    # Small, smooth GIF: 12 fps, 960 px wide, with a palette made for this clip.
    ffmpeg -loglevel error -y -i "$DEMO/demo.mp4" \
        -vf "fps=12,scale=960:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128[p];[b][p]paletteuse=dither=bayer:bayer_scale=4" \
        "$OUT/demo.gif"
    echo "Recording: $OUT/demo.gif ($(du -h "$OUT/demo.gif" | cut -f1))"
else
    stage
fi

# --- Screenshot --------------------------------------------------------------

demo_notification 8000
show_launcher 1.5
grim -o "$output" "$OUT/screenshot.png"
echo "Screenshot: $OUT/screenshot.png"
