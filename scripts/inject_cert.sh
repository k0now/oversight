#!/usr/bin/env sh
# oversight - inject a proxy CA into an Android device's trust store.
#
# PRINT-BEFORE-RUN: by default this prints the exact plan and changes NOTHING.
# Re-run with --run to execute. Requires root (adb root on an emulator/userdebug
# image, or su via Magisk on a physical device). The cert must be PEM.
#
#   Convert a DER export first:
#     openssl x509 -inform DER -in cacert.der -out ca.pem
#
# Usage:
#   sh inject_cert.sh --cert ca.pem [--serial <adb-serial>]        # dry run
#   sh inject_cert.sh --cert ca.pem [--serial <adb-serial>] --run  # execute
#
# Picks the store by Android version: system store for API 24-33, the APEX
# conscrypt store for API 34+ (mounted over tmpfs). See references/cert-stores.md.

set -eu

CERT=""; SERIAL=""; RUN=0
while [ $# -gt 0 ]; do
  case "$1" in
    --cert) CERT="$2"; shift 2 ;;
    --serial) SERIAL="$2"; shift 2 ;;
    --run) RUN=1; shift ;;
    -h|--help) sed -n '2,20p' "$0"; exit 0 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done
[ -n "$CERT" ] || { echo "error: --cert <ca.pem> required" >&2; exit 2; }
[ -f "$CERT" ] || { echo "error: cert not found: $CERT" >&2; exit 2; }
command -v openssl >/dev/null 2>&1 || { echo "error: openssl required" >&2; exit 2; }
command -v adb >/dev/null 2>&1 || { echo "error: adb required" >&2; exit 2; }

DEV="adb"; [ -n "$SERIAL" ] && DEV="adb -s $SERIAL"

SDK="$($DEV shell getprop ro.build.version.sdk | tr -d '\r')"
HASH="$(openssl x509 -subject_hash_old -noout -in "$CERT")"
FNAME="${HASH}.0"
TMP="/data/local/tmp/oversight-cacerts"

if [ "$SDK" -ge 34 ] 2>/dev/null; then
  STORE="/apex/com.android.conscrypt/cacerts"; MODE="apex"
else
  STORE="/system/etc/security/cacerts"; MODE="system"
fi

echo "== oversight cert injection =="
echo "  cert     : $CERT"
echo "  hash file: $FNAME"
echo "  sdk      : $SDK  ->  mode: $MODE"
echo "  store    : $STORE"
echo

# Build the plan as a list of 'adb' invocations.
plan() {
  cat <<EOF
$DEV root
$DEV shell 'setenforce 0'
$DEV shell 'mkdir -p $TMP'
$DEV push "$CERT" $TMP/$FNAME
EOF
  if [ "$MODE" = "apex" ]; then
    cat <<EOF
$DEV shell 'cp $STORE/* $TMP/ 2>/dev/null; cp /system/etc/security/cacerts/* $TMP/ 2>/dev/null; true'
$DEV shell 'mount -t tmpfs tmpfs $STORE'
$DEV shell 'cp $TMP/* $STORE/'
$DEV shell 'chown root:root $STORE/*; chmod 644 $STORE/*; chcon u:object_r:system_file:s0 $STORE/*'
$DEV shell 'stop; start'   # framework restart so apps re-read the store
EOF
  else
    cat <<EOF
$DEV remount
$DEV shell 'cp $TMP/$FNAME $STORE/$FNAME'
$DEV shell 'chmod 644 $STORE/$FNAME; chown root:root $STORE/$FNAME'
EOF
  fi
}

if [ "$RUN" -eq 0 ]; then
  echo "[dry run] would execute:"
  plan | sed 's/^/  /'
  echo
  echo "Re-run with --run to apply. Note: on a reboot this does NOT persist"
  echo "(tmpfs mount + setenforce reset); re-run after reboot. See troubleshooting.md."
  exit 0
fi

echo "[run] applying..."
$DEV root || true
sleep 1
$DEV shell 'setenforce 0' || echo "  warn: setenforce failed (not root?)"
$DEV shell "mkdir -p $TMP"
$DEV push "$CERT" "$TMP/$FNAME"
if [ "$MODE" = "apex" ]; then
  $DEV shell "cp $STORE/* $TMP/ 2>/dev/null; cp /system/etc/security/cacerts/* $TMP/ 2>/dev/null; true"
  $DEV shell "mount -t tmpfs tmpfs $STORE"
  $DEV shell "cp $TMP/* $STORE/"
  $DEV shell "chown root:root $STORE/* ; chmod 644 $STORE/* ; chcon u:object_r:system_file:s0 $STORE/*"
  $DEV shell "stop; start"
  echo "  done (APEX). Framework restarting; give it a few seconds."
else
  $DEV remount || true
  $DEV shell "cp $TMP/$FNAME $STORE/$FNAME"
  $DEV shell "chmod 644 $STORE/$FNAME ; chown root:root $STORE/$FNAME"
  echo "  done (system store)."
fi
echo "Verify: open the target app and check for plaintext in your proxy (verification.md)."
