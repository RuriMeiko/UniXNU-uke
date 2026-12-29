#!/usr/bin/env bash
# UKE dual-boot helper: keep Android/HyperOS on slot A + userdata and install iPadOS on
# slot B + the `unixnu` partition carved from the tail of Android's userdata.
#
# TWRP commands wrap ../UniXNU/scripts/dual_sys/partition.py (root ADB, decrypted /data).
# Fastboot commands only write boot_b, vendor_boot_b and unixnu; boot_a, vendor_boot_a and
# userdata (Android) are never touched, so rollback is `fastboot set_active a`.
set -euo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
core="${UNIXNU_CORE:-$repo/../UniXNU}"

usage() {
  cat <<'USAGE'
Usage: scripts/dual-boot.sh <command> [options]

Commands:
  helper   [--output FILE] [--cc CC]        Build static aarch64 f2fs-shrink in build/dual-boot/
  inspect  [--serial SERIAL]                Show TWRP device/GPT via ADB (no writes)
  plan     [--size-gib 64] [--output DIR]   Plan userdata split -> unixnu, save GPT backup
  apply    [--size-gib 64] [--output DIR]   Apply the split in TWRP (asks for confirmation)
  verify   --plan DIR/plan.json             Verify GPT + F2FS after TWRP restarts
  geometry --plan DIR/plan.json             Print board.toml [userdata] geometry for unixnu
  flash    [--images DIR] [--boot FILE] [--vendor-boot FILE] [--root FILE]
           [--serial SERIAL] [--yes] [--reboot]
                                            Write ONLY boot_b, vendor_boot_b, unixnu; set_active b
  boot     <a|b> [--serial SERIAL] [--no-reboot]
                                            Select slot and reboot (a = Android, b = iPadOS)
  android  [--serial SERIAL]                Alias for: boot a
  ipados   [--serial SERIAL]                Alias for: boot b
  status                                   Show fastboot/ADB devices and current slot

Environment:
  UNIXNU_CORE   UniXNU core checkout (default: ../UniXNU)
  ADB           adb executable (default: adb)
  FASTBOOT      fastboot executable (default: fastboot)
USAGE
}

die() { echo "dual-boot: $*" >&2; exit 1; }
need_core() {
  [ -f "$core/scripts/dual_sys/partition.py" ] || die "missing $core/scripts/dual_sys/partition.py (set UNIXNU_CORE)"
}

fb() {
  local -a args=()
  local fastboot="${FASTBOOT:-fastboot}"
  if [ -n "${FB_SERIAL:-}" ]; then
    args=(-s "$FB_SERIAL")
  fi
  command -v "$fastboot" >/dev/null 2>&1 || die "missing $fastboot (install Android platform-tools)"
  "$fastboot" "${args[@]}" "$@"
}

fb_getvar() {
  local name="$1" output value
  output="$(fb getvar "$name" 2>&1)" || die "fastboot getvar $name failed"
  value="$(printf '%s\n' "$output" | sed -n "s/^$name: //p" | tr -d '\r')"
  printf '%s' "$value"
}

require_fastboot_device() {
  command -v "${FASTBOOT:-fastboot}" >/dev/null 2>&1 || die "missing ${FASTBOOT:-fastboot} (install Android platform-tools)"
  local devices
  devices="$(fb devices 2>/dev/null | awk 'NF { print $1 }')"
  [ -n "$devices" ] || die "no fastboot device; enter fastboot (Power + Volume Down) and connect USB"
  if [ -n "${FB_SERIAL:-}" ]; then
    printf '%s\n' "$devices" | grep -qx "$FB_SERIAL" || die "fastboot serial $FB_SERIAL not found"
  else
    [ "$(printf '%s\n' "$devices" | grep -c .)" = 1 ] || die "multiple fastboot devices; use --serial SERIAL"
    FB_SERIAL="$devices"
  fi
}

cmd_helper() {
  local output="$repo/build/dual-boot/f2fs-shrink" cc="${CC:-aarch64-linux-gnu-gcc}"
  while [ $# -gt 0 ]; do
    case "$1" in
      --output) output="$2"; shift 2 ;;
      --cc) cc="$2"; shift 2 ;;
      -h|--help) usage; exit 0 ;;
      *) die "helper: unknown option $1" ;;
    esac
  done
  command -v "$cc" >/dev/null 2>&1 || die "missing $cc (aarch64 Linux cross compiler)"
  need_core
  mkdir -p "$(dirname "$output")"
  "$cc" -static -O2 -Wall -Wextra -Werror "$core/scripts/dual_sys/f2fs-shrink.c" -o "$output"
  echo "built $output"
}

partition_cmd() {
  local command="$1"; shift
  local adb="${ADB:-adb}" serial="${ADB_SERIAL:-}" size="${SIZE_GIB:-64}" output="${OUTPUT_DIR:-}"
  local -a extra=()
  while [ $# -gt 0 ]; do
    case "$1" in
      --adb) adb="$2"; shift 2 ;;
      --serial|--adb-serial) serial="$2"; shift 2 ;;
      --size-gib) size="$2"; shift 2 ;;
      --output) output="$2"; shift 2 ;;
      --plan) extra+=(--plan "$2"); shift 2 ;;
      --helper) extra+=(--helper "$2"); shift 2 ;;
      -h|--help) usage; exit 0 ;;
      *) die "$command: unknown option $1" ;;
    esac
  done
  need_core
  local -a args=("$command" --adb "$adb")
  [ -n "$serial" ] && args+=(--serial "$serial")
  case "$command" in
    inspect) ;;
    plan|apply)
      [ -n "$output" ] || output="$repo/build/dual-boot/$command"
      [ -n "$size" ] || die "$command: --size-gib is required"
      local helper="${HELPER:-$repo/build/dual-boot/f2fs-shrink}"
      [ -f "$helper" ] || die "missing $helper; run scripts/dual-boot.sh helper first"
      args+=(--size-gib "$size" --helper "$helper" --output "$output")
      ;;
    verify) [ ${#extra[@]} -gt 0 ] || die "verify requires --plan DIR/plan.json" ;;
  esac
  args+=("${extra[@]}")
  exec python3 "$core/scripts/dual_sys/partition.py" "${args[@]}"
}

cmd_geometry() {
  local plan=""
  while [ $# -gt 0 ]; do
    case "$1" in
      --plan) plan="$2"; shift 2 ;;
      -h|--help) usage; exit 0 ;;
      *) die "geometry: unknown option $1" ;;
    esac
  done
  [ -n "$plan" ] && [ -f "$plan" ] || die "geometry requires --plan DIR/plan.json"
  python3 - "$plan" <<'PY'
import json, sys
p = json.load(open(sys.argv[1], encoding='utf-8'))
l = p['layout']
print(f"# planned from {sys.argv[1]}")
print(f"# Android userdata: LBA {l['userdata_start']:#x}..{l['userdata_end']:#x} "
      f"({l['new_userdata_bytes'] / (1 << 30):.3f} GiB)")
print(f"# unixnu: LBA {l['unixnu_start']:#x}..{l['unixnu_end']:#x} "
      f"({l['unixnu_bytes'] / (1 << 30):.3f} GiB), trailing gap {l['tail_gap_bytes']} B")
print('partition = "unixnu"')
print(f"first_lba = {l['unixnu_start']:#x}")
print(f"last_lba = {l['unixnu_end']:#x}")
print("lba_bytes = 4096")
PY
}

parse_size() {
  python3 - "$1" <<'PY'
import sys
s = sys.argv[1].strip().lower()
try:
    n = int(s, 0)
except ValueError:
    sys.exit(2)
print(n)
PY
}

cmd_flash() {
  local images="$repo/build/dual-boot/images" boot="" vendor="" root="" slot="b"
  local yes=0 reboot=0
  while [ $# -gt 0 ]; do
    case "$1" in
      --images) images="$2"; shift 2 ;;
      --boot) boot="$2"; shift 2 ;;
      --vendor-boot) vendor="$2"; shift 2 ;;
      --root) root="$2"; shift 2 ;;
      --serial) FB_SERIAL="$2"; shift 2 ;;
      --slot) slot="$2"; shift 2 ;;
      --yes) yes=1; shift ;;
      --reboot) reboot=1; shift ;;
      -h|--help) usage; exit 0 ;;
      *) die "flash: unknown option $1" ;;
    esac
  done
  [ "$slot" = b ] || die "dual-boot keeps Android on slot a and flashes iPadOS to slot b (got --slot $slot)"
  [ -n "$boot" ] || boot="$images/boot.img"
  [ -n "$vendor" ] || vendor="$images/vendor_boot.img"
  [ -n "$root" ] || root="$images/userdata-root.img"
  local file
  for file in "$boot" "$vendor" "$root"; do
    [ -f "$file" ] || die "missing image $file"
    [ -s "$file" ] || die "empty image $file"
  done
  head -c8 "$root" | grep -q '^SHNGROOT$' || die "$root is not an SHNGROOT root image"
  require_fastboot_device
  local product
  product="$(fb_getvar product)"
  [ "$product" = uke ] || [ "$product" = ukee ] || die "unexpected fastboot product '$product' (expected uke)"
  [ "$(fb_getvar unlocked)" = yes ] || die "bootloader unlock not confirmed"
  [ "$(fb_getvar current-slot)" = a ] || die "Android slot a must be active before writing slot b"
  [ "$(fb_getvar slot-successful:a)" = yes ] || die "slot a has no confirmed successful boot"
  local partition size value
  for partition in boot_b vendor_boot_b unixnu; do
    size="$(fb_getvar "partition-size:$partition")"
    [ -n "$size" ] || die "fastboot did not report partition-size:$partition (is the unixnu split applied?)"
    value="$(parse_size "$size")" || die "cannot parse partition-size:$partition '$size'"
    case "$partition" in
      boot_b) file="$boot" ;;
      vendor_boot_b) file="$vendor" ;;
      unixnu) file="$root" ;;
    esac
    local actual
    actual="$(stat -c %s "$file" 2>/dev/null || stat -f %z "$file")"
    [ "$actual" -le "$value" ] || die "$file ($actual B) exceeds $partition ($value B)"
    echo "$partition: image $actual B / partition $value B"
  done
  echo "Images:"
  sha256sum "$boot" "$vendor" "$root" 2>/dev/null || shasum -a 256 "$boot" "$vendor" "$root"
  echo "Will write ONLY boot_b, vendor_boot_b, unixnu; keep boot_a/vendor_boot_a/userdata untouched."
  if [ "$yes" != 1 ]; then
    local answer
    read -r -p "Flash iPadOS to slot b + unixnu? [y/N] " answer || answer=""
    case "$answer" in y|Y|yes|YES) ;; *) echo "cancelled"; return 0 ;; esac
  fi
  fb flash boot_b "$boot"
  fb flash vendor_boot_b "$vendor"
  fb flash unixnu "$root"
  fb set_active b
  [ "$(fb_getvar current-slot)" = b ] || die "slot b activation unconfirmed; check slots before rebooting"
  echo "current-slot: b"
  echo "Rollback to Android: scripts/dual-boot.sh boot a  (fastboot set_active a; fastboot reboot)"
  if [ "$reboot" = 1 ]; then fb reboot; fi
}

cmd_boot() {
  local slot="" no_reboot=0
  while [ $# -gt 0 ]; do
    case "$1" in
      a|b) slot="$1"; shift ;;
      --serial) FB_SERIAL="$2"; shift 2 ;;
      --no-reboot) no_reboot=1; shift ;;
      -h|--help) usage; exit 0 ;;
      *) die "boot: unknown argument $1" ;;
    esac
  done
  [ -n "$slot" ] || die "boot requires slot a or b"
  require_fastboot_device
  fb set_active "$slot"
  echo "current-slot: $(fb_getvar current-slot)"
  if [ "$no_reboot" = 0 ]; then fb reboot; fi
}

cmd_status() {
  echo "repo: $repo"
  echo "core: $core"
  echo "adb devices:"; adb devices -l 2>/dev/null || true
  if command -v "${FASTBOOT:-fastboot}" >/dev/null 2>&1; then
    echo "fastboot devices:"; "${FASTBOOT:-fastboot}" devices 2>/dev/null || true
  else
    echo "fastboot: ${FASTBOOT:-fastboot} not found"
  fi
}

cmd="${1:-}"; [ -n "$cmd" ] || { usage; exit 2; }; shift
case "$cmd" in
  helper) cmd_helper "$@" ;;
  inspect) partition_cmd inspect "$@" ;;
  plan) partition_cmd plan "$@" ;;
  apply) partition_cmd apply "$@" ;;
  verify) partition_cmd verify "$@" ;;
  geometry) cmd_geometry "$@" ;;
  flash) cmd_flash "$@" ;;
  boot) cmd_boot "$@" ;;
  android) cmd_boot a "$@" ;;
  ipados) cmd_boot b "$@" ;;
  status) cmd_status ;;
  -h|--help|help) usage ;;
  *) echo "dual-boot: unknown command $cmd" >&2; usage >&2; exit 2 ;;
esac
