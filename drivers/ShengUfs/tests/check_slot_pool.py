#!/usr/bin/env python3
"""Build and run SlotPool.cpp against the slot pool code cut from RootCommands.h (host only)."""
import argparse
from pathlib import Path
import subprocess
import tempfile

parser = argparse.ArgumentParser()
parser.add_argument('--compiler', default='c++')
parser.add_argument('--sanitize', default='', help='for example thread or address,undefined')
args = parser.parse_args()
here = Path(__file__).resolve().parent
text = (here.parent / 'RootCommands.h').read_text()
start = text.index('static unsigned gSlotCount = 1;')
end = text.index('\n}\n', text.index('static void hostSlotGive (')) + 3
with tempfile.TemporaryDirectory() as directory:
    (Path(directory) / 'SlotPoolExtracted.h').write_text(text[start:end])
    program = Path(directory) / 'slot-pool'
    flags = [f'-fsanitize={args.sanitize}'] if args.sanitize else []
    subprocess.run([args.compiler, '-std=c++20', '-O2', '-pthread', *flags, '-I', directory,
                    here / 'SlotPool.cpp', '-o', program], check=True)
    subprocess.run([program], check=True, timeout=300)
