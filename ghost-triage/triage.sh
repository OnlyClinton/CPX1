#!/usr/bin/env bash
# CPX / GHOST read-only Ubuntu triage. No installation, config changes,
# network connections, uploads, privileged commands, or disk modifications.
set -u
OUT="$HOME/GHOST-TRIAGE-$(date +%Y%m%d-%H%M%S).txt"
section(){ printf '\n===== %s =====\n' "$1"; }
{
  echo "CPX / GHOST DEVICE TRIAGE"
  echo "Generated: $(date -Is)"
  section "OPERATING SYSTEM"
  cat /etc/os-release 2>/dev/null || true
  uname -a
  section "HARDWARE"
  for f in sys_vendor product_name product_version board_name; do
    [ -r "/sys/class/dmi/id/$f" ] && printf '%s: %s\n' "$f" "$(cat "/sys/class/dmi/id/$f")"
  done
  section "CPU AND MEMORY"
  lscpu 2>/dev/null | grep -E 'Architecture:|Model name:|CPU\(s\):' || true
  free -h 2>/dev/null || true
  section "STORAGE INVENTORY"
  lsblk -o NAME,TYPE,SIZE,MODEL,TRAN,FSTYPE,MOUNTPOINTS 2>/dev/null || true
  section "USB DEVICES"
  lsusb 2>/dev/null || true
  section "PCI DEVICES"
  lspci 2>/dev/null | head -80 || true
  section "NETWORK INTERFACES (NO IP ADDRESSES)"
  ip -brief link 2>/dev/null || true
  nmcli -t -f DEVICE,TYPE,STATE device 2>/dev/null || true
  section "BOOT AND SECURITY"
  if [ -d /sys/firmware/efi ]; then echo "Boot mode: UEFI"; else echo "Boot mode: Legacy/unknown"; fi
  if command -v mokutil >/dev/null 2>&1; then mokutil --sb-state 2>&1; else echo "mokutil unavailable"; fi
  section "FILESYSTEM CAPACITY"
  df -hT 2>/dev/null || true
  section "REMOTE TOOLS (STATUS ONLY)"
  command -v ssh || true
  command -v tailscale || true
  section "RECENT KERNEL ERRORS (LAST BOOT)"
  journalctl -k -b --no-pager -p err 2>/dev/null | tail -60 || echo "Kernel journal unavailable to this user"
  section "END"
} > "$OUT" 2>&1
printf 'GHOST triage complete. Report saved: %s\n' "$OUT"
if command -v xdg-open >/dev/null 2>&1; then xdg-open "$OUT" >/dev/null 2>&1 & fi
