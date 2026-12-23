#!/bin/sh
# Повертає GuppyScreen, який був до першого запуску install.sh
G=/usr/data/guppyscreen
B=/usr/data/guppy-backup
[ -f "$B/guppyscreen" ] && [ -f "$B/guppyconfig.json" ] || { echo "Копії в $B немає."; exit 1; }
/etc/init.d/S99guppyscreen stop; sleep 2
cp -p "$B/guppyscreen" "$G/guppyscreen.new" && mv "$G/guppyscreen.new" "$G/guppyscreen"
cp -p "$B/guppyconfig.json" "$G/guppyconfig.json"
cp -p "$B"/themes/*.json "$G/themes/"
sync
/etc/init.d/S99guppyscreen start >/dev/null 2>&1
echo "Оригінал повернено."
