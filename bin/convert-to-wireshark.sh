#!/usr/bin/env bash
# Convert flow id to wireshark filter
xclip -out | convert-to-wireshark.py | xclip -selection clipboard
