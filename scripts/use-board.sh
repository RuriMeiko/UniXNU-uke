#!/usr/bin/env bash
# Chọn profile thiết bị cho build UniXNU: ipados | macos
set -euo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
profile="${1:-}"
case "$profile" in
  ipados|macos) ;;
  *) echo "usage: $(basename "$0") <ipados|macos>" >&2; exit 2 ;;
esac
src="$repo/boards/$profile/board.toml"
[ -f "$src" ] || { echo "missing $src" >&2; exit 1; }
python3 - "$src" "$repo/porting.toml" <<'PYTHON'
import re, sys, tomllib
from pathlib import Path

board, record = map(Path, sys.argv[1:])
profile = tomllib.loads(board.read_text())["board"]["os_profile"]
text = record.read_text()
updated = re.sub(r'^os_profile = "[^"]+"$', f'os_profile = "{profile}"', text, count=1, flags=re.M)
if tomllib.loads(updated)["device"]["os_profile"] != profile:
    sys.exit("cannot synchronize porting.toml")
if updated != text:
    record.write_text(updated)
PYTHON
cp "$src" "$repo/board.toml"
echo "board.toml <- boards/$profile/board.toml"
grep -m1 '^os_profile' "$repo/board.toml" || true
