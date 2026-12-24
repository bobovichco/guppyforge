# Runs on the printer (sent over ssh by app/logo.ps1): changes both boot logos, or puts the originals back.
#   1) the picture inside the boot logo program: partition rtos (mmcblk0p3) or rtos2 (mmcblk0p4), before Linux
#   2) the file S11jpeg_display_shell shows while Linux starts
# Only the bytes of the picture are ever written. Everything is checked before the first write.
import atexit, base64, fcntl, hashlib, io, json, os, subprocess, sys, urllib.request

atexit.register(lambda: os._exit(3))              # main() never ran: the script arrived cut short
R = os.environ.get('GF_ROOT', '')                 # tests run on a copy of the files
OFF, SPACE, SIZE = 0x5c3e8, 10899, 4194304        # place of the 480x272 picture in the F003 image
LOGO_MD5 = 'f7abc3c6e58658895e4e6711ef59217c'       # the original picture
REST_MD5 = '4a93563825259392d119e84781669958'       # the partition with that place zeroed
FILE = R + '/etc/logo/creality_portrait_rot270_480x272.jpg'
KEEP = R + '/usr/data/guppyforge-logo'
PART = {'A': R + '/dev/mmcblk0p3', 'B': R + '/dev/mmcblk0p4'}
LANG = 'en'

def say(uk, en): print(uk if LANG == 'uk' else en, flush=True)
class Stop(Exception): pass
def stop(uk, en): raise Stop(uk if LANG == 'uk' else en)
def md5(b): return hashlib.md5(b).hexdigest()
def read(p):
    with open(p, 'rb') as f: return f.read()

def flush():
    os.sync()
    try:
        with open('/proc/sys/vm/drop_caches', 'w') as f: f.write('3')
    except OSError: pass

def read_disk(p):
    """what is really on the eMMC, not in the cache"""
    flush()
    with open(p, 'rb') as f:
        for n in 0x20001261, 0x1261:              # BLKFLSBUF, numbered differently on MIPS
            try: fcntl.ioctl(f, n); break
            except OSError: pass
        return f.read(SIZE + 1)

def write_place(p, data):
    fd = os.open(p, os.O_WRONLY)
    try:
        done = 0
        while done < len(data): done += os.pwrite(fd, data[done:], OFF + done)
        os.fsync(fd)
    finally: os.close(fd)

def write_file(p, data):
    with open(p + '.new', 'wb') as f:
        f.write(data); f.flush(); os.fsync(f.fileno())
    os.chmod(p + '.new', 0o644); os.replace(p + '.new', p); os.sync()

def check_jpeg(j, top=SPACE):
    """the same kind of JPEG as the original: baseline, 480x272, YCbCr 4:2:0 or 4:4:4, 8 bit"""
    bad = lambda: stop('Картинка має непідхожий формат.', 'The picture has an unsuitable format.')
    if not 500 < len(j) <= top or j[:2] != b'\xff\xd8' or j[-2:] != b'\xff\xd9': bad()
    p, seen = 2, set()
    while True:
        if p + 4 > len(j) or j[p] != 0xff: bad()
        m, n = j[p + 1], j[p + 2] << 8 | j[p + 3]
        if m == 0xc0:
            b = j[p + 4:p + 2 + n]
            if len(b) != 15 or b[:6] != bytes([8, 1, 16, 1, 224, 3]) or b[7] not in (0x11, 0x22) or b[10] != 0x11 or b[13] != 0x11: bad()
        elif m not in (0xc4, 0xda, 0xdb, 0xfe) and not 0xe0 <= m <= 0xef: bad()
        seen.add(m); p += 2 + n
        if m == 0xda: break
    if not {0xc0, 0xc4, 0xdb} <= seen: bad()

def printing():
    if R: return os.environ.get('GF_PRINTING') == '1'
    try:
        r = urllib.request.urlopen('http://127.0.0.1:7125/printer/objects/query?print_stats', timeout=5)
        return json.load(r)['result']['status']['print_stats']['state'] in ('printing', 'paused')
    except Exception: return False

def look():
    """active slot, its partition image, whether it is the known one"""
    try: model = os.environ['GF_MODEL'] if R else subprocess.run(['get_sn_mac.sh', 'model'], stdout=subprocess.PIPE).stdout.decode().strip()
    except OSError: model = ''
    if model != 'F003': stop('Це не CR-10 SE (модель «%s»). Нічого не змінено.' % model, 'This is not a CR-10 SE (model "%s"). Nothing was changed.' % model)
    with open(R + '/dev/mmcblk0p1', 'rb') as f: slot = 'B' if f.read(11) == b'ota:kernel2' else 'A'
    root = 'B' if 'root=/dev/mmcblk0p8' in read(R + '/proc/cmdline').decode() else 'A'
    d = read_disk(PART[slot])
    known = slot == root and len(d) == SIZE and md5(d[:OFF] + bytes(SPACE) + d[OFF + SPACE:]) == REST_MD5
    return slot, d, known

def original(d):
    """the original picture, from wherever a copy is left"""
    other = b''
    for get in (lambda: d[OFF:OFF + SPACE], lambda: read(KEEP + '/stock.jpg'),
                lambda: read(PART['A'])[OFF:OFF + SPACE], lambda: read(PART['B'])[OFF:OFF + SPACE],
                lambda: read(FILE + '.bak'), lambda: read(FILE)):
        try: other = get()
        except OSError: continue
        if md5(other) == LOGO_MD5: return other
    return None

def first(slot, d, new):
    """write the picture into the boot logo program; put the old one back if the check fails"""
    p, old = PART[slot], d[OFF:OFF + SPACE]
    if old == new: return
    want = d[:OFF] + new + d[OFF + SPACE:]
    err = None
    try:
        write_place(p, new)
        if os.environ.get('GF_BREAK') and R: write_place(p, b'broken')
        if read_disk(p) == want: return
    except OSError as e: err = e
    try:
        write_place(p, old); back = read_disk(p) == d
    except OSError: back = False
    if back: stop('Запис не пройшов перевірку, повернуто як було. Принтер у порядку. %s' % (err or ''), 'The write did not pass the check; the old state is back. The printer is fine. %s' % (err or ''))
    stop('УВАГА: запис пошкоджений. НЕ вимикайте і НЕ перезавантажуйте принтер! Збережіть цей текст.', 'WARNING: the write is damaged. Do NOT switch off or restart the printer! Keep this text.')

def work(cmd, jpg, sum_, reboot):
    slot, d, known = look()
    cur, logo = md5(d[OFF:OFF + SPACE]) if known else None, None
    if cmd == 'status':
        say('Активна половина: %s' % slot, 'Active half: %s' % slot)
        t = ('рідне CREALITY', 'the original CREALITY') if cur == LOGO_MD5 else ('своє', 'custom') if known else ('невідома прошивка, скрипт його не чіпатиме', 'unknown firmware, the script will not touch it')
        say('Перше лого: ' + t[0], 'First logo: ' + t[1])
        try: f = md5(read(FILE)) == (md5(read(FILE + '.bak')) if os.path.exists(FILE + '.bak') else LOGO_MD5)
        except OSError: f = None
        t = ('файл не знайдено', 'file not found') if f is None else ('рідне CREALITY', 'the original CREALITY') if f else ('своє', 'custom')
        say('Друге лого: ' + t[0], 'Second logo: ' + t[1])
        say('Копія рідного: ' + ('є' if original(d) else 'НЕМАЄ'), 'Copy of the original: ' + ('present' if original(d) else 'MISSING'))
        return
    if printing(): stop('Йде друк. Запустіть після його завершення.', 'A print is running. Try again when it is done.')
    if not os.path.isfile(FILE): stop('Не знайдено %s. Нічого не змінено.' % FILE, '%s was not found. Nothing was changed.' % FILE)
    stock = original(d)
    if cmd == 'install':
        logo = base64.b64decode(jpg)
        if md5(logo) != sum_: stop('Картинка дійшла пошкодженою. Нічого не змінено, повторіть.', 'The picture arrived damaged. Nothing was changed, try again.')
        check_jpeg(logo)
        if known and not stock: stop('Немає копії рідного лого. Нічого не змінено.', 'There is no copy of the original logo. Nothing was changed.')
        if stock:
            os.makedirs(KEEP, exist_ok=True)
            if not os.path.exists(KEEP + '/stock.jpg'): write_file(KEEP + '/stock.jpg', stock)
        if not os.path.exists(FILE + '.bak'): write_file(FILE + '.bak', read(FILE))
        place = logo + bytes(SPACE - len(logo)); second = logo
    else:
        if known and not stock: stop('Немає копії рідного лого. Нічого не змінено.', 'There is no copy of the original logo. Nothing was changed.')
        place = stock
        second = read(FILE + '.bak') if os.path.exists(FILE + '.bak') else stock if md5(read(FILE)) != LOGO_MD5 else None
    if known:
        first(slot, d, place); say('Перше лого: записано й перевірено.', 'First logo: written and checked.')
    else:
        say('Перше лого не чіпаю: прошивка на цій половині мені невідома.', 'First logo left alone: the firmware in this half is unknown to me.')
    if second is not None: write_file(FILE, second)
    say('Друге лого: записано.', 'Second logo: written.')
    say('Готово.', 'Done.')
    if reboot: restart()

def guard(lang, f, *a):
    """run f, turn what went wrong into a message and an exit code"""
    global LANG
    LANG = lang
    os.environ['PATH'] = os.environ.get('PATH', '') + ':/usr/sbin:/usr/bin:/sbin:/bin'
    sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')
    code = 0
    try: f(*a)
    except Stop as e: print(e); code = 1
    except Exception as e: say('Несподівана помилка: %r' % e, 'Unexpected error: %r' % e); code = 2
    sys.stdout.flush(); os._exit(code)

# "reboot" restarts only the screen's board: Klipper first stops the other boards, they keep their power and
# stay in shutdown, so it comes up with key298. This runs once after such a restart and clears exactly that.
ONCE = R + '/etc/init.d/S99zguppy_once'
ONCE_SH = r"""#!/bin/sh
[ "$1" = start ] || exit 0
rm -f "$0"
python3 - </dev/null >/dev/null 2>&1 <<'PY' &
import json, time, urllib.request
U = 'http://127.0.0.1:7125/printer/'
for i in range(60):
    time.sleep(3)
    try: r = json.load(urllib.request.urlopen(U + 'info', timeout=5))['result']
    except Exception: continue
    if r['state'] == 'ready': break
    if r['state'] in ('error', 'shutdown') and 'config as it is shutdown' in r['state_message']:
        try: urllib.request.urlopen(urllib.request.Request(U + 'firmware_restart', b''), timeout=30)
        except Exception: continue
        break
PY
exit 0
"""

def restart():
    write_file(ONCE, ONCE_SH.encode()); os.chmod(ONCE, 0o755); os.sync()
    if R: return
    say('Перезавантажую принтер.', 'Restarting the printer.')
    no = subprocess.DEVNULL                        # detached, so that ssh can end first
    subprocess.Popen(['sh', '-c', 'sleep 2; reboot'], stdin=no, stdout=no, stderr=no, start_new_session=True)

def main(cmd, lang='en', reboot=False, jpg='', sum_=''):
    guard(lang, work, cmd, jpg, sum_, reboot)
