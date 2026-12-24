# Copies only what the editor sets into the existing guppyconfig.json.
# The rest (touch calibration, display sleep and so on) stays from the printer.
import json, os, sys

live_path, new_path = sys.argv[1:3]
with open(live_path, encoding="utf-8") as f:
    live = json.load(f)
with open(new_path, encoding="utf-8") as f:
    new = json.load(f)

name = new["default_printer"]
target = live["printers"][name]
source = new["printers"][name]
for key in ("monitored_sensors", "fans", "leds"):
    if key in source:
        target[key] = source[key]
live["theme"] = new["theme"]
if "layout" in new:
    live["layout"] = new["layout"]
else:
    live.pop("layout", None)

tmp = live_path + ".new"
with open(tmp, "w", encoding="utf-8") as f:
    json.dump(live, f, indent=2, ensure_ascii=False)
    f.write("\n")
    f.flush()
    os.fsync(f.fileno())
os.replace(tmp, live_path)
