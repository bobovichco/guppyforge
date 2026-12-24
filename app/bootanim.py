# Boot animation. Sent to the printer after bootlogo.py, whose helpers it uses.
# Creality's own player shows the frames on a layer above GuppyScreen; only its settings file and two new folders change.
import glob, shutil, struct, time

ADIR, AKEEP = R + '/etc/boot-display', R + '/usr/data/guppy-anim'
ACONF, AINIT = ADIR + '/boot-display.conf', R + '/etc/init.d/S12guppy_anim'
AFRAME = 11000                                    # sizes up to this were shown by the printer's decoder
ASTART = r"""#!/bin/sh
# Boot animation (GuppyForge): from the start of Linux until GuppyScreen is up and Klipper is ready.
# boot_display draws on its own layer, stops on /tmp/load_done and by itself after 150 s.
case "$1" in
  start)
    (
      rmdir /tmp/load_done
      n=0
      while [ ! -e /dev/fb1 ] || [ ! -e /dev/video1 ]; do
        n=$((n+1)); [ $n -gt 100 ] && exit 0
        sleep 0.1
      done
      boot_display display &
      n=0
      while ! pidof guppyscreen; do
        n=$((n+1)); [ $n -gt 90 ] && break
        sleep 1
      done
      sleep 3
      # until Klipper is ready; an error is shown at once, key298 gets 20 s to be cleared; 60 s at most
      python3 - <<'PY'
import json, time, urllib.request
end = time.time() + 60; key = 0
while time.time() < end:
    try: r = json.load(urllib.request.urlopen('http://127.0.0.1:7125/printer/info', timeout=3))['result']
    except Exception: r = {}
    s = r.get('state', '')
    if s == 'ready': break
    if s in ('error', 'shutdown'):
        key += 1
        if 'config as it is shutdown' not in r.get('state_message', '') or key > 20: break
    time.sleep(1)
PY
      boot_display shutdown
      sleep 2
      killall boot_display
      rmdir /tmp/load_done
    ) </dev/null >/dev/null 2>&1 &
    ;;
  stop) boot_display shutdown; sleep 1; rmdir /tmp/load_done 2>/dev/null ;;
  *) echo "Usage: $0 {start|stop}"; exit 1 ;;
esac
exit 0
"""
AOFF = r"""#!/bin/sh
# Turns the boot animation off and puts everything back
D=/etc/boot-display
rm -f /etc/init.d/S12guppy_anim
[ -f $D/boot-display.conf.bak ] && mv $D/boot-display.conf.bak $D/boot-display.conf
rm -rf $D/guppy0 $D/guppy1
sync
"""

def anim_off():
    if os.path.exists(AINIT): os.remove(AINIT)
    if os.path.exists(ACONF + '.bak'): os.replace(ACONF + '.bak', ACONF)
    for d in glob.glob(ADIR + '/guppy[01]*'): shutil.rmtree(d)
    os.sync()

def quiet(*a):
    try: return subprocess.run(a, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode
    except OSError: return 127

def ready():
    try: os.rmdir(R + '/tmp/load_done')
    except OSError: pass

def anim(cmd, reboot, n0, n1, fps, data, sum_):
    if printing(): stop('Йде друк. Запустіть після його завершення.', 'A print is running. Try again when it is done.')
    if cmd == 'remove':
        was = os.path.exists(AINIT); anim_off()
        if was: say('Анімацію вимкнено, рідні файли на місці.', 'The animation is off, the original files are back.')
        else: say('Анімації й не було.', 'There was no animation.')
        if reboot: restart()
        return
    d = base64.b64decode(data)
    if md5(d) != sum_: stop('Кадри дійшли пошкодженими. Нічого не змінено, повторіть.', 'The frames arrived damaged. Nothing was changed, try again.')
    fr, p = [], 0
    while p + 4 <= len(d):
        n = struct.unpack_from('<I', d, p)[0]; fr.append(d[p + 4:p + 4 + n]); p += 4 + n
    if p != len(d) or len(fr) != n0 + n1 or not (0 <= n0 <= 100 and 2 <= n1 <= 200 and 5 <= fps <= 30): stop('Кадри мають непідхожий формат.', 'The frames have an unsuitable format.')
    for j in fr: check_jpeg(j, AFRAME)
    try: old = read(ACONF + '.bak' if os.path.exists(ACONF + '.bak') else ACONF).decode()
    except OSError: old = ''
    if 'width: 480\nheight: 272\n' not in old or not shutil.which('boot_display') or not os.path.exists(R + '/dev/fb1') or not os.path.exists(R + '/dev/video1'):
        stop('На цьому принтері немає підхожої програми анімації. Нічого не змінено.', 'This printer has no suitable animation player. Nothing was changed.')
    v = os.statvfs(ADIR)
    if v.f_bavail * v.f_frsize < len(d) * 2 + (8 << 20): stop('На принтері замало місця.', 'The printer is short of space.')

    if not os.path.exists(ACONF + '.bak'): write_file(ACONF + '.bak', read(ACONF))
    parts = [('guppy0', fr[:n0]), ('guppy1', fr[n0:])] if n0 else [('guppy1', fr)]
    try:
        for g in glob.glob(ADIR + '/guppy[01]*'): shutil.rmtree(g)
        n = 0
        for name, l in parts:
            os.mkdir(ADIR + '/' + name)
            for j in l:
                with open('%s/%s/pic_%03d.jpg' % (ADIR, name, n), 'wb') as f: f.write(j)
                n += 1
        write_file(ACONF, ('width: 480\nheight: 272\nfps: %d\nparts: %d\n' % (fps, len(parts)) + ''.join('{ %s }\n' % x for x, _ in parts)).encode())
        show = min(12, max(5, (n0 + n1) / fps + 2))
        say('Показую анімацію %d секунд, дивіться на екран принтера...' % show, 'Showing the animation for %d seconds, look at the printer screen...' % show)
        quiet('killall', 'boot_display'); ready()
        with open(R + '/tmp/gfanim.log', 'wb') as log:
            pl = subprocess.Popen(['boot_display', 'display'], stdin=subprocess.DEVNULL, stdout=log, stderr=log)
            time.sleep(0 if R else show); quiet('boot_display', 'shutdown'); time.sleep(0 if R else 2)
            quiet('killall', 'boot_display'); pl.wait(10)
        ready()
        t = read(R + '/tmp/gfanim.log').decode('latin1').lower()
        if 'fail' in t or 'scandir' in t: stop('Програма анімації повідомила про помилку: ' + t.strip()[:200], 'The player reported an error: ' + t.strip()[:200])
        os.makedirs(AKEEP, exist_ok=True); write_file(AKEEP + '/off.sh', AOFF.encode())
        write_file(AINIT, ASTART.encode()); os.chmod(AINIT, 0o755); os.sync()
    except BaseException:
        anim_off(); say('Повернуто як було.', 'Everything is back as it was.'); raise
    say('Готово. Кадрів: %d. Анімація з’явиться під час наступного запуску.' % len(fr), 'Done. Frames: %d. The animation will appear at the next start.' % len(fr))
    if reboot: restart()

def both(reboot, jpg, jsum, n0, n1, fps, data, sum_):
    """the animation and both logos in one go; the logo is checked first, so that a bad one stops everything"""
    j = base64.b64decode(jpg)
    if md5(j) != jsum: stop('Картинка дійшла пошкодженою. Нічого не змінено, повторіть.', 'The picture arrived damaged. Nothing was changed, try again.')
    check_jpeg(j); look()
    if not os.path.isfile(FILE): stop('Не знайдено %s. Нічого не змінено.' % FILE, '%s was not found. Nothing was changed.' % FILE)
    anim('install', False, n0, n1, fps, data, sum_)
    try: work('install', jpg, jsum, False)
    except BaseException:
        say('Анімацію встановлено, а лого ні:', 'The animation is installed, the logo is not:'); raise
    if reboot: restart()

def bmain(lang='en', *a):
    guard(lang, both, *a)

def amain(cmd, lang='en', reboot=False, n0=0, n1=0, fps=0, data='', sum_=''):
    guard(lang, anim, cmd, reboot, n0, n1, fps, data, sum_)
