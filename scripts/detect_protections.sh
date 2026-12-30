#!/usr/bin/env sh
# oversight - detect app protections from an APK (or a decoded APK dir).
# Read-only. Prints what it finds so the agent can route Phase 0 (00-triage.md).
#
# Usage:
#   sh detect_protections.sh --apk app.apk
#   sh detect_protections.sh --dir decoded_apk/     (output of: apktool d)

APK=""
DIR=""
while [ $# -gt 0 ]; do
  case "$1" in
    --apk) APK="$2"; shift 2 ;;
    --dir) DIR="$2"; shift 2 ;;
    -h|--help) echo "usage: sh detect_protections.sh --apk <file> | --dir <dir>"; exit 0 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done

has() { command -v "$1" >/dev/null 2>&1; }
hit=0
flag() { echo "  [FOUND] $1"; hit=1; }

echo "== oversight protection scan =="

# ----- from a raw APK (zip listing + strings) ------------------------------
if [ -n "$APK" ]; then
  [ -f "$APK" ] || { echo "error: apk not found: $APK" >&2; exit 2; }
  has unzip || { echo "error: 'unzip' required for --apk" >&2; exit 2; }
  ENTRIES="$(unzip -l "$APK" 2>/dev/null)"

  echo
  echo "[native libraries]"
  printf '%s\n' "$ENTRIES" | grep -i '\.so$' | awk '{print "  " $NF}' | sort -u

  echo
  echo "[protection signals]"
  printf '%s\n' "$ENTRIES" | grep -qi 'libpairipcore\.so' && \
    flag "PairIP (libpairipcore.so) -> pairip-antitamper.md"
  printf '%s\n' "$ENTRIES" | grep -qi 'libflutter\.so' && \
    flag "Flutter (libflutter.so) -> pinning-bypass.md (Flutter section)"
  printf '%s\n' "$ENTRIES" | grep -qi 'libreactnativejni\.so' && \
    flag "React Native -> pinning-bypass.md (RN section)"
  printf '%s\n' "$ENTRIES" | grep -qiE 'res/xml/.*(network|security).*\.xml' && \
    flag "network_security_config present -> inspect for <pin-set> / user trust"

  # peek inside for pinning strings without a full decode
  if has unzip; then
    STR="$(unzip -p "$APK" classes*.dex 2>/dev/null | tr -c '[:print:]' '\n')"
    printf '%s\n' "$STR" | grep -qi 'CertificatePinner' && \
      flag "OkHttp CertificatePinner referenced -> pinning-bypass.md"
    printf '%s\n' "$STR" | grep -qi 'X509TrustManager' && \
      echo "  [note] custom TrustManager strings present (may indicate pinning)"
  fi
fi

# ----- from a decoded dir (apktool output) ---------------------------------
if [ -n "$DIR" ]; then
  [ -d "$DIR" ] || { echo "error: dir not found: $DIR" >&2; exit 2; }
  echo
  echo "[decoded signals]"
  find "$DIR" -iname 'libpairipcore.so' 2>/dev/null | grep -q . && \
    flag "PairIP (libpairipcore.so) -> pairip-antitamper.md"
  find "$DIR" -iname 'libflutter.so' 2>/dev/null | grep -q . && \
    flag "Flutter -> pinning-bypass.md (Flutter section)"
  if grep -rqi 'network_security_config' "$DIR/AndroidManifest.xml" 2>/dev/null; then
    echo "  [note] manifest references a network_security_config"
  fi
  grep -rql '<pin-set' "$DIR" 2>/dev/null | grep -q . && \
    flag "<pin-set> in network_security_config -> pinning-bypass.md"
  grep -rqi 'CertificatePinner' "$DIR" 2>/dev/null && \
    flag "OkHttp CertificatePinner in smali -> pinning-bypass.md"
fi

echo
if [ "$hit" -eq 0 ]; then
  echo "No hard protection signals. If a plain user/system cert still doesn't"
  echo "decrypt, re-check cert-stores.md and look for anti-bot (Phase 3)."
else
  echo "Route each [FOUND] item to its reference file. Pinning + PairIP together:"
  echo "read pairip-antitamper.md first (prefer not to repackage)."
fi
