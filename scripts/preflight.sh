#!/usr/bin/env sh
# oversight - preflight: autodetect the interception environment.
# Read-only. Prints what it finds so the agent can plan Phase 0 (00-triage.md).
#
# Usage: sh preflight.sh [--serial <adb-serial>]

SERIAL=""
while [ $# -gt 0 ]; do
  case "$1" in
    --serial) SERIAL="$2"; shift 2 ;;
    -h|--help) echo "usage: sh preflight.sh [--serial <adb-serial>]"; exit 0 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done

has() { command -v "$1" >/dev/null 2>&1; }

echo "== oversight preflight =="

# --- tools -----------------------------------------------------------------
echo
echo "[tools]"
for t in adb apktool jadx openssl frida objection mitmdump python3 python; do
  if has "$t"; then echo "  ok   $t"; else echo "  MISS $t"; fi
done

# --- listening proxy ports (host side) -------------------------------------
echo
echo "[proxy listeners on host]"
PORTS="8080 8081 8082 8083 8888 8889"
LIST=""
if has ss; then LIST="$(ss -ltnp 2>/dev/null)"
elif has netstat; then LIST="$(netstat -ltnp 2>/dev/null || netstat -an 2>/dev/null)"
elif has lsof; then LIST="$(lsof -iTCP -sTCP:LISTEN -P 2>/dev/null)"
fi
if [ -n "$LIST" ]; then
  for p in $PORTS; do
    if printf '%s\n' "$LIST" | grep -qE "[:.]$p[^0-9]"; then
      echo "  listening: $p"
    fi
  done
else
  echo "  (no ss/netstat/lsof; check your proxy's port manually)"
fi
echo "  hint: Burp 8080/8081, Caido 8080, mitmproxy 8080/8889"

# --- devices ---------------------------------------------------------------
echo
echo "[adb devices]"
if ! has adb; then
  echo "  adb not found - install platform-tools"; exit 0
fi
adb start-server >/dev/null 2>&1
adb devices | sed '1d' | grep -v '^$' | sed 's/^/  /'

DEV="adb"
[ -n "$SERIAL" ] && DEV="adb -s $SERIAL"

# pick the only device if none specified
if [ -z "$SERIAL" ]; then
  COUNT=$(adb devices | sed '1d' | grep -cw device)
  if [ "$COUNT" -gt 1 ]; then
    echo "  >1 device - re-run with --serial <serial> to inspect one"
  fi
fi

prop() { $DEV shell getprop "$1" 2>/dev/null | tr -d '\r'; }

if $DEV shell true >/dev/null 2>&1; then
  echo
  echo "[target device]"
  echo "  sdk        : $(prop ro.build.version.sdk)"
  echo "  release    : $(prop ro.build.version.release)"
  echo "  abi        : $(prop ro.product.cpu.abi)"
  echo "  model      : $(prop ro.product.model)"
  QEMU="$(prop ro.boot.qemu)$(prop ro.kernel.qemu)"
  if [ -n "$QEMU" ] && [ "$QEMU" != "0" ]; then
    echo "  type       : EMULATOR"
  else
    echo "  type       : physical (verify)"
  fi
  # root check
  if $DEV shell 'id' 2>/dev/null | grep -q 'uid=0'; then
    echo "  root       : yes (adb shell is uid=0)"
  elif $DEV shell 'su -c id' 2>/dev/null | grep -q 'uid=0'; then
    echo "  root       : yes (su available)"
  else
    echo "  root       : no (static-patch route for pinning)"
  fi
  SDK="$(prop ro.build.version.sdk)"
  if [ -n "$SDK" ] && [ "$SDK" -ge 34 ] 2>/dev/null; then
    echo "  cert store : APEX (/apex/com.android.conscrypt/cacerts) - see cert-stores.md"
  elif [ -n "$SDK" ] && [ "$SDK" -ge 24 ] 2>/dev/null; then
    echo "  cert store : system (/system/etc/security/cacerts) or static patch"
  else
    echo "  cert store : user store is trusted"
  fi
fi

echo
echo "Next: read references/00-triage.md and turn this into a one-line plan."
