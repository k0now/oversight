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

## Non-rooted: trust via the app itself

No system store access → make the target app trust user certs by editing its
`network_security_config` and re-signing, or use a repackaging tool. This is a
Phase-2 static patch → `pinning-bypass.md`.
