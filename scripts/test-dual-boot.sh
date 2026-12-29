#!/usr/bin/env bash
# Offline only. Use a fake fastboot and disposable images.
set -euo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
export FASTBOOT="$tmp/fastboot" LOG="$tmp/log"
cat > "$FASTBOOT" <<'MOCK'
#!/usr/bin/env bash
set -eu
if [ "$1" = devices ]; then echo "test fastboot"; exit 0; fi
[ "$1" = -s ] && [ "$2" = test ] || exit 2
shift 2
case "$1" in
  getvar)
    case "$2" in
      product) value=uke ;;
      current-slot)
        value="$CURRENT"
        if grep -qx 'set_active b' "$LOG"; then value="$AFTER"; fi ;;
      slot-successful:a) value="$SUCCESS" ;;
      unlocked) value="$UNLOCKED" ;;
      partition-size:*) value=0x6000000 ;;
      *) exit 2 ;;
    esac
    echo "$2: $value" >&2
    if [ "$2" = "$FAIL_VAR" ]; then exit 1; fi ;;
  flash|set_active) echo "$1 $2" >> "$LOG" ;;
  reboot) echo reboot >> "$LOG" ;;
  *) exit 2 ;;
esac
MOCK
chmod +x "$FASTBOOT"
printf SHNGROOT > "$tmp/userdata-root.img"
printf boot > "$tmp/boot.img"
printf vendor > "$tmp/vendor_boot.img"
export CURRENT=a SUCCESS=yes UNLOCKED=yes AFTER=b FAIL_VAR=''
unset FB_SERIAL
run_flash() {
  : > "$LOG"
  "$repo/scripts/dual-boot.sh" flash --images "$tmp" --yes --reboot > "$tmp/output" 2>&1
}
reject() {
  if run_flash || [ -s "$LOG" ]; then
    echo "unsafe flash accepted or wrote to device ($1)" >&2
    cat "$tmp/output" "$LOG" >&2
    exit 1
  fi
}
CURRENT=b reject "B active"
CURRENT='' reject "slot unknown"
SUCCESS=no reject "A unsuccessful"
SUCCESS='' reject "A unknown"
UNLOCKED=no reject locked
UNLOCKED='' reject "unlock unknown"
FAIL_VAR=unlocked reject "failed getvar despite valid-looking output"
: > "$tmp/boot.img"
reject "empty boot"
printf boot > "$tmp/boot.img"
: > "$tmp/vendor_boot.img"
reject "empty vendor"
printf vendor > "$tmp/vendor_boot.img"
printf '%s\n' 'flash boot_b' 'flash vendor_boot_b' 'flash unixnu' 'set_active b' > "$tmp/expected"
if AFTER=a run_flash; then echo 'failed to detect wrong selected slot' >&2; exit 1; fi
diff -u "$tmp/expected" "$LOG"
run_flash
echo reboot >> "$tmp/expected"
diff -u "$tmp/expected" "$LOG"
echo 'dual-boot flash mock checks passed'
