#!/bin/sh
# Restores the GuppyScreen that was there before the first run of install.sh
G=/usr/data/guppyscreen
B=/usr/data/guppy-backup
# English unless GF_LANG=uk
export GF_LANG
say() { if [ "$GF_LANG" = uk ]; then echo "$1"; else echo "$2"; fi; }
[ -f "$B/guppyscreen" ] && [ -f "$B/guppyconfig.json" ] || { say "Копії в $B немає." "There is no backup in $B."; exit 1; }
/etc/init.d/S99guppyscreen stop; sleep 2
cp -p "$B/guppyscreen" "$G/guppyscreen.new" && mv "$G/guppyscreen.new" "$G/guppyscreen"
cp -p "$B/guppyconfig.json" "$G/guppyconfig.json"
cp -p "$B"/themes/*.json "$G/themes/"
sync
/etc/init.d/S99guppyscreen start >/dev/null 2>&1
say "Оригінал повернено." "The original is back."
