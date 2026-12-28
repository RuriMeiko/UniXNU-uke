#!/usr/bin/env bash
# Lightweight Linux build layer for UKE kernels (no Xcode, no macOS VM).
#
# It drives UniXNU's scripts/linux toolchain: a patched upstream clang with
# XNU's __builtin_xnu_type_* builtins, cctools-port ld64/Mach-O tools, MIG,
# iig, lzfse and the xcrun/plutil/codesign shims. The kernel is cross-built
# for arm64/arm64e, so a Linux x86_64 host is enough.
#
# Usage:
#   tools/linux-runner.sh install [PREFIX]     install/refresh the toolchain
#   tools/linux-runner.sh check                verify the toolchain
#   tools/linux-runner.sh build <ipados|macos> [unixnu build args...]
#                                               select board and build (default: kernel)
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
toolchain="${UNIXNU_TOOLCHAIN:-/opt/unixnu-linux}"

usage() {
  cat <<'EOF'
Usage:
  tools/linux-runner.sh install [PREFIX]     Cài/tải lại toolchain Linux (mặc định /opt/unixnu-linux)
  tools/linux-runner.sh check                Kiểm tra toolchain + shim
  tools/linux-runner.sh build <ipados|macos> [unixnu build args...]
                                             Chọn board rồi build (mặc định kernel)
EOF
}

require_linux() {
  [ "$(uname -s)" = Linux ] || { echo "linux-runner: requires a Linux host (got $(uname -s))" >&2; exit 1; }
}

require_core() {
  [ -n "$core" ] || { echo "linux-runner: missing ../UniXNU/unixnu (set UNIXNU_CORE or clone ../UniXNU)" >&2; exit 1; }
}

cmd_install() {
  require_linux
  require_core
  local prefix="${1:-$toolchain}"
  local llvm_config="${LLVM_CONFIG:-}"
  if [ -z "$llvm_config" ]; then
    if [ -x /usr/bin/llvm-config ]; then
      llvm_config=/usr/bin/llvm-config
    else
      llvm_config="$(command -v llvm-config 2>/dev/null || true)"
    fi
  fi
  [ -n "$llvm_config" ] || { echo "linux-runner: llvm-config not found; install llvm-dev first" >&2; exit 1; }
  sudo env UNIXNU_TOOLCHAIN="$prefix" python3 "$core/scripts/linux/setup-toolchain.py" \
    --llvm-config "$llvm_config" "$prefix"
  sudo chown -R "$(id -u):$(id -g)" "$prefix"
  echo "toolchain ready: $prefix (export UNIXNU_TOOLCHAIN=$prefix)"
}

cmd_check() {
  require_linux
  require_core
  local llvm_config="${LLVM_CONFIG:-}"
  if [ -z "$llvm_config" ]; then
    if [ -x /usr/bin/llvm-config ]; then
      llvm_config=/usr/bin/llvm-config
    else
      llvm_config="$(command -v llvm-config 2>/dev/null || true)"
    fi
  fi
  [ -n "$llvm_config" ] || { echo "linux-runner: llvm-config not found; install llvm-dev first" >&2; exit 1; }
  UNIXNU_TOOLCHAIN="$toolchain" python3 "$core/scripts/linux/setup-toolchain.py" \
    --check --llvm-config "$llvm_config"
  for f in \
    "$toolchain/llvm/bin/clang" \
    "$toolchain/CommandLineTools/usr/bin/ld" \
    "$toolchain/CommandLineTools/usr/bin/mig" \
    "$toolchain/CommandLineTools/usr/libexec/migcom" \
    "$toolchain/XcodeDefault.xctoolchain/usr/bin/iig" \
    "$toolchain/bin/lzfse" /usr/bin/xcrun /usr/bin/plutil /usr/bin/codesign; do
    [ -x "$f" ] || { echo "linux-runner: missing $f" >&2; exit 1; }
  done
  echo "linux build layer ready: $toolchain"
}

cmd_build() {
  require_linux
  require_core
  local profile="${1:-}"
  [ -n "$profile" ] || { usage; exit 2; }
  shift
  case "$profile" in
    ipados|macos) ;;
    *) echo "linux-runner: unknown profile: $profile" >&2; usage; exit 2 ;;
  esac
  [ -x "$toolchain/llvm/bin/clang" ] || {
    echo "linux-runner: toolchain missing at $toolchain; run tools/linux-runner.sh install" >&2
    exit 1
  }
  "$repo/tools/uke.sh" board "$profile"
  echo "==> Linux build ${1:-kernel} ($profile) with $toolchain"
  (cd "$core" && UNIXNU_TOOLCHAIN="$toolchain" ./unixnu build "${@:-kernel}" -D "$repo")
}

case "${1:-}" in
  install) shift; cmd_install "${1:-}" ;;
  check) cmd_check ;;
  build) shift; cmd_build "${1:-}" "${@:2}" ;;
  -h|--help|help|'') usage ;;
  *) echo "linux-runner: unknown command: $1" >&2; usage; exit 2 ;;
esac
