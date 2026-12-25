# Runs on the printer after bootlogo.py and bootanim.py: packs the settings into one archive, or puts them back.
import gzip, tarfile, time, zlib

BDATA = R + '/usr/data'
BPARTS = {                                        # what each part covers, without the leading slash
    'klipper': ['usr/data/printer_data/config'],
    'look': ['usr/data/guppyscreen', 'usr/data/guppy-backup'],
    'boot': ['etc/logo', 'etc/boot-display/boot-display.conf', 'etc/boot-display/boot-display.conf.bak',
             'etc/boot-display/guppy0', 'etc/boot-display/guppy1', 'etc/init.d/S12guppy_anim',
             'usr/data/guppy-anim', 'usr/data/guppyforge-logo'],
}
BINFO, BLOGO = 'guppyforge/info.json', 'guppyforge/first-logo.jpg'
BEFORE = BDATA + '/guppyforge-before-restore.tgz'

def b_state():
    """which picture the boot logo program shows now: (stock|custom|unknown, picture)"""
    try: _, d, known = look()
    except Stop: return 'unknown', None
    place = d[OFF:OFF + SPACE]
    if not known: return 'unknown', None
    if md5(place) == LOGO_MD5: return 'stock', None
    return 'custom', place[:place.rfind(b'\xff\xd9') + 2]

def b_add(tar, name, data):
    t = tarfile.TarInfo(name); t.size = len(data); t.mtime = int(time.time()); t.mode = 0o644
    tar.addfile(t, io.BytesIO(data))

def b_pack(out, parts):
    first_, jpg = b_state(); n = 0
    # the printer has Python 3.8, where a streamed tar takes no compression level, so gzip is separate
    with gzip.GzipFile(filename='', fileobj=out, mode='wb', compresslevel=6) as z, tarfile.open(fileobj=z, mode='w|', format=tarfile.GNU_FORMAT) as tar:
        b_add(tar, BINFO, json.dumps({'v': 1, 'time': time.strftime('%Y-%m-%d %H:%M:%S'), 'parts': parts, 'first': first_}).encode())
        if jpg: b_add(tar, BLOGO, jpg)
        for p in parts:
            for top in BPARTS[p]:
                if not os.path.lexists(R + '/' + top): continue
                todo = [top]
                while todo:
                    x = todo.pop(); f = R + '/' + x
                    if os.path.isdir(f) and not os.path.islink(f):
                        todo += [x + '/' + i for i in sorted(os.listdir(f), reverse=True) if i != '.git' and not i.endswith('.log')]
                    elif os.path.islink(f): tar.add(f, x, recursive=False)
                    elif os.path.isfile(f): b_add_file(tar, f, x); n += 1
    return n

def b_add_file(tar, f, name):
    t = tar.gettarinfo(f, name); data = read(f); t.size = len(data); t.type = tarfile.REGTYPE; t.linkname = ''
    tar.addfile(t, io.BytesIO(data))

def backup(out):
    say('Збираю файли, це може тривати до хвилини...', 'Collecting the files, this can take up to a minute...')
    n = b_pack(out, list(BPARTS)); out.flush()
    say('Файлів у копії: %d.' % n, 'Files in the backup: %d.' % n)

def restore(src, parts, reboot=True):
    if printing(): stop('Йде друк. Запустіть після його завершення.', 'A print is running. Try again when it is done.')
    say('Перевіряю копію...', 'Checking the backup...')
    allowed = [(p, top) for p in BPARTS for top in BPARTS[p]]
    tmp = BDATA + '/guppyforge-restore.tgz'
    v = os.statvfs(BDATA); size = 0
    try:
        with open(tmp, 'wb') as f:
            while True:
                b = src.read(1 << 20)
                if not b: break
                size += len(b)
                if size * 4 + (30 << 20) > v.f_bavail * v.f_frsize: stop('На принтері замало місця. Нічого не змінено.', 'The printer is short of space. Nothing was changed.')
                f.write(b)
        info, jpg, names, links = None, None, {}, []
        try:
            with gzip.open(tmp) as z:             # reads to the end, so the checksum is verified first
                while z.read(1 << 20): pass
            with tarfile.open(tmp, 'r:gz') as tar:
                for t in tar:                     # the whole archive is read, so a damaged one is found here
                    x = t.name
                    if t.isreg():
                        f = tar.extractfile(t)
                        if x == BINFO: info = json.loads(f.read().decode()); continue
                        if x == BLOGO: jpg = f.read(); continue
                        while f.read(1 << 20): pass
                    elif t.issym(): links.append(x + '/')
                    else: raise ValueError(x)
                    p = [p for p, top in allowed if x == top or x.startswith(top + '/')]
                    if not p or '..' in x.split('/'): raise ValueError(x)
                    names[x] = p[0]
            for x in names:                       # nothing may be written through a link from the archive
                if x.startswith(tuple(links)): raise ValueError(x)
        except (tarfile.TarError, zlib.error, ValueError, OSError, EOFError) as e:
            stop('Копія пошкоджена або це не копія GuppyForge. Нічого не змінено. %s' % e, 'The backup is damaged or was not made by GuppyForge. Nothing was changed. %s' % e)
        if not info or info.get('v') != 1: stop('Це не копія GuppyForge. Нічого не змінено.', 'This is not a GuppyForge backup. Nothing was changed.')
        have = [p for p in parts if p in info['parts']]
        if not have: stop('У копії немає вибраного. Нічого не змінено.', 'The backup does not hold what was chosen. Nothing was changed.')
        if 'boot' in have:
            model = look()                        # stops on another printer model
            if info['first'] == 'custom': check_jpeg(jpg or b'')

        say('Зберігаю теперішній стан на принтері...', 'Saving the present state on the printer...')
        with open(BEFORE + '.new', 'wb') as f: b_pack(f, have); f.flush(); os.fsync(f.fileno())
        os.replace(BEFORE + '.new', BEFORE)

        if 'look' in have and not R:
            quiet('/etc/init.d/S99guppyscreen', 'stop'); time.sleep(2)
        if 'boot' in have: anim_off()
        n = 0
        with tarfile.open(tmp, 'r:gz') as tar:
            for t in tar:
                p = names.get(t.name)
                if p not in have or t.name == 'etc/init.d/S12guppy_anim': continue
                dst = R + '/' + t.name; os.makedirs(os.path.dirname(dst), exist_ok=True)
                if t.issym():
                    if not os.path.lexists(dst): os.symlink(t.linkname, dst)
                    continue
                if os.path.islink(dst): dst = os.path.realpath(dst)
                with open(dst + '.gfnew', 'wb') as f: shutil.copyfileobj(tar.extractfile(t), f, 1 << 18)
                os.chmod(dst + '.gfnew', t.mode & 0o777); os.replace(dst + '.gfnew', dst); n += 1
        os.sync()
        if 'boot' in have:
            if 'etc/init.d/S12guppy_anim' in names: write_file(AINIT, ASTART.encode()); os.chmod(AINIT, 0o755)
            slot, d, known = model
            new = jpg + bytes(SPACE - len(jpg)) if info['first'] == 'custom' else original(d) if info['first'] == 'stock' else None
            if known and new: first(slot, d, new)
            elif new: say('Перше лого не чіпаю: прошивка на цій половині мені невідома.', 'First logo left alone: the firmware in this half is unknown to me.')
        os.sync()
        say('Готово. Відновлено файлів: %d.' % n, 'Done. Files restored: %d.' % n)
        say('Попередній стан лежить на принтері: %s' % BEFORE, 'The previous state is on the printer: %s' % BEFORE)
    finally:
        try: os.remove(tmp)
        except OSError: pass
    if reboot: restart()

def backup_main(lang):
    out = sys.stdout.buffer; sys.stdout = sys.stderr   # the archive goes to stdout, the messages to stderr
    guard(lang, backup, out)

def restore_main(lang, parts):
    guard(lang, restore, sys.stdin.buffer, parts)
