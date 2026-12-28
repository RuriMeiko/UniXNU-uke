#!/usr/bin/env bash
# UKE All-in-One — entrypoint tạm thời cho board/profile/build.
# Dùng: tools/uke.sh board <ipados|macos> | status | check | build <ipados|macos> [kernel|payload|package]
set -euo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
core="$(cd "$repo/../UniXNU" 2>/dev/null && pwd || true)"

usage() {
  cat <<'EOF'
Usage:
  tools/uke.sh board <ipados|macos>       Chọn board.toml theo profile
  tools/uke.sh status                     In trạng thái repo/board/pins
  tools/uke.sh check                      Kiểm tra syntax + board.toml + configs
  tools/uke.sh build <ipados|macos> [kernel|payload|package]
                                          Chọn board rồi gọi UniXNU (cần ../UniXNU)
EOF
}

cmd_board() {
  "$repo/scripts/use-board.sh" "${1:-}"
}

cmd_status() {
  echo "repo      : $repo"
  echo "branch    : $(git -C "$repo" branch --show-current 2>/dev/null || echo '-')"
  echo "commit    : $(git -C "$repo" log -1 --format='%h %cs %s' 2>/dev/null || echo '-')"
  echo "os_profile: $(grep -m1 '^os_profile' "$repo/board.toml" 2>/dev/null || echo '-')"
  echo "defconfig : $(grep -m1 '^defconfig' "$repo/board.toml" 2>/dev/null || echo '-')"
  echo "boards    : $(ls "$repo/boards" 2>/dev/null | tr '\n' ' ')"
  echo "core      : ${core:-MISSING (../UniXNU)}"
  echo "remotes   :"
  git -C "$repo" remote -v | sed 's/^/  /'
}

cmd_check() {
  echo "[1/4] bash -n scripts/use-board.sh tools/uke.sh"
  bash -n "$repo/scripts/use-board.sh" "$repo/tools/uke.sh"
  echo "[2/4] board.toml + boards/*/board.toml là TOML hợp lệ"
  python3 - "$repo" <<'PY'
import sys, tomllib, pathlib
repo = pathlib.Path(sys.argv[1])
for p in [repo/'board.toml', repo/'boards/ipados/board.toml', repo/'boards/macos/board.toml']:
    with open(p, 'rb') as f:
        d = tomllib.load(f)
    print(f"  ok {p.relative_to(repo)}: os_profile={d.get('board',{}).get('os_profile')} defconfig={d.get('kernel',{}).get('defconfig')}")
PY
  echo "[3/4] board.toml khớp một trong hai snapshot"
  if cmp -s "$repo/board.toml" "$repo/boards/ipados/board.toml"; then echo "  active = ipados";
  elif cmp -s "$repo/board.toml" "$repo/boards/macos/board.toml"; then echo "  active = macos";
  else echo "  active = custom (khác cả 2 snapshot)"; fi
  echo "[4/4] configs tồn tại"
  test -f "$repo/configs/uke_ipados27_defconfig" && echo "  ok configs/uke_ipados27_defconfig"
  test -f "$repo/configs/uke_macos27_defconfig" && echo "  ok configs/uke_macos27_defconfig"
}

cmd_build() {
  local profile="${1:-}" phase="${2:-kernel}"
  [ -n "$profile" ] || { usage; exit 2; }
  [ -n "$core" ] && [ -x "$core/unixnu" ] || { echo "missing ../UniXNU/unixnu" >&2; exit 1; }
  cmd_board "$profile"
  echo "==> build $phase ($profile)"
  (cd "$core" && ./unixnu build "$phase" -D "$repo")
}

case "${1:-}" in
  board) shift; cmd_board "${1:-}" ;;
  status) cmd_status ;;
  check) cmd_check ;;
  build) shift; cmd_build "${1:-}" "${2:-kernel}" ;;
  -h|--help|help|'') usage ;;
  *) echo "unknown command: $1" >&2; usage; exit 2 ;;
esac
