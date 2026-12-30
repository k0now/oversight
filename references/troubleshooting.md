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

## Windows / Git Bash path mangling

MSYS (Git Bash) rewrites `/data/local/tmp/...`, `openssl -subj`, and adb remote
paths into Windows paths, breaking commands. Prefix with `MSYS_NO_PATHCONV=1`,
or use Windows-style local paths and pass remote paths carefully. `$pid` is a
read-only variable in PowerShell; use another name.

## Untrusted APK hygiene

Treat any downloaded/extracted APK as untrusted input: keep it in its own empty
directory, keep your scripts elsewhere, and pass paths as arguments. Don't run
an interpreter or build tool from inside the extracted directory.
