#!/usr/bin/env bash
# Arch setup: sway desktop, fonts, shell and editor tooling.
# Kept in step with debian-setup-install.sh so both machines end up the same.
set -euo pipefail

if [ "$(id -u)" -eq 0 ]; then
    echo "Error: run this as your normal user, not root (it uses sudo where needed)." >&2
    exit 1
fi

sudo systemctl enable --now dhcpcd

echo "Enable mirrors"
sudo chown root:root "$HOME/.system-config/pacman.conf"
sudo chmod 0644 "$HOME/.system-config/pacman.conf"
sudo ln -sf "$HOME/.system-config/pacman.conf" /etc/pacman.conf

echo "Disable pc speaker + beep"
sudo chown root:root "$HOME/.system-config/no-beep.conf"
sudo chmod 0644 "$HOME/.system-config/no-beep.conf"
sudo ln -sf "$HOME/.system-config/no-beep.conf" /etc/modprobe.d/no-beep.conf

echo "Downloading basic programs..."
# PipeWire replaces PulseAudio. pacman --noconfirm refuses to swap conflicting
# packages, so remove PulseAudio first on machines that still have it.
if pacman -Q pulseaudio >/dev/null 2>&1; then
    sudo pacman --noconfirm -Rdd pulseaudio $(pacman -Qq pulseaudio-alsa pulseaudio-bluetooth 2>/dev/null || true)
fi
sudo pacman --noconfirm --needed -Syu \
    sway swaybg swayidle swaylock xorg-xwayland waybar fuzzel foot wl-clipboard \
    xdg-desktop-portal-wlr i3blocks grim slurp playerctl brightnessctl gettext   \
    gsettings-desktop-schemas dconf                                              \
    wf-recorder ffmpeg mako libnotify                                            \
    swayimg xdg-utils kanshi                                                     \
    base base-devel htop unzip neovim git curl wget rsync ranger                 \
    alsa-utils pipewire pipewire-pulse pipewire-alsa wireplumber pavucontrol     \
    sof-firmware alsa-ucm-conf linux-firmware                                    \
    firefox flatpak                                                              \
    ttf-bitstream-vera ttf-font-awesome ttf-sourcecodepro-nerd inter-font        \
    powerline powerline-fonts                                                    \
    python pyenv openssl zlib xz tk                                              \
    ctags nodejs npm sysstat iw acpi iwd dhcpcd openssh systemd-resolvconf       \
    imagemagick zsh util-linux linux-headers dkms mpv vlc vlc-plugins-all        \
    qt5ct qt6ct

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

# Basic networking setup. Systemd-networkd is required for systemd-resolved, which will
# manage dns settings... This isn't absolutely required, but services like VPN might not
# work without it. iwd handles Wi-Fi.
sudo systemctl enable --now systemd-networkd
sudo systemctl enable --now systemd-resolved
sudo systemctl enable --now iwd

# Enable periodic TRIM for SSDs for performance improvements.
sudo systemctl enable --now fstrim.timer

echo "Setting up yay"
# Install 3rdparty libraries here that cannot be installed using package manager.
if command -v yay >/dev/null 2>&1; then
    echo "yay already installed, skipping."
else
    mkdir -p "$HOME/3rdparty"
    rm -rf "$HOME/3rdparty/yay"
    git clone https://aur.archlinux.org/yay.git "$HOME/3rdparty/yay"
    (cd "$HOME/3rdparty/yay" && makepkg -si --noconfirm)
fi

echo "Installing Spotify and Telegram from Flathub..."
# Same as on Debian, so the sway config's `flatpak run ...` lines work on both.
sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
sudo flatpak install -y --noninteractive flathub com.spotify.Client org.telegram.desktop

echo "Setup i3blocks..."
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

echo "Install oh-my-zsh..."
if [ -d "$HOME/.oh-my-zsh" ]; then
    echo "oh-my-zsh already installed, skipping."
else
    # KEEP_ZSHRC keeps the .zshrc from your dotfiles; RUNZSH=no stops the
    # installer from opening a zsh shell and pausing this script.
    # CHSH=no: the shell is changed below.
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
    sudo chsh -s "$zsh_path" "$user"
else
    echo "Warning: $user is not a local account, so the login shell can't be" >&2
    echo "changed here. Set shell=zsh in ~/.config/foot/foot.ini instead." >&2
fi

echo "Installing vim plugin manager Vundle..."
if [ -d "$HOME/.vim/bundle/Vundle.vim" ]; then
    echo "Vundle already installed, skipping."
else
    mkdir -p "$HOME/.vim/bundle"
    git clone https://github.com/VundleVim/Vundle.vim.git "$HOME/.vim/bundle/Vundle.vim"
fi

echo "Installing pipenv..."
# pipenv's recommended method: its own venv in ~/.pipenv-venv.
# pyenv comes from pacman above; pipenv uses it to build Python versions.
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

echo "Creating swap file, this is not necessary if using swap partition"
if [ -e /swapfile ]; then
    echo "/swapfile already exists, skipping."
else
    sudo mkswap -U clear --size 4G --file /swapfile
    sudo swapon /swapfile
fi
if ! grep -q '^/swapfile ' /etc/fstab; then
    echo '/swapfile none swap defaults 0 0' | sudo tee -a /etc/fstab >/dev/null
fi

echo "Setup automatic time sync..."
sudo systemctl enable --now systemd-timesyncd.service

echo "Configuring locales..."
# locale-gen only builds the locales uncommented in /etc/locale.gen.
sudo sed -i 's/^#\s*\(en_US.UTF-8 UTF-8\)/\1/' /etc/locale.gen
sudo locale-gen
sudo localectl set-locale LANG=en_US.UTF-8
sudo localectl set-keymap fi
# The sway layout is set in ~/.config/sway/config; this covers X11 apps' defaults.
sudo localectl set-x11-keymap fi

echo "Installing vim dependencies..."
vim +PluginInstall +qall || echo "Warning: vim reported errors during PluginInstall, continuing." >&2
(cd "$HOME/.vim/bundle/command-t/lua/wincent/commandt/lib" && make)
(cd "$HOME/.vim/bundle/coc.nvim" && npm ci)

echo "Installing CoC Addons..."
echo "You might need to install these manually if vim exits before waiting for the downloads to finish..."
vim -c ':CocInstall coc-rust-analyzer coc-pyright coc-json coc-tsserver coc-toml' -c 'qa!' \
    || echo "Warning: CocInstall reported errors, run it again inside vim." >&2

echo "Install CPU hardware bug and security fixes"
echo "Depending on your CPU either install amd-ucode or intel-ucode"

echo "If using windows dualboot you might want to set RTC to use local time."
echo "$ timedatectl set-local-rtc 1"

echo "Pointing /etc/resolv.conf at systemd-resolved..."
# DNS servers then come from DHCP (via dhcpcd) through systemd-resolved.
sudo ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf

echo "Done."
