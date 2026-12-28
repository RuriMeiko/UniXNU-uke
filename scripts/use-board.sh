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
cp "$src" "$repo/board.toml"
echo "board.toml <- boards/$profile/board.toml"
grep -m1 '^os_profile' "$repo/board.toml" || true
