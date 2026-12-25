#!/bin/sh
# Small fixes that need no printer restart. GuppyForge sends this script over ssh: sh -s camera|screen en|uk
R=${GF_ROOT:-}
say() { if [ "$LNG" = uk ]; then echo "$1"; else echo "$2"; fi; }
KIND=$1; LNG=$2
usb=$R/sys/bus/usb/devices

# USB interface class 0e is video
camera_seen() { grep -qi '^0e' $usb/*/bInterfaceClass 2>/dev/null; }

reset_hubs() {
  for h in $usb/[0-9]-[0-9]; do
    [ "$(cat "$h/bDeviceClass" 2>/dev/null)" = 09 ] || continue
    for d in "$h".[0-9]; do
      [ -e "$d" ] && { say "До USB підключено щось іще, тому перепідключати порт не буду." "Something else is on USB, so the port is not reset."; return; }
    done
    say "Перепідключаю USB..." "Resetting USB..."
    echo 0 > "$h/authorized"; sleep 2; echo 1 > "$h/authorized"
  done
  for i in 1 2 3 4 5 6 7 8 9 10; do camera_seen && return; sleep 1; done
}

case "$KIND" in
camera)
  s=$R/etc/init.d/S50usb_camera
  [ -f "$s" ] || { say "Не знайдено $s: трансляцію камери на принтері не налаштовано." "$s was not found: camera streaming is not set up on the printer."; exit 1; }
  camera_seen || reset_hubs
  camera_seen || { say "Принтер не бачить камери на USB. Витягніть її, вставте знову й повторіть." "The printer does not see a camera on USB. Unplug it, plug it in and try again."; exit 1; }
  say "Камеру знайдено, перезапускаю трансляцію..." "The camera is there, restarting the stream..."
  "$s" restart </dev/null >/dev/null 2>&1
  sleep 3
  pidof mjpg_streamer >/dev/null || { say "Трансляція не запустилася." "The stream did not start."; exit 1; }
  say "Готово. Оновіть сторінку з відео." "Done. Refresh the page with the video." ;;
screen)
  s=$R/etc/init.d/S99guppyscreen
  [ -f "$s" ] || { say "Не знайдено $s." "$s was not found."; exit 1; }
  say "Перезапускаю екран..." "Restarting the screen..."
  "$s" stop </dev/null >/dev/null 2>&1; sleep 2
  "$s" start </dev/null >/dev/null 2>&1; sleep 5
  pidof guppyscreen >/dev/null || { say "GuppyScreen не запустився." "GuppyScreen did not start."; exit 1; }
  say "Готово." "Done." ;;
*) exit 2 ;;
esac
