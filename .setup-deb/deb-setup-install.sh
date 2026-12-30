#!/usr/bin/env bash
# Debian setup: sway desktop, fonts, shell and editor tooling.
set -euo pipefail

BACKPORTS_KERNEL=0
WORK_APPS=0

usage() {
    echo "Usage: $0 [--backports-kernel] [--work-apps]"
    echo "  --backports-kernel   Install the newer kernel, firmware and Mesa from Debian"
    echo "                       backports (needed e.g. for ThinkPad P16 Gen 3 audio and HDMI)"
    echo "  --work-apps          Work machine setup: generate the sway config for the"
    echo "                       Teams/Outlook/Zulip Firefox web apps and install the"
    echo "                       VPN auto-connect script. Create the web apps in"
    echo "                       Firefox first; re-run after recreating them."
}

while [ $# -gt 0 ]; do
    case "$1" in
        --backports-kernel) BACKPORTS_KERNEL=1 ;;
        --work-apps)        WORK_APPS=1 ;;
        -h|--help)          usage; exit 0 ;;
        *)                  echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
    esac
    shift
done

if ! command -v sudo >/dev/null 2>&1; then
    echo "Error: sudo is not installed. As root run: apt install sudo && usermod -aG sudo $USER" >&2
    exit 1
fi

echo "Installing packages..."
sudo apt-get update
sudo apt-get install -y \
    sway swaybg swayidle swaylock xwayland waybar fuzzel foot wl-clipboard  \
    xdg-desktop-portal-wlr grim slurp playerctl brightnessctl              \
    gettext-base autoconf automake pkg-config libgtk-3-bin                 \
    libglib2.0-bin gsettings-desktop-schemas dconf-gsettings-backend       \
    wf-recorder ffmpeg mako-notifier libnotify-bin                         \
    swayimg xdg-utils kanshi                                               \
    htop unzip neovim build-essential git curl wget rsync ranger           \
    alsa-utils pipewire-pulse pipewire-alsa wireplumber pavucontrol        \
    firefox-esr flatpak                                                    \
    fontconfig ttf-bitstream-vera fonts-font-awesome fonts-powerline       \
    fonts-inter powerline                                                  \
    universal-ctags nodejs npm                                             \
    sysstat iw acpi openssh-client openssh-server                          \
    imagemagick zsh util-linux linux-headers-amd64 dkms mpv vlc            \
    qt5ct qt6ct
# Networking is left to Debian's NetworkManager. iwd, dhcpcd and
# systemd-resolved (used on Arch) conflict with it: installing
# systemd-resolved replaces /etc/resolv.conf and breaks DNS mid-script.

echo "Setting swayimg as the default image viewer..."
xdg-mime default swayimg.desktop image/png image/jpeg image/gif image/webp image/bmp image/svg+xml image/tiff

echo "Setting mpv as the default video and audio player..."
xdg-mime default mpv.desktop video/mp4 video/x-matroska video/webm video/quicktime \
    video/x-msvideo video/mpeg video/ogg audio/mpeg audio/flac audio/ogg \
    audio/x-wav audio/mp4 audio/opus

echo "Setting up the PaperColor theme for Qt apps (VLC, Wireshark)..."
# qt5ct themes Qt 5 apps (VLC), qt6ct Qt 6 apps (Wireshark). Both read the
# same palette, ~/.config/qt5ct/colors/PaperColor.conf (in the dotfiles).
mkdir -p "$HOME/.config/qt5ct" "$HOME/.config/qt6ct" "$HOME/.local/share/applications"
envsubst '${HOME}' < "$HOME/.config_templates/qtct.conf" > "$HOME/.config/qt5ct/qt5ct.conf"
envsubst '${HOME}' < "$HOME/.config_templates/qtct.conf" > "$HOME/.config/qt6ct/qt6ct.conf"
# Qt apps only use qt5ct/qt6ct when QT_QPA_PLATFORMTHEME says so. Set it per
# app, in a copy of the app's .desktop file, so nothing else is affected.
qt_theme_app() {   # $1 = .desktop file name, $2 = qt5ct or qt6ct
    local src="/usr/share/applications/$1"
    [ -f "$src" ] || return 0
    sed "s|^Exec=|Exec=env QT_QPA_PLATFORMTHEME=$2 |" "$src" \
        > "$HOME/.local/share/applications/$1"
}
qt_theme_app vlc.desktop qt5ct
qt_theme_app org.wireshark.Wireshark.desktop qt6ct

echo "Selecting the PaperColor theme in Wireshark (5.0 and newer)..."
# Wireshark keeps the theme name in recent_common, which it rewrites itself
# (window sizes, recent files), so only this one line is set here. The theme
# file is .local/lib/wireshark/themes/papercolor.jsonc in the dotfiles.
ws_recent="$HOME/.config/wireshark/recent_common"
mkdir -p "$(dirname "$ws_recent")"
if grep -q '^gui\.theme_name:' "$ws_recent" 2>/dev/null; then
    sed -i 's/^gui\.theme_name:.*/gui.theme_name: papercolor/' "$ws_recent"
else
    echo 'gui.theme_name: papercolor' >> "$ws_recent"
fi

echo "Installing firmware..."
# Audio/DSP firmware for newer Intel laptops (SOF, Cirrus codecs and
# amplifiers). Only loaded on hardware that needs it, harmless elsewhere.
# These live in Debian's non-free-firmware section.
if ! sudo apt-get install -y firmware-sof-signed firmware-cirrus firmware-misc-nonfree; then
    echo "Warning: couldn't install firmware. Make sure 'non-free-firmware' is" >&2
    echo "enabled in your apt sources, then re-run this script." >&2
fi

if [ "$BACKPORTS_KERNEL" -eq 1 ]; then
    echo "Installing kernel and audio firmware from backports..."
    codename="$(. /etc/os-release && echo "$VERSION_CODENAME")"
    backports_list="/etc/apt/sources.list.d/backports.list"
    if ! sudo grep -rqs "${codename}-backports" /etc/apt/sources.list /etc/apt/sources.list.d/; then
        echo "deb http://deb.debian.org/debian ${codename}-backports main non-free-firmware" \
            | sudo tee "$backports_list" >/dev/null
        # sudo tee follows your umask; apt sources must be world-readable or
        # apt run as a normal user (apt policy, apt list) can't read them.
        sudo chmod 0644 "$backports_list"
        sudo apt-get update
    fi
    # The out-of-tree OpenVPN DCO module doesn't build on newer kernels (the
    # feature is in the kernel itself now) and would abort the kernel install.
    if dpkg -s openvpn-dco-dkms >/dev/null 2>&1; then
        sudo apt-get purge -y openvpn-dco-dkms
    fi
    # Newer Mesa as well: sway needs it to drive screens on the NVIDIA card
    # (e.g. the P16 Gen 3's HDMI port, wired to its Blackwell GPU).
    sudo apt-get install -y -t "${codename}-backports" \
        linux-image-amd64 linux-headers-amd64 \
        firmware-sof-signed firmware-cirrus firmware-misc-nonfree alsa-ucm-conf \
        mesa-vulkan-drivers libgl1-mesa-dri libegl-mesa0 libgbm1
    echo "Reboot afterwards to use the new kernel."
fi

echo "Installing Spotify and Telegram from Flathub..."
sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
sudo flatpak install -y --noninteractive flathub com.spotify.Client org.telegram.desktop

echo "Installing SourceCodePro Nerd Font..."
font_dir="$HOME/.local/share/fonts/SourceCodePro-Nerd"
mkdir -p "$font_dir"
tmp_zip="$(mktemp --suffix=.zip)"
curl -fsSL -o "$tmp_zip" \
    https://github.com/ryanoasis/nerd-fonts/releases/latest/download/SourceCodePro.zip
unzip -oq "$tmp_zip" -d "$font_dir"
rm -f "$tmp_zip"
fc-cache -f

echo "Setup i3blocks..."
# Debian stable ships i3blocks 1.4, which can't read the 1.5-style config
# used by i3blocks-contrib (SCRIPT_DIR=..., per-block variables).
# Build 1.5 from source into /usr/local instead.
if [ -x /usr/local/bin/i3blocks ]; then
    echo "i3blocks 1.5 already built, skipping."
else
    sudo apt-get remove -y i3blocks 2>/dev/null || true
    i3blocks_src="$(mktemp -d)"
    git clone --depth 1 --branch 1.5 https://github.com/vivien/i3blocks.git "$i3blocks_src"
    (cd "$i3blocks_src" && ./autogen.sh && ./configure && make && sudo make install)
    rm -rf "$i3blocks_src"
fi

i3blocks_dir="$HOME/.config/i3blocks"
if [ -d "$i3blocks_dir/.git" ]; then
    echo "i3blocks-contrib already cloned, updating."
    git -C "$i3blocks_dir" pull --ff-only || echo "Warning: couldn't update i3blocks-contrib." >&2
elif [ -e "$i3blocks_dir" ]; then
    echo "Warning: $i3blocks_dir exists but isn't a git clone, skipping clone." >&2
else
    git clone https://github.com/vivien/i3blocks-contrib "$i3blocks_dir"
fi
envsubst '${HOME}' < "$HOME/.config_templates/i3blocks_config" > "$i3blocks_dir/config"

echo "Installing oh-my-zsh..."
if [ -d "$HOME/.oh-my-zsh" ]; then
    echo "oh-my-zsh already installed, skipping."
else
    # KEEP_ZSHRC keeps the .zshrc from your dotfiles; RUNZSH=no stops the
    # installer from opening a zsh shell and pausing this script.
    # CHSH=no: the shell is changed below, which also handles LDAP users.
    RUNZSH=no KEEP_ZSHRC=yes CHSH=no \
        sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
fi

echo "Setting zsh as the login shell..."
zsh_path="$(command -v zsh)"
user="$(id -un)"
current_shell="$(getent passwd "$user" | cut -d: -f7)"
if [ "$current_shell" = "$zsh_path" ] || [ "$current_shell" = "/bin/zsh" ]; then
    echo "Login shell is already zsh."
elif grep -q "^$user:" /etc/passwd; then
    # Local account: chsh edits /etc/passwd directly.
    sudo chsh -s "$zsh_path" "$user"
elif systemctl is-active --quiet sssd; then
    # LDAP account through SSSD: chsh can't change it, but SSSD can
    # override the shell on this machine only, without touching LDAP.
    sudo apt-get install -y sssd-tools
    sudo sss_override user-add "$user" -s "$zsh_path"
    sudo systemctl restart sssd
    echo "Shell overridden locally through SSSD. Log out and back in to use zsh."
else
    echo "Warning: $user is not a local account and SSSD isn't running, so the" >&2
    echo "login shell can't be changed here. Ask your LDAP admin to set" >&2
    echo "loginShell to $zsh_path, or set shell=zsh in ~/.config/foot/foot.ini." >&2
fi

echo "Installing vim plugin manager Vundle..."
if [ -d "$HOME/.vim/bundle/Vundle.vim" ]; then
    echo "Vundle already installed, skipping."
else
    mkdir -p "$HOME/.vim/bundle"
    git clone https://github.com/VundleVim/Vundle.vim.git "$HOME/.vim/bundle/Vundle.vim"
fi

echo "Installing pyenv build dependencies..."
sudo apt-get install -y \
    libssl-dev zlib1g-dev libbz2-dev libreadline-dev libsqlite3-dev       \
    libncurses-dev xz-utils tk-dev libxml2-dev libxmlsec1-dev libffi-dev  \
    liblzma-dev python3-venv

echo "Installing pyenv..."
# Not packaged in Debian; this is the upstream install method.
export PYENV_ROOT="$HOME/.pyenv"
if [ -d "$PYENV_ROOT" ]; then
    echo "pyenv already installed, updating."
    git -C "$PYENV_ROOT" pull --ff-only || echo "Warning: couldn't update pyenv." >&2
else
    git clone https://github.com/pyenv/pyenv.git "$PYENV_ROOT"
fi
if ! grep -qs 'pyenv init' "$HOME/.zshrc"; then
    echo "Note: add these lines to your .zshrc (dotfiles) to enable pyenv:" >&2
    echo '  export PYENV_ROOT="$HOME/.pyenv"' >&2
    echo '  [[ -d $PYENV_ROOT/bin ]] && export PATH="$PYENV_ROOT/bin:$PATH"' >&2
    echo '  eval "$(pyenv init - zsh)"' >&2
fi

echo "Installing pipenv..."
# pipenv's recommended method: its own venv in ~/.pipenv-venv.
# Re-running upgrades pipenv. Debian needs python3-venv for this.
if [ ! -x "$HOME/.pipenv-venv/bin/pip" ]; then
    python3 -m venv "$HOME/.pipenv-venv"
fi
"$HOME/.pipenv-venv/bin/pip" install --upgrade pipenv
if ! grep -qs '.pipenv-venv' "$HOME/.zshrc"; then
    echo "Note: add these lines to your .zshrc (dotfiles) to use pipenv:" >&2
    echo '  export PIPENV_IGNORE_VIRTUALENVS=1' >&2
    echo '  export PATH="$HOME/.pipenv-venv/bin:$PATH"' >&2
fi

echo "Installing rust..."
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
# rust-analyzer is the language server coc-rust-analyzer uses; rust-src lets
# it understand the standard library. rustup isn't on PATH yet in this script.
"$HOME/.cargo/bin/rustup" component add rust-analyzer rust-src

echo "Installing dust (a more readable du)..."
# Builds from source; skipped when the latest version is already installed.
"$HOME/.cargo/bin/cargo" install du-dust

echo "Installing vim dependencies..."
# On Debian, the neovim package provides the `vim` command.
vim +PluginInstall +qall || echo "Warning: vim reported errors during PluginInstall, continuing." >&2
(cd "$HOME/.vim/bundle/command-t/lua/wincent/commandt/lib" && make)
(cd "$HOME/.vim/bundle/coc.nvim" && npm ci)

echo "Installing CoC Addons..."
echo "You might need to install these manually if vim exits before waiting for the downloads to finish..."
vim -c ':CocInstall coc-rust-analyzer coc-pyright coc-json coc-tsserver coc-toml' -c 'qa!' \
    || echo "Warning: CocInstall reported errors, run it again inside vim." >&2

# --- Work machine extras (--work-apps) -------------------------------------

# Find a Firefox web app's .desktop name (= its sway app_id) by a pattern
# matching its URL (Exec line) or its name (Name line), case-insensitively.
# Prints nothing if there's no match.
find_webapp() {
    # grep finding nothing is a normal result here, not an error: without the
    # "|| true", set -euo pipefail would stop the whole script.
    local file
    file="$(grep -l -i -E "^(Exec|Name)=.*$1" "$HOME"/.local/share/applications/firefox.webapp-*.desktop 2>/dev/null | head -n 1)" || true
    [ -n "$file" ] && basename "$file" .desktop
    return 0
}

setup_work_apps() {
    local vpn_script="$HOME/.system-config/90-work-vpn"
    local vpn_name=""
    [ -f "$vpn_script" ] && vpn_name="$(sed -n 's/^VPN="\(.*\)".*/\1/p' "$vpn_script")"

    echo "Generating sway config for the work web apps..."
    local teams outlook zulip kellokortti out
    teams="$(find_webapp 'teams\.(microsoft\.com|cloud\.microsoft)')"
    outlook="$(find_webapp 'outlook\.(cloud\.microsoft|office\.com|office365\.com|live\.com)')"
    zulip="$(find_webapp 'zulip')"
    kellokortti="$(find_webapp 'kellokortti')"   # optional, goes to workspace 2

    if [ -z "$teams" ] || [ -z "$outlook" ] || [ -z "$zulip" ]; then
        echo "Warning: couldn't find all three Firefox web apps, skipping the sway config." >&2
        echo "  Teams: ${teams:-missing}  Outlook: ${outlook:-missing}  Zulip: ${zulip:-missing}" >&2
        echo "  Create them in Firefox (Add to taskbar) and re-run with --work-apps." >&2
    else
        out="$HOME/.config/sway/config.d/work-apps"
        mkdir -p "$(dirname "$out")"
        cat > "$out" <<WORKAPPS
# Work machine only: Firefox web apps on workspace 4.
# Generated by debian-setup-install.sh --work-apps; re-run it after
# recreating a web app instead of editing the IDs by hand.

set \$teams_desktop   $teams
set \$outlook_desktop $outlook
set \$zulip_desktop   $zulip

# for_window, not assign: Firefox opens the window first and only then
# switches its app_id to the web app's ID.
for_window [app_id="\$teams_desktop"]   move container to workspace \$ws4
for_window [app_id="\$outlook_desktop"] move container to workspace \$ws4
for_window [app_id="\$zulip_desktop"]   move container to workspace \$ws4

# Start the apps one after another and arrange them:
# Outlook on the left half, Teams top right, Zulip bottom right.
exec ~/.config/sway/work-apps.sh \$outlook_desktop \$teams_desktop \$zulip_desktop
WORKAPPS
        if [ -n "$kellokortti" ]; then
            cat >> "$out" <<WORKKELLO

# Kellokortti (time tracking) on workspace 2.
set \$kellokortti_desktop $kellokortti
for_window [app_id="\$kellokortti_desktop"] move container to workspace \$ws2
exec gtk-launch \$kellokortti_desktop
WORKKELLO
        else
            echo "Note: no Kellokortti web app found, leaving it out." >&2
        fi
        if [ -n "$vpn_name" ]; then
            cat >> "$out" <<WORKVPN

# Connect the VPN at login. The NetworkManager dispatcher script only runs
# when a network comes up, which has usually happened before you log in.
# Retries for up to a minute in case Wi-Fi is still connecting at login.
exec sh -c 'for i in \$(seq 30); do nmcli connection up "$vpn_name" >/dev/null 2>&1 && exit 0; sleep 2; done' 
WORKVPN
        fi
        echo "Wrote $out"
    fi

    echo "Installing VPN auto-connect script..."
    if [ ! -f "$vpn_script" ]; then
        echo "Warning: $vpn_script not found, skipping VPN auto-connect." >&2
    elif [ ! -d /etc/NetworkManager/dispatcher.d ]; then
        echo "Warning: NetworkManager isn't installed, skipping VPN auto-connect." >&2
    else
        sudo install -m 755 -o root -g root "$vpn_script" /etc/NetworkManager/dispatcher.d/90-work-vpn
        echo "Installed."

        # The VPN can only connect unattended if its username and password are
        # saved in NetworkManager. Check, and explain how if they aren't.
        local vpn_data vpn_secrets
        if ! nmcli -t -f NAME connection show | grep -qxF "$vpn_name"; then
            echo "Warning: NetworkManager has no VPN connection named \"$vpn_name\"." >&2
            echo "  Import or create it first, and check the VPN= line in $vpn_script." >&2
        else
            # Only this user may use the connection (and its saved password).
            sudo nmcli connection modify "$vpn_name" connection.permissions "user:$(id -un)"
            echo "VPN \"$vpn_name\" restricted to user $(id -un)."

            # A shared copy for everyone else (e.g. IT): visible to all users,
            # nothing saved, asks for username and password on each connect.
            local shared_name="$vpn_name (shared)"
            if nmcli -t -f NAME connection show | grep -qxF "$shared_name" \
                || sudo nmcli -t -f NAME connection show | grep -qxF "$shared_name"; then
                echo "Shared VPN profile \"$shared_name\" already exists."
            else
                sudo nmcli connection clone "$vpn_name" "$shared_name" >/dev/null
                sudo nmcli connection modify "$shared_name" \
                    connection.permissions "" \
                    +vpn.data password-flags=2 \
                    vpn.secrets ""
                # Separate step: fails harmlessly if no username was saved.
                sudo nmcli connection modify "$shared_name" -vpn.data username 2>/dev/null || true
                echo "Created shared VPN profile \"$shared_name\" (asks for credentials)."
            fi
            vpn_data="$(sudo nmcli -g vpn.data connection show "$vpn_name")"
            vpn_secrets="$(sudo nmcli -s -g vpn.secrets connection show "$vpn_name")"
            if ! printf '%s' "$vpn_data" | grep -q 'username = [^,]' \
                || ! printf '%s' "$vpn_secrets" | grep -q 'password = [^,]'; then
                echo "Warning: the VPN \"$vpn_name\" has no saved username and/or password," >&2
                echo "so it can't connect automatically yet. To save them:" >&2
                echo "  1. sudo ls /etc/NetworkManager/system-connections/   (find its file)" >&2
                echo "  2. Edit that file with sudo. Under [vpn] add:" >&2
                echo "       username=YOUR-USERNAME" >&2
                echo "       password-flags=0" >&2
                echo "     and under [vpn-secrets] (add the section if missing):" >&2
                echo "       password=YOUR-PASSWORD" >&2
                echo "  3. sudo nmcli connection reload" >&2
                echo "  4. Test: nmcli connection up \"$vpn_name\"  (should connect without asking)" >&2
            else
                echo "VPN \"$vpn_name\" has a saved username and password."
            fi
        fi
    fi
}

if [ "$WORK_APPS" -eq 1 ]; then
    setup_work_apps
fi

echo "Done. Log out and back in, then start sway from a TTY with: sway"
