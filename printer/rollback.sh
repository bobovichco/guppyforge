#!/bin/sh
# Повертає GuppyScreen, який був до першого запуску install.sh
G=/usr/data/guppyscreen
B=/usr/data/guppy-backup
# Друге повідомлення англійською, коли GF_LANG=en
export GF_LANG
say() { if [ "$GF_LANG" = en ]; then echo "$2"; else echo "$1"; fi; }
[ -f "$B/guppyscreen" ] && [ -f "$B/guppyconfig.json" ] || { say "Копії в $B немає." "There is no backup in $B."; exit 1; }
/etc/init.d/S99guppyscreen stop; sleep 2
cp -p "$B/guppyscreen" "$G/guppyscreen.new" && mv "$G/guppyscreen.new" "$G/guppyscreen"
cp -p "$B/guppyconfig.json" "$G/guppyconfig.json"
cp -p "$B"/themes/*.json "$G/themes/"
sync
/etc/init.d/S99guppyscreen start >/dev/null 2>&1
say "Оригінал повернено." "The original is back."
