#!/usr/bin/env bash
# UKE All-in-One — entrypoint tạm thời cho board/profile/build.
# Dùng: tools/uke.sh board <ipados|macos> | status | list | check
#       tools/uke.sh build <ipados|macos> [kernel|payload|package]
#       tools/uke.sh all [kernel|payload|package]
# Linux không cần Xcode: tools/linux-runner.sh install|check|build.
set -euo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

resolve_core() {
  local c
  for c in "${UNIXNU_CORE:-}" "$repo/../UniXNU" "$repo/../../UniXNU" "$repo/../../repos/UniXNU"; do
    if [ -n "$c" ] && [ -x "$c/unixnu" ]; then
      (cd "$c" && pwd)
      return 0
    fi
  done
  return 1
}
core="$(resolve_core || true)"

usage() {
  cat <<'EOF'
Usage:
  tools/uke.sh board <ipados|macos>       Chọn board.toml theo profile
  tools/uke.sh status                     In trạng thái repo/board/pins
  tools/uke.sh list                       Liệt kê boards và configs
  tools/uke.sh check                      Kiểm tra syntax + TOML + board/configs
  tools/uke.sh build <ipados|macos> [kernel|payload|package]
                                          Chọn board rồi gọi UniXNU (cần ../UniXNU)
  tools/uke.sh all [kernel|payload|package]
                                          Build lần lượt ipados rồi macos
  tools/linux-runner.sh install|check|build <ipados|macos> [...]
                                          Lớp build nhẹ trên Linux (không cần Xcode)
EOF
}

cmd_board() {
  "$repo/scripts/use-board.sh" "${1:-}"
}

active_profile() {
  local p name
  for p in "$repo"/boards/*/board.toml; do
    [ -f "$p" ] || continue
    name="$(basename "$(dirname "$p")")"
    if cmp -s "$repo/board.toml" "$p"; then
      echo "$name"
      return 0
    fi
  done
  echo "custom"
}

cmd_status() {
  echo "repo      : $repo"
  echo "branch    : $(git -C "$repo" branch --show-current 2>/dev/null || echo '-')"
  echo "commit    : $(git -C "$repo" log -1 --format='%h %cs %s' 2>/dev/null || echo '-')"
  echo "os_profile: $(grep -m1 '^os_profile' "$repo/board.toml" 2>/dev/null || echo '-')"
  echo "defconfig : $(grep -m1 '^defconfig' "$repo/board.toml" 2>/dev/null || echo '-')"
  echo "active    : $(active_profile)"
  echo "boards    : $(ls "$repo/boards" 2>/dev/null | tr '\n' ' ')"
  echo "core      : ${core:-MISSING (../UniXNU)}"
  echo "remotes   :"
  git -C "$repo" remote -v 2>/dev/null | sed 's/^/  /' || true
}

cmd_list() {
  echo "boards:"
  local p name profile defconfig
  for p in "$repo"/boards/*/board.toml; do
    [ -f "$p" ] || continue
    name="$(basename "$(dirname "$p")")"
    profile="$(sed -n 's/^[[:space:]]*os_profile[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' "$p" | head -n1)"
    defconfig="$(sed -n 's/^[[:space:]]*defconfig[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' "$p" | head -n1)"
    printf '  %-8s os_profile=%s defconfig=%s\n' "$name" "${profile:--}" "${defconfig:--}"
  done
  echo "configs:"
  local c
  for c in "$repo"/configs/*; do
    [ -f "$c" ] && printf '  %s\n' "$(basename "$c")"
  done
}

cmd_check() {
  echo "[1/5] bash -n scripts/use-board.sh tools/uke.sh tools/linux-runner.sh scripts/dual-boot.sh"
  bash -n "$repo/scripts/use-board.sh" "$repo/tools/uke.sh" "$repo/tools/linux-runner.sh" "$repo/scripts/dual-boot.sh"

  echo "[2/5] TOML boards/feeds + cấu trúc board/config"
  python3 - "$repo" <<'PY'
import pathlib, sys, tomllib
repo = pathlib.Path(sys.argv[1])
required = [repo / 'board.toml', repo / 'feeds.toml', repo / 'unixnu.lock',
            repo / 'local.toml.example']
for p in required:
    with open(p, 'rb') as f:
        tomllib.load(f)
boards = sorted((repo / 'boards').glob('*/board.toml'))
names = [p.parent.name for p in boards]
for want in ('ipados', 'macos'):
    if want not in names:
        raise SystemExit(f'missing boards/{want}/board.toml')
for p in boards:
    with open(p, 'rb') as f:
        d = tomllib.load(f)
    profile = d.get('board', {}).get('os_profile')
    defconfig = d.get('kernel', {}).get('defconfig')
    if not profile:
        raise SystemExit(f'{p.relative_to(repo)}: missing [board] os_profile')
    if not defconfig:
        raise SystemExit(f'{p.relative_to(repo)}: missing [kernel] defconfig')
    cfg = repo / 'configs' / defconfig
    if not cfg.is_file():
        raise SystemExit(f'{p.relative_to(repo)}: missing configs/{defconfig}')
    print(f'  ok {p.relative_to(repo)}: os_profile={profile} defconfig={defconfig}')
with open(repo / 'board.toml', 'rb') as f:
    active = tomllib.load(f)
print(f"  ok board.toml: os_profile={active.get('board',{}).get('os_profile')} defconfig={active.get('kernel',{}).get('defconfig')}")
ipados = tomllib.loads((repo / 'boards/ipados/board.toml').read_text())
args = ipados.get('payload', {}).get('kernel_args', [])
assert 'sheng-gpu-metal=2' in args, 'boards/ipados/board.toml must select NativeMetal V2 (sheng-gpu-metal=2)'
assert ipados.get('userdata', {}).get('partition'), 'boards/ipados/board.toml [userdata] needs a partition name'
assert ipados.get('arch', {}).get('page_size') == 16384, 'boards/ipados/board.toml [arch] page_size must be 16384'
ipados_cfg = (repo / 'configs/uke_ipados27_defconfig').read_text()
assert 'CONFIG_XNU_ARM64_16K_PAGES=y' in ipados_cfg, 'iPadOS defconfig must enable 16 KiB pages'
assert 'CONFIG_XNU_NATIVE_CS_HASH_CACHE=n' in ipados_cfg, 'iPadOS defconfig must disable the 4K CS hash cache'
assert not any(f.startswith('WeChat,') for f in ipados.get('payload', {}).get('text_fixups', [])), \
    'boards/ipados/board.toml must not carry the old 4K WeChat fixups'
print(f"  ok ipados 16K pages, GPU native = sheng-gpu-metal=2; root partition = {ipados['userdata']['partition']}")
PY

  echo "[3/5] board.toml khớp một trong hai snapshot"
  local active
  active="$(active_profile)"
  if [ "$active" = "custom" ]; then
    echo "  active = custom (khác cả 2 snapshot)"
  else
    echo "  active = $active"
  fi

  echo "[4/5] configs profile tồn tại"
  local cfg
  for cfg in configs/uke_ipados27_defconfig configs/uke_macos27_defconfig; do
    if [ -f "$repo/$cfg" ]; then
      echo "  ok $cfg"
    else
      echo "  MISSING $cfg" >&2
      exit 1
    fi
  done

  echo "[5/5] workflow + ignores"
  test -f "$repo/.github/workflows/allinone.yml" && echo "  ok .github/workflows/allinone.yml"
  grep -q '^local\.toml$' "$repo/.gitignore" && echo "  ok local.toml ignored"
}

cmd_build() {
  local profile="${1:-}" phase="${2:-kernel}"
  [ -n "$profile" ] || { usage; exit 2; }
  case "$profile" in
    ipados|macos) ;;
    *) echo "unknown profile: $profile" >&2; usage; exit 2 ;;
  esac
  case "$phase" in
    kernel|payload|package) ;;
    *) echo "unknown phase: $phase" >&2; usage; exit 2 ;;
  esac
  [ -n "$core" ] || { echo "missing ../UniXNU/unixnu (set UNIXNU_CORE or clone ../UniXNU)" >&2; exit 1; }
  cmd_board "$profile"
  echo "==> build $phase ($profile)"
  (cd "$core" && ./unixnu build "$phase" -D "$repo")
}

cmd_all() {
  local phase="${1:-kernel}"
  case "$phase" in
    kernel|payload|package) ;;
    *) echo "unknown phase: $phase" >&2; usage; exit 2 ;;
  esac
  local profile
  for profile in ipados macos; do
    cmd_build "$profile" "$phase"
  done
}

case "${1:-}" in
  board) shift; cmd_board "${1:-}" ;;
  status) cmd_status ;;
  list) cmd_list ;;
  check) cmd_check ;;
  build) shift; cmd_build "${1:-}" "${2:-kernel}" ;;
  all) shift; cmd_all "${1:-kernel}" ;;
  -h|--help|help|'') usage ;;
  *) echo "unknown command: $1" >&2; usage; exit 2 ;;
esac
