#!/usr/bin/env bash
# Make a personal copy of Kodi's Estuary skin, "Estuary PaperColor", with the
# PaperColor colour theme from ~/.config_templates/kodi-papercolor.xml.
# A copy rather than editing Estuary itself, because Kodi updates replace the
# system's Estuary (and editing it needs root). Re-run after a Kodi update
# to pick up the new Estuary, or after changing the colours.
# Then in Kodi: Settings > Interface > Skin > Skin: Estuary PaperColor,
# and Colours: PaperColor. Restart Kodi first if the skin isn't listed.
# Location: ~/bin/kodi-papercolor.sh
set -euo pipefail

src=""
for dir in /usr/share/kodi/addons/skin.estuary /usr/lib/kodi/addons/skin.estuary; do
    [ -f "$dir/addon.xml" ] && src="$dir" && break
done
if [ -z "$src" ]; then
    echo "Kodi's Estuary skin wasn't found. Is Kodi installed?" >&2
    exit 1
fi

colors="$HOME/.config_templates/kodi-papercolor.xml"
dst="$HOME/.kodi/addons/skin.estuary.papercolor"

rm -rf "$dst"
mkdir -p "$(dirname "$dst")"
cp -r "$src" "$dst"
# A new add-on id and name, so Kodi treats it as a skin of its own.
sed -i -e 's/id="skin\.estuary"/id="skin.estuary.papercolor"/' \
       -e 's/name="Estuary"/name="Estuary PaperColor"/' "$dst/addon.xml"
cp "$colors" "$dst/colors/PaperColor.xml"

echo "Installed Estuary PaperColor in $dst"
echo "In Kodi: Settings > Interface > Skin > Skin: Estuary PaperColor, Colours: PaperColor."
