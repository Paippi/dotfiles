#!/usr/bin/env bash
# Show the terminal's colours: the 16-colour palette, sample ls output and
# typical red/green/yellow/blue messages.
#
# Usage:
#   colortest.sh                       uses ~/.dircolors for the ls sample
#   colortest.sh path/to/dircolors     tries another dircolors file
#
# To try a different foot palette without changing your config:
#   foot -c ~/foot-test.ini colortest.sh
#
# Location: anywhere on your PATH, e.g. ~/.local/bin/colortest.sh

dircolors_file="${1:-$HOME/.dircolors}"
if [ -f "$dircolors_file" ]; then
    eval "$(dircolors -b "$dircolors_file")"
else
    eval "$(dircolors -b)"
fi

# Sample files, made fresh each time in a temporary folder.
demo="$(mktemp -d)"
trap 'rm -r -- "$demo"' EXIT
(
    cd "$demo" || exit 1
    mkdir projects pictures
    touch notes.md report.pdf backup.tar.gz photo.jpg screen.mp4 song.flac \
          config.yaml main.py old.bak
    printf '#!/bin/sh\n' > build.sh && chmod +x build.sh
    ln -s projects link-to-projects
    ln -s gone broken-link
)

printf '\n'
ls -l --color=always "$demo" | tail -n +2 \
    | awk '{print "  " $1 "  " substr($0, index($0, $9))}'

printf '\n  normal: '
for i in 0 1 2 3 4 5 6 7; do printf '\033[48;5;%sm  %-2s \033[0m' "$i" "$i"; done
printf '\n  bright: '
for i in 8 9 10 11 12 13 14 15; do printf '\033[48;5;%sm  %-2s \033[0m' "$i" "$i"; done

printf '\n\n'
printf '  \033[31m- removed line\033[0m\n'
printf '  \033[32m+ added line\033[0m\n'
printf '  \033[1;31merror:\033[0m something failed\n'
printf '  \033[33mwarning:\033[0m check this\n'
printf '  \033[34minfo:\033[0m all good\n\n'
