# Android certificate trust - the version matrix

This is the #1 reason a correctly-installed CA is still ignored. Pick the store
by Android version and root status.

## The rule

| Android (API) | Where a non-pinned app looks | What you do |
|---|---|---|
| ≤ 6 (≤23) | user **and** system store trusted | user cert is enough |
| 7–13 (24–33) | **system** store by default; user store only if the app opts in via `network_security_config` | rooted → inject into `/system/etc/security/cacerts`; non-rooted → static-patch the app to trust user certs |
| 14+ (34+) | **APEX** store `/apex/com.android.conscrypt/cacerts/` (system path is no longer authoritative) | rooted → inject into the APEX store (see below); non-rooted → static patch |

**Why user certs stopped working:** since Android 7, apps only trust the user
(CA) store if their `network_security_config` explicitly allows it. Most don't.
So on a modern device you either make the app trust user certs (patch) or put
the CA in the system/APEX store (root).

## Rooted: inject with the bundled script

`scripts/inject_cert.sh` detects the SDK, picks the right store (system vs
APEX), hashes the cert to Android's expected filename
(`openssl x509 -subject_hash_old`), and installs it. It **prints the plan and
does nothing** until you add `--run`.

```sh
sh scripts/inject_cert.sh --cert ca.pem --serial <device>        # dry run
sh scripts/inject_cert.sh --cert ca.pem --serial <device> --run  # execute
```

### APEX specifics (API 34+)

The APEX cacerts dir is read-only and backed by an APEX mount. The injection
mounts a `tmpfs` over `/apex/com.android.conscrypt/cacerts`, copies the existing
system certs **plus** your CA into it, relabels with the right SELinux context,
and restarts the framework so zygote re-forks and apps see the new store.
Caveats (SELinux, reboot): `troubleshooting.md`.

## Shortcut: a writable-system emulator (avoids APEX entirely)

If you can run the target on an emulator, you can sidestep the whole APEX dance.
Create an AVD on **API 33 or lower** with a **Google APIs** image (not "Google
Play" - a Play image has `adb root` locked). Then:

```sh
emulator -avd <name> -writable-system   # boot with a writable /system
adb root && adb remount
adb push <hash>.0 /system/etc/security/cacerts/   # same x509_subject_hash_old name
adb shell chmod 644 /system/etc/security/cacerts/<hash>.0
adb reboot
```

Pre-APEX (≤ API 33) the system store is still authoritative, so the cert is
trusted system-wide with no tmpfs mount or SELinux relabel.

**ABI gotcha:** an app shipped arm64-only won't install on an x86/x86_64
emulator. Use an **arm64 system image** (or an ARM-capable image on Apple
silicon) so the target actually runs. Pairing an older API level with an ARM
image is often the quickest path to a modifiable store for a stubborn app.

## Non-rooted: trust via the app itself

No system store access → make the target app trust user certs by editing its
`network_security_config` and re-signing, or use a repackaging tool. This is a
Phase-2 static patch → `pinning-bypass.md`.
