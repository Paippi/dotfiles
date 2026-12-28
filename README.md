# Dotfiles

Sway desktop setup for Arch and Debian: sway, foot, fuzzel, i3blocks, Neovim
and zsh, with PaperColor colours. The same dotfiles are used on both systems.

![Desktop: foot and Neovim side by side with the fuzzel launcher open](pictures/readme/screenshot.png)

## 1. Set up the dotfiles

Do this first on either system:

```
$ bash <(curl -fsSL https://raw.githubusercontent.com/Paippi/dotfiles/refs/heads/main/.setup-arch/setup-dotfiles.sh)
```

If `$HOME/.dotcfg` already exists, the script asks whether to replace it.
To replace it without asking, add `-f` (or `--force`):

```
$ bash <(curl -fsSL https://raw.githubusercontent.com/Paippi/dotfiles/refs/heads/main/.setup-arch/setup-dotfiles.sh) -f
```

The old repo is moved to `$HOME/.dotcfg.old.<timestamp>`, and any existing
files that would be overwritten are moved to `$HOME/.config-backup`.

> The script is run with process substitution (`bash <(...)`) rather than
> `curl ... | bash` so that it can still read your answers from the
> keyboard (the replace prompt and the SSH key passphrase).

## 2a. Arch

1. Follow the instructions in `.setup-arch/arch-install-guide.md`
2. Run `$ bash $HOME/.setup-arch/arch-setup-install.sh`

### Nvidia drivers (optional)

```
$ bash $HOME/.setup-arch/setup-nvidia.sh
```

## 2b. Debian

Requires `sudo` for your user and the `non-free-firmware` section enabled in
the apt sources (for audio firmware).

```
$ $HOME/.setup-deb/deb-setup-install.sh [--backports-kernel] [--work-apps]
```

- `--backports-kernel` installs the newer kernel and audio firmware from
  Debian backports. Needed e.g. for ThinkPad P16 Gen 3 speakers and mics.
- `--work-apps` sets up the work machine extras (see below).

The script is safe to re-run. With LightDM, pick the Sway session at the login
screen, or set `user-session=sway` under `[Seat:*]` in `/etc/lightdm/lightdm.conf`.

### Work machine (`--work-apps`)

1. Run the script once without the flag.
2. Set up Firefox (see [3. Firefox](#3-firefox)), then add Teams, Outlook,
   Zulip and (optionally) Kellokortti as web apps ("Add to taskbar").
3. Save the VPN username and password in NetworkManager, so it can connect
   unattended: in `/etc/NetworkManager/system-connections/<VPN>.nmconnection`
   add `username=` and `password-flags=0` under `[vpn]`, and `password=` under
   `[vpn-secrets]`, then `sudo nmcli connection reload`.
4. Run the script again with `--work-apps`. It:
   - writes `~/.config/sway/config.d/work-apps`: Outlook, Teams and Zulip on
     workspace 4 (Outlook left, Teams top right, Zulip bottom right),
     Kellokortti on workspace 2, and the VPN connecting at login
   - installs `.system-config/90-work-vpn`, which reconnects the VPN whenever
     the network comes up, only while its owner is logged in
   - restricts the VPN connection to you and creates a shared copy,
     "`<VPN> (shared)`", that asks for credentials (e.g. for IT)

Re-run with `--work-apps` after recreating a web app, since the IDs change.

## 3. Firefox

These settings live in the Firefox profile, so set them by hand on each new
machine. Open `about:config` and set:

| Setting | Value | Why |
|---|---|---|
| `browser.tabs.inTitlebar` | `0` | No minimise/maximise/close buttons; sway draws the window frame. Same as ticking **Title Bar** in Customize Toolbar. |
| `browser.fullscreen.autohide` | `false` | Keep the toolbar visible in full screen. |
| `browser.taskbarTabs.enabled` | `true` | Web apps ("Add to taskbar"), used on the work machine. |
| `toolkit.legacyUserProfileCustomizations.stylesheets` | `true` | Lets Firefox read `userChrome.css` (below). |

Then hide the remaining window buttons (shown in full screen) and the tabs'
close buttons. In `about:support`, open the **Profile Directory** and create
`chrome/userChrome.css` in it:

```css
/* No minimise/restore/close buttons, also in full screen; sway handles windows. */
#window-controls,
.titlebar-buttonbox-container { display: none !important; }

/* No close button on tabs (middle-click or Ctrl+W closes them). */
.tab-close-button.close-icon { display: none; }
```

Restart Firefox afterwards, including any web apps. Policies set by IT, such
as CA certificates, come from `policies.json` and aren't affected.

## Sway keybindings

![Demo: opening windows, the launcher and switching layouts](pictures/readme/demo.gif)

Mostly i3's defaults. The additions and changes:

| Keys | Action |
|---|---|
| `$mod+Return` | terminal (foot) |
| `$mod+Shift+Return` | ranger |
| `$mod+d` | launcher (fuzzel) |
| `$mod+Shift+e` | power menu: lock, logout, suspend, reboot, power off |
| `$mod+Shift+x` | lock screen |
| `$mod+Shift+s` | screenshot of an area to the clipboard |
| `$mod+Shift+r` | start/stop screen recording (saved in `~/videos`) |
| `$mod+Shift+w` | turn the selected flow id into a Wireshark filter on the clipboard |
| `$mod+n` | undo an accidental split (`$mod+y` / `$mod+u`) |
| `$mod+p` | Python calculator scratchpad |
| `$mod+o` | ping scratchpad |

## Monitors

Monitor layouts are in `~/.config/kanshi/config`, not in the sway config.
kanshi applies the profile that matches the connected monitors whenever one is
plugged in or out, and re-reads its config when sway reloads (`$mod+Shift+c`).
A profile only applies when exactly its monitors are connected, so profiles
for other machines do no harm.

```
profile work {
    output eDP-1 enable mode 1920x1200 position 0,0
    output "Make Model Serial" enable mode 2560x1440 position 1920,0
}
```

- Name external monitors by make, model and serial (as shown by
  `swaymsg -t get_outputs`) rather than `DP-*`, which can change between docks.
- Positions are in logical pixels: a monitor's width divided by its `scale`.
  When scaling a monitor, move the ones to its right, or the cursor can't
  cross the gap. E.g. with `scale 1.25`, a 1920 wide screen is 1536 wide.
- Don't put `output` lines in the sway config; they'd override kanshi's on
  reload.

## Machine-specific settings

Anything in `~/.config/sway/config.d/` is read at the end of the sway config
and is ignored by git. Use it for settings that only fit one machine, such as
work-only apps (`work-apps`, written by `--work-apps`) or which monitor each
workspace opens on, e.g. `~/.config/sway/config.d/workspaces`:

```
set $mon_middle "Make Model Serial"
workspace $ws1 output $mon_middle eDP-1
workspace $ws2 output eDP-1
```

A workspace opens on the first listed monitor that's connected, and moves back
to it when that monitor is plugged in again.

## Colours

The terminal palette in `.config/foot/palette.ini` is PaperColor dark, in the
theme's own slot order except that slots 9 and 13 are swapped, so bright red
is pink. The window border, cursor and fuzzel border use `#558b2e`.

`colortest.sh` (in `bin/`) shows the palette, sample `ls` colours and
red/green/yellow/blue messages. To try a palette without changing the config:

```
$ foot -c ~/foot-test.ini --hold colortest.sh
```

**Kodi:** run `~/bin/kodi-papercolor.sh`, enable "Estuary PaperColor" in
Add-ons → My add-ons → Look and feel → Skin, then pick it under
Settings → Interface → Skin, and choose Colours: PaperColor.

## Keeping track of configuration changes

`config` is a `git` wrapper for this repo (the work tree is `$HOME`). Use it
like git.

```
$ config add <my file>
$ config commit -m "Added <my file>"
$ config push origin main
$ config add -u # Will stage the modified and deleted files
$ config commit -a # Will commit only the modified and deleted files
```

Untracked files are hidden from `config status`, so add new files by their
full path rather than whole folders like `config add .config`.
