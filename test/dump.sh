#!/bin/sh
set -e
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
out=$tmp/screen
file=$1
[ -n "$2" ] && export RENDOWN_SETUP="$2"
export RENDOWN_DUMP="$out" TERM=xterm-256color
# Vim's stdin must stay open until it quits: an EOF reaches Vim as CTRL-D.
hold() { i=0; while [ ! -f "$out" ] && [ $i -lt 100 ]; do sleep 0.1; i=$((i+1)); done; }
# The pty's size decides the screen size, so fix it for stable snapshots.
vim="${VIMPROG:-vim} -u NONE -i NONE -N --cmd 'set rtp^=.'"
cmd="stty rows 24 cols 80; $vim -S test/dump.vim '$file'"
if script --version >/dev/null 2>&1; then
    hold | script -qec "$cmd" /dev/null >/dev/null
else
    hold | script -q /dev/null sh -c "$cmd" >/dev/null
fi
cat "$out"
rm -rf "$tmp"
