#!/bin/sh
# Встановлює GuppyScreen із підтримкою layout і додаткових кольорів.
# Запуск на принтері: sh install.sh
G=/usr/data/guppyscreen
B=/usr/data/guppy-backup
# Друге повідомлення англійською, коли GF_LANG=en
export GF_LANG
say() { if [ "$GF_LANG" = en ]; then echo "$2"; else echo "$1"; fi; }
I=/etc/init.d/S99guppyscreen
cd "$(dirname "$0")" || exit 1

[ -f "$G/guppyscreen" ] && [ -f "$G/guppyconfig.json" ] && [ -f "$I" ] || { say "Не знайдено GuppyScreen у $G. Нічого не змінено." "GuppyScreen was not found in $G. Nothing was changed."; exit 1; }
[ "$(uname -m)" = "mips" ] || { say "Це не MIPS-принтер. Нічого не змінено." "This is not a MIPS printer. Nothing was changed."; exit 1; }
if [ -f guppyscreen ]; then
  res=$(cat /sys/class/graphics/fb0/virtual_size 2>/dev/null)
  x=${res%,*}; y=${res#*,}
  { [ "$x" -lt 800 ] && [ "$y" -lt 800 ]; } 2>/dev/null || { say "Екран $res: ця збірка лише для малих екранів. Нічого не змінено." "Screen $res: this build is only for small screens. Nothing was changed."; exit 1; }
fi
# curl на цій прошивці урізаний, тому питаємо Moonraker через python3
state=$(python3 - 2>/dev/null <<'PY'
import json, urllib.request
r = urllib.request.urlopen("http://127.0.0.1:7125/printer/objects/query?print_stats", timeout=5)
print(json.load(r)["result"]["status"]["print_stats"]["state"])
PY
)
case "$state" in
  printing|paused) say "Йде друк. Запустіть після його завершення." "A print is running. Try again when it is done."; exit 1 ;;
esac

# Перший запуск зберігає оригінал; наступні його не перезаписують.
if [ ! -f "$B/guppyscreen" ]; then
  mkdir -p "$B" && cp -p "$G/guppyconfig.json" "$B/" && cp -rp "$G/themes" "$B/" \
    && cp -p "$G/guppyscreen" "$B/guppyscreen.tmp" && mv "$B/guppyscreen.tmp" "$B/guppyscreen" \
    || { say "Не вдалося зробити копію. Нічого не змінено." "Could not make a backup. Nothing was changed."; exit 1; }
fi

$I stop; sleep 2
ok=1
if [ -f guppyscreen ]; then
  { cp guppyscreen "$G/guppyscreen.new" && chmod 755 "$G/guppyscreen.new" && mv "$G/guppyscreen.new" "$G/guppyscreen"; } || ok=0
fi
for f in themes/*.json; do [ -f "$f" ] && { cp "$f" "$G/themes/" || ok=0; }; done
if [ -f guppyconfig.json ]; then
  if python3 merge.py "$G/guppyconfig.json" guppyconfig.json 2>/dev/null; then
    say "Налаштування принтера збережено, змінено лише вигляд." "Printer settings kept, only the look was changed."
  else
    rm -f "$G/guppyconfig.json.new"
    cp guppyconfig.json "$G/guppyconfig.json" || ok=0
  fi
fi
sync
say "Запускаю GuppyScreen, зачекайте 8 секунд..." "Starting GuppyScreen, wait 8 seconds..."
$I start >/dev/null 2>&1; sleep 8

if [ $ok = 1 ] && pidof guppyscreen >/dev/null; then
  say "Готово. Якщо екран виглядає не так: sh rollback.sh" "Done. If the screen looks wrong: sh rollback.sh"
else
  say "GuppyScreen не запустився, повертаю оригінал." "GuppyScreen did not start, restoring the original."; sh ./rollback.sh; exit 1
fi
