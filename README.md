# Arch installation

1. Follow instructions in arch_install_guide.md
2. Set up the dotfiles:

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

3. run `$ bash $HOME/.setup-arch/arch-setup-install.sh`

## Setup Nvidia Drivers (Optional)

```
bash $HOME/.setup-arch/setup-nvidia.sh
```

## Keeping track of configuration changes

`config` is alias for `git` with some configuration changes. Use like git.

```
$ config add <my file>
$ config commit -m "Added <my file>"
$ config push origin main
$ config add -u # Will stage the modified and deleted files
$ config commit -a # Will commit only the modified and deleted files
```
