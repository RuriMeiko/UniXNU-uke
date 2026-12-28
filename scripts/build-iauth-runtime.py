#!/usr/bin/env python3
"""Add iAuth (RuriMeiko/iauth, uke/build-uke.sh) to Uke's iPadOS addon and owner trust bundle.

--stage is that build's out/uke directory. The launchd jobs are copied to OUTPUT/daemons;
add them to the launch cache with scripts/build-icon-service-cache.py --daemons.
"""
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
import plistlib
import shutil
import struct
import subprocess
import sys
import uuid

ROOT = Path(__file__).resolve().parents[1]
ARM64_ALL, ARM64E = 0, 2
LIBRARY = 'lib/libiauth_compat.dylib'
NO_CONTAINER = {'com.apple.private.security.no-container': True}
SERVICES = {'anisetted': (6969, ARM64E), 'nacd': (19836, ARM64_ALL), 'fairplayd': (6968, ARM64_ALL)}


def load(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def check_stage(stage, signature):
    """Return {relative path: signature} after checking everything the kernel and launchd rely on."""
    expected = {LIBRARY: ('org.unixnu.iauth.compat', ARM64E),
                'libexec/idroid-auth-selftest': ('org.unixnu.iauth.selftest', ARM64E)}
    expected.update({f'libexec/idroid-{name}': (f'org.unixnu.iauth.{name}', cpu)
                     for name, (_, cpu) in SERVICES.items()})
    found = {path.relative_to(stage).as_posix() for part in ('lib', 'libexec')
             for path in (stage / part).rglob('*') if path.is_file()}
    if found != set(expected):
        raise ValueError(f'unexpected iAuth files: {sorted(found ^ set(expected))}')
    signatures = {}
    for name, (identifier, cpu) in expected.items():
        data = (stage / name).read_bytes()
        magic, cputype, subtype = struct.unpack_from('<III', data)
        if (magic, cputype, subtype & 0xffffff) != (0xfeedfacf, 0x100000c, cpu):
            raise ValueError(f'{name}: wrong architecture')
        signatures[name] = info = signature(data)
        if info['identifier'] != identifier or not info['flags'] & 2:
            raise ValueError(f'{name}: expected an ad-hoc signature for {identifier}')
        if name.removeprefix('libexec/idroid-') in SERVICES and info['entitlements'] != NO_CONTAINER:
            raise ValueError(f'{name}: unexpected entitlements')
    if b'__interpose' not in (stage / LIBRARY).read_bytes()[:16384]:
        raise ValueError('the hook library was built for ElleKit, which UniXNU does not have')
    jobs = {path.name for path in (stage / 'daemons').iterdir()}
    if jobs != {f'org.unixnu.iauth.{name}.plist' for name in SERVICES}:
        raise ValueError('unexpected launchd jobs')
    for name, (port, _) in SERVICES.items():
        job = plistlib.loads((stage / f'daemons/org.unixnu.iauth.{name}.plist').read_bytes())
        # iPadOS has no /bin/sh, so a job must name the daemon itself.
        if (job['Label'] != f'org.unixnu.iauth.{name}' or
                job['ProgramArguments'] != [f'/usr/libexec/idroid-{name}', '--port', str(port)]):
            raise ValueError(f'{name}: unexpected launchd job')
    return signatures


def add_trust(base, signatures, modules):
    original = modules(base)
    entries = {}
    for name, info in signatures.items():
        # Category 5 is the launchd service role proven for 24A446, see build-wifi-trust.py.
        role = 5 if name.removeprefix('libexec/idroid-') in SERVICES else 0
        entries[bytes.fromhex(info['cdhash'])] = bytes([2, 0, role, 0])
    for module in original:
        if any(module[at:at + 20] in entries for at in range(24, len(module), 24)):
            raise ValueError('the trust bundle already lists an iAuth file')
    identity = uuid.uuid5(uuid.NAMESPACE_URL, 'org.unixnu.uke.iauth:' + ''.join(k.hex() for k in sorted(entries))).bytes
    owner = struct.pack('<I16sI', 2, identity, len(entries)) + b''.join(k + entries[k] for k in sorted(entries))
    output = [*original, owner]
    cursor, offsets = 4 + 4 * len(output), []
    for module in output:
        offsets.append(cursor)
        cursor += len(module)
    result = struct.pack(f'<{len(output) + 1}I', len(output), *offsets) + b''.join(output)
    if modules(result)[:-1] != original:
        raise ValueError('original trust modules changed')
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--stage', type=Path, required=True)
    parser.add_argument('--check-only', action='store_true', help='only validate --stage')
    parser.add_argument('--addon', type=Path)
    parser.add_argument('--trust', type=Path)
    parser.add_argument('--output', type=Path)
    parser.add_argument('--core', type=Path, default=ROOT.parent / 'UniXNU')
    args = parser.parse_args()
    signatures = check_stage(args.stage, load('uke_signatures', ROOT / 'scripts/build-backlight-runtime.py').signature)
    if args.check_only:
        print(f'iAuth stage OK: {len(signatures)} signed files, {len(SERVICES)} jobs')
        return
    if not (args.addon and args.trust and args.output):
        parser.error('--addon, --trust and --output are required')
    trust = add_trust(args.trust.read_bytes(), signatures,
                      load('uke_trust', ROOT / 'scripts/build-wifi-trust.py').modules)
    args.output.mkdir(parents=True)
    subprocess.run([sys.executable, str(args.core / 'scripts/addon-add-dir.py'), str(args.addon),
                    str(args.output / 'gpuaddon.bin'), 'iauth/lib', str(args.stage / 'lib'),
                    'iauth/libexec', str(args.stage / 'libexec')], check=True)
    (args.output / 'owner-trust.bundle').write_bytes(trust)
    shutil.copytree(args.stage / 'daemons', args.output / 'daemons')
    report = dict(signatures=signatures, original_trust_modules_preserved=True, hardware_verified=False,
                  sha256={name: hashlib.sha256((args.output / name).read_bytes()).hexdigest()
                          for name in ('gpuaddon.bin', 'owner-trust.bundle')})
    (args.output / 'report.json').write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps(report['sha256'], indent=2))


if __name__ == '__main__':
    main()
