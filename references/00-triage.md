# Phase 0 - Triage

Turn `scripts/preflight.sh` + `scripts/detect_protections.sh` output into a
plan. Decide five things; every later phase branches on them.

## 1. Proxy tool

Take whatever is already listening - don't impose one.

| Signal | Tool | Notes |
|---|---|---|
| Listener on `8080`/`8081` + Java process | Burp | default CA at *Proxy → Options → Import/Export CA* |
| Listener on `8080` + `caido` process | Caido | CA under *Settings → Intercept* |
| Listener on `8080`/`8889` + `mitmproxy`/`mitmdump` | mitmproxy | CA at `~/.mitmproxy/mitmproxy-ca-cert.cer` |

If nothing is listening, ask the user which proxy to start. Full setup per tool:
`proxy-setup.md`.

## 2. Device: physical vs emulator

`adb shell getprop ro.boot.qemu` → `1` (or `ro.kernel.qemu=1`, or an AVD-style
`ro.product.model`) means **emulator**. A real serial and real hardware props
mean **physical**. This decides how you root, how you set the proxy, and what
survives a reboot → `device-emulator.md` / `device-physical.md`.

## 3. Root status

- `adb root` returns "running as root" → rooted (usually emulator / userdebug).
- `adb shell su -c id` → `uid=0` → rooted (physical with Magisk).
- Neither → **non-rooted**. You cannot touch the system/APEX trust store, so
  pinning work goes the **static-patch** route (`pinning-bypass.md`).

## 4. Android SDK version

`adb shell getprop ro.build.version.sdk`. This picks the trust-store strategy
and is the single most common reason a correctly-installed CA is still ignored.
Full matrix: `cert-stores.md`. Key line: **API 34+ uses the APEX conscrypt
store**, not `/system/etc/security/cacerts`.

## 5. App protections

From `detect_protections.sh` on the APK:

| Found | Meaning | Go to |
|---|---|---|
| `libpairipcore.so` | PairIP integrity / anti-tamper | `pairip-antitamper.md` |
| `okhttp3` + `CertificatePinner`, or a custom `network_security_config` with `<pin-set>` | SSL pinning | `pinning-bypass.md` |
| `libflutter.so` | Flutter - pins in the engine, ignores system store | `pinning-bypass.md` (Flutter section) |
| `libreactnativejni.so` | React Native | `pinning-bypass.md` (RN section) |
| API returns `403`/challenge HTML while a browser works | anti-bot TLS fingerprinting | `cloudflare-tls-bypass.md` |

## Output of this phase

A one-line plan, e.g.:

> *Emulator, API 34, rooted, OkHttp pinning + Cloudflare on `api.example.com`.
> Plan: APEX cert inject → Frida unpinning → mitmproxy+curl_cffi upstream →
> verify → hunt.*
