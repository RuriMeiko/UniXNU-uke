#!/usr/bin/env python3
"""Read-only stock Android inventory or raw configuration backup from TWRP."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys

CORE = Path(os.environ.get('UNIXNU_CORE', Path(__file__).resolve().parents[2] / 'UniXNU'))
sys.path.insert(0, str(CORE / 'scripts/dual_sys'))
from partition import ADB, identity, snapshot, require

REQUIRED = ('persist', 'boot_a', 'boot_b', 'vendor_boot_a', 'vendor_boot_b')
OPTIONAL = ('persistbak', 'persist_backup', 'modemst1', 'modemst2', 'fsg', 'fsc',
            'devinfo', 'dtbo_a', 'dtbo_b', 'vbmeta_a', 'vbmeta_b',
            'init_boot_a', 'init_boot_b', 'recovery_a', 'recovery_b')


def inventory(adb):
    props = {name: adb.shell('getprop ' + name) for name in (
        'ro.product.device', 'ro.product.model', 'ro.build.fingerprint', 'ro.boot.slot_suffix',
        'ro.boot.flash.locked', 'ro.boot.vbmeta.device_state', 'ro.boot.verifiedbootstate',
        'ro.twrp.version', 'sys.boot_completed')}
    require(props['ro.product.device'] in ('uke', 'ukee'), 'unexpected device')
    return props


def digest(path):
    h = hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda: stream.read(1 << 20), b''):
            h.update(chunk)
    return h.hexdigest()


def backup(adb, dest):
    props = inventory(adb)
    info = identity(adb)
    gpt = snapshot(adb, info)
    names = set(adb.shell('ls -1 /dev/block/by-name').split())
    missing = set(REQUIRED) - names
    require(not missing, 'missing required partitions: ' + ', '.join(sorted(missing)))
    dest.mkdir(mode=0o700, parents=True, exist_ok=False)
    (dest / 'INCOMPLETE').touch()
    (dest / 'inventory.json').write_text(json.dumps({
        'properties': props, 'device': info, 'partitions': sorted(names),
        'optional_absent': sorted(set(OPTIONAL) - names)}, indent=2) + '\n')
    (dest / 'gpt-primary.before').write_bytes(gpt.primary)
    (dest / 'gpt-backup.before').write_bytes(gpt.backup)
    for name in REQUIRED + OPTIONAL:
        if name not in names:
            continue
        node = '/dev/block/by-name/' + name
        size = int(adb.shell('blockdev --getsize64 ' + node))
        require(0 < size <= 512 << 20, 'unexpected size for ' + name)
        path = dest / (name + '.img')
        with path.open('xb') as stream:
            adb.run('exec-out', 'cat ' + node, stdout=stream)
        require(path.stat().st_size == size, 'short or oversized read: ' + name)
        remote = adb.shell('sha256sum ' + node).split()
        require(remote and digest(path) == remote[0], 'source checksum mismatch: ' + name)
        print(name, size, 'verified')
    records = [digest(p) + '  ' + p.name for p in sorted(dest.iterdir()) if p.name != 'INCOMPLETE']
    (dest / 'SHA256SUMS').write_text('\n'.join(records) + '\n')
    (dest / 'INCOMPLETE').unlink()
    print('Configuration backup verified. Excludes userdata, metadata and hardware-backed keys.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--serial')
    parser.add_argument('--twrp-backup', type=Path, metavar='NEW_DIRECTORY')
    args = parser.parse_args()
    os.umask(0o077)
    try:
        device = ADB(os.environ.get('ADB', 'adb'), args.serial)
        if args.twrp_backup:
            backup(device, args.twrp_backup)
        else:
            print(json.dumps(inventory(device), indent=2))
    except (ValueError, OSError, subprocess.CalledProcessError) as exc:
        sys.exit(f'uke-backup: {exc}')
