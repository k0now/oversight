# Troubleshooting

Recurring traps, with the fix.

## Cert works, then stops after a reboot (rooted)

A system/APEX cert installed over a `tmpfs` mount is not persistent. A reboot
drops the mount **and** flips SELinux back to enforcing. Re-run
`scripts/inject_cert.sh --run`. A framework restart (`adb shell stop; adb shell
start`) is enough for apps to pick up a freshly re-mounted store and is faster
than a full reboot. For permanence, package the mount as a Magisk module.

## SELinux denials during injection

If `chcon` / mount fails or apps still don't see the cert, set permissive for
the session: `adb shell setenforce 0` (requires root). Remember this also resets
on reboot.

## APEX store (API 34+) specifics

The system path `/system/etc/security/cacerts` is no longer authoritative on
API 34+. You must mount over `/apex/com.android.conscrypt/cacerts`, copy the
existing system certs in *plus* your CA, and relabel. The bundled script does
this; if you do it by hand, copying only your CA (without the existing ones)
breaks TLS for everything else.

## Frida: app crashes or server won't attach

`frida-server` on the device must match the client `frida-tools` version
exactly. Version skew is the usual cause. Also, Frida 17 changed APIs that broke
older scripts; if a universal script misbehaves, check its target Frida version.

## Anti-bot works in the browser but not via a script

The proxy's **in-process** HTTP sender (an extension's client, a Montoya/plugin
`sendRequest`) may bypass the configured **upstream** proxy, so it never hits
your `curl_cffi` chain and gets `403`'d. Route test requests through the proxy
**listener** instead (e.g. `curl -x http://127.0.0.1:<listener-port> ...`).

## `__cf_bm` / anti-bot cookies

Cloudflare's `__cf_bm` cookie is short-lived (~30 min). The `curl_cffi` chain
handles the TLS layer, but if you replay old captured requests by hand, a stale
cookie can cause intermittent `403`s. Let the app or the chain fetch fresh ones.

## Vendor ROM quirks (MIUI / HyperOS, ColorOS, etc.)

Heavily-skinned ROMs break proxying in ways stock Android doesn't:

- **Proxy silently ignored.** Some builds don't honor the per-Wi-Fi manual proxy
  reliably. Fix by forcing a global proxy over adb:
  `adb shell settings put global http_proxy <host>:<port>` (clear with
  `adb shell settings put global http_proxy :0`). As a fallback, drive all
  traffic through the proxy with a transparent redirector (tun/VPN-based) instead
  of the OS proxy setting.
- **"Always-on VPN" / private DNS fights the proxy.** If a VPN-based capture app
  won't hold, check Settings and disable always-on VPN and Private DNS first.
- **Buried toggles.** The developer-options switch you need (e.g. "Disable
  permission monitoring", "Turn off MIUI optimization") is often hidden; set it
  from adb when the UI won't cooperate.
- **Battery "optimization" kills frida-server / your agent.** Exempt the shell
  or your tooling from aggressive background killing, or keep the session active.

These are environment problems, not app problems: confirm with a plain browser on
the device going through the proxy before blaming the target.

## Windows / Git Bash path mangling

MSYS (Git Bash) rewrites `/data/local/tmp/...`, `openssl -subj`, and adb remote
paths into Windows paths, breaking commands. Prefix with `MSYS_NO_PATHCONV=1`,
or use Windows-style local paths and pass remote paths carefully. `$pid` is a
read-only variable in PowerShell; use another name.

## Untrusted APK hygiene

Treat any downloaded/extracted APK as untrusted input: keep it in its own empty
directory, keep your scripts elsewhere, and pass paths as arguments. Don't run
an interpreter or build tool from inside the extracted directory.
