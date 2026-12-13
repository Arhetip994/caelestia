"""Stream a bounded dashboard snapshot while the performance tab is open."""

import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path


def run(*args):
    try:
        return subprocess.check_output(args, text=True, errors='replace', timeout=2,
                                       stderr=subprocess.DEVNULL, env=dict(os.environ, LC_ALL='C'))
    except (OSError, subprocess.SubprocessError):
        return None


def processes():
    ticks = os.sysconf('SC_CLK_TCK')
    for path in Path('/proc').glob('[0-9]*/stat'):
        try:
            prefix, _, tail = path.read_text(errors='replace').rpartition(')')
            fields = tail.split()
            pid = int(path.parent.name)
            # PID + start time protects against PID reuse between samples.
            yield (pid, fields[19]), prefix.partition('(')[2], (int(fields[11]) + int(fields[12])) / ticks
        except (OSError, IndexError, ValueError):
            continue


def cpu(previous, elapsed):
    current, rows = {}, []
    for key, name, seconds in processes():
        current[key] = seconds
        if key in previous:
            usage = max(0, seconds - previous[key]) * 100 / elapsed
            rows.append(dict(pid=key[0], name=name, cpu=usage))
    return current, sorted(rows, key=lambda row: -row['cpu'])[:5]


def network(previous, elapsed):
    raw = run('ss', '-HtinpeO', 'state', 'established')
    if raw is None:
        return {}, None
    current, apps = {}, {}
    for line in raw.splitlines():
        parts = line.split(None, 4)
        if len(parts) < 5 or parts[3].startswith(('127.', '[::1]:', '[::ffff:127.')):
            continue
        owner = re.search(r'users:\(\("(.*?)",pid=', line)
        counters = dict(re.findall(r'\b(sk|bytes_received|bytes_sent):([0-9a-f]+)', line))
        if not owner or 'sk' not in counters:
            continue
        key = counters['sk']
        now = (int(counters.get('bytes_received', 0)), int(counters.get('bytes_sent', 0)))
        current[key] = now
        if previous is None:
            continue
        old = previous.get(key, (0, 0))
        name = owner[1]
        row = apps.setdefault(name, dict(name=name, down=0, up=0))
        row['down'] += max(0, now[0] - old[0]) / elapsed
        row['up'] += max(0, now[1] - old[1]) / elapsed
    active = [row for row in apps.values() if row['down'] or row['up']]
    return current, sorted(active, key=lambda row: -(row['down'] + row['up']))[:5]


def health():
    blocks, drives = {}, {}
    for section in re.split(r'(?m)^/org/freedesktop/UDisks2/', run('udisksctl', 'dump') or ''):
        path, _, body = section.partition(':\n')
        fields = dict(re.findall(r'(?m)^ +([A-Za-z]+): *(.*)$', body))
        if path.startswith('block_devices/nvme'):
            blocks[path.split('/')[-1]] = fields.get('Drive', '').strip("'").split('/')[-1]
        elif 'SmartCriticalWarning' in fields and fields.get('SmartUpdated', '0').strip() not in ('', '0'):
            temp = fields.get('SmartTemperature', '').strip()
            drives[path.split('/')[-1]] = dict(warning=bool(fields['SmartCriticalWarning'].strip()),
                                              temp=int(temp) - 273 if temp.isdigit() and int(temp) > 0 else None)
    return {name: drives.get(drive, {}) for name, drive in blocks.items()}


def disks(previous, elapsed, smart):
    current, rows = {}, []
    for line in Path('/proc/diskstats').read_text().splitlines():
        fields = line.split()
        name = fields[2]
        if not re.fullmatch(r'nvme\d+n\d+', name):
            continue
        now = (int(fields[5]), int(fields[9]))
        current[name] = now
        old = previous.get(name, now)
        rows.append(dict(name=name, read=max(0, now[0] - old[0]) * 512 / elapsed,
                         write=max(0, now[1] - old[1]) * 512 / elapsed, **smart.get(name, {})))
    return current, sorted(rows, key=lambda row: row['name'])


def main(features):
    tasks, sockets, devices, smart = {}, None, {}, {}
    last = None
    refresh = 0
    while True:
        now = time.monotonic()
        elapsed = now - last if last is not None else 1
        result = {'ready': last is not None}
        if 'cpu' in features:
            tasks, result['cpu'] = cpu(tasks, elapsed)
        if 'network' in features:
            sockets, result['network'] = network(sockets, elapsed)
        if 'storage' in features:
            if now >= refresh:
                smart = health()
                refresh = now + 60
            devices, result['storage'] = disks(devices, elapsed, smart)
        print(json.dumps(result), flush=True)
        last = now
        interval = 2 if result['ready'] else 0.5
        time.sleep(max(0.1, interval - (time.monotonic() - now)))


if __name__ == '__main__':
    main(sys.argv[1:])
