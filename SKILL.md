---
name: oversight
description: >-
  Make a hardened Android app's HTTPS traffic interceptable in an intercepting
  proxy (Burp, Caido, or mitmproxy) for AUTHORIZED security testing, then hunt
  API logic bugs. Defeats the four things that normally block a mobile MITM:
  certificate trust (user vs system vs APEX store, by Android version),
  certificate pinning, PairIP / anti-tamper, and anti-bot TLS fingerprinting
  (JA3/JA4 + HTTP/2, e.g. Cloudflare). Use this whenever someone wants to
  intercept, MITM, proxy, decrypt, or inspect an Android app's API traffic,
  set up Burp or Caido for a mobile app, bypass SSL pinning, get an APK's
  requests into a proxy, or test a mobile app in a bug-bounty or pentest
  engagement - even when they only say "I can't see the app's traffic", "the
  app won't work through my proxy", or "the app shows a network error with the
  proxy on".
license: MIT
---

# oversight

See everything the app is trying to hide. This skill takes an Android app from
*"opaque, won't talk through my proxy"* to *"clean, decrypted, modifiable
traffic in my proxy"*, then points at the bug classes worth testing once you're
inside.

The name is the method: a hardened app stays safe only as long as something
goes unwatched - an overlooked trust gap, an unpinned client, a type confusion
the server never re-checks. Oversight is spotting the one thing everyone else
missed.

## Authorized use only

Interception, repackaging, and pinning / anti-tamper bypass are intrusive and,
in many places, regulated. Only run this against an app you are **authorized**
to test: your own app, a lab build, or a target inside a bug-bounty or pentest
scope you have confirmed. If the scope is unknown or the target looks like a
third party's production app, **stop and ask the user to confirm authorization**
before touching it. See `DISCLAIMER.md`. Never exfiltrate real user data found
in intercepted traffic, and treat any captured tokens or PII as sensitive.

## Operating principles

- **Detect, don't interrogate.** Each phase inspects the environment first
  (`scripts/preflight.sh`) and only asks the user when something genuinely can't
  be determined - which proxy to use if none is running, or which of several
  devices to target.
- **Print before you run.** The bundled scripts print their plan and change
  nothing by default; they act only when re-run with an explicit `--run` flag.
  Show the user what a step will do to their device before doing it.
- **Nothing fetched at runtime.** Every script here is in this repo and
  auditable. This skill never pulls and executes third-party code from the
  network (no `frida --codeshare`, no `curl | sh`). If a tool is missing, it
  tells the user how to install it rather than doing it silently.
- **Least damage first.** Prefer a static, rootless patch or a user-cert trust
  change over rooting and system modification when both reach the goal.
- **Load references lazily.** Read only the `references/` file for the phase
  you're in. Each is short and self-contained.

## Workflow

Run the phases in order. Stop as soon as traffic is decrypting - you don't need
every phase for every app (a non-pinned app may need only Phase 0-1).

### Phase 0 - Triage (always first)

Fingerprint the environment and the target so later phases take the shortest
path. Run the preflight, then read `references/00-triage.md` to turn the output
into a plan.

```sh
sh scripts/preflight.sh                 # Linux/macOS/Git-Bash
# or on Windows PowerShell:
#   pwsh scripts/preflight.ps1
sh scripts/detect_protections.sh --apk <app.apk>   # or --dir <decoded_apk/>
```

Don't have the APK yet? `references/00-triage.md` ("Get the APK") covers pulling
it off the device or installing it onto an emulator, split APKs included.

Determine, in order: **proxy tool** (Burp / Caido / mitmproxy - take what's
listening), **device** (physical vs emulator), **root status**, **Android SDK
version**, and **app protections** (pinning / PairIP / anti-bot). Write these
down; every later decision branches on them.

### Phase 1 - Proxy + certificate trust

Get the app's TLS decrypting at all. Point the device at the proxy and make the
device (or the app) trust the proxy's CA.

- Proxy listener + CA export + upstream config → `references/proxy-setup.md`
- Where the CA has to live (the version matrix is the crux here) →
  `references/cert-stores.md`
- Device-specific proxy + persistence → `references/device-physical.md` or
  `references/device-emulator.md`

If the app now shows plaintext in the proxy, skip to Phase 4. If it throws a TLS
error, it's pinning → Phase 2.

### Phase 2 - Pinning & anti-tamper

Defeat an app that refuses the proxy CA.

- Pinning: static rootless patch vs dynamic (Frida/objection), and the
  Flutter / React-Native / NDK special cases → `references/pinning-bypass.md`
- PairIP / integrity checks that re-break a patched or re-signed app →
  `references/pairip-antitamper.md`

### Phase 3 - Anti-bot / TLS fingerprinting

If the handshake now works but the API returns `403`/challenge pages (and a
browser from the same IP is fine), the edge is fingerprinting the client's TLS
(JA3/JA4) and HTTP/2, not checking auth. → `references/cloudflare-tls-bypass.md`

### Phase 4 - Verify

Confirm you have real, decrypted, authenticated traffic - not just *some* 200s.
→ `references/verification.md`

### Phase 5 - Hunt

Now that you can see and modify requests, test the API where mobile backends
tend to be weakest. → `references/test-methodology.md`

## When something breaks

Reboots dropping your cert, SELinux flipping back to enforcing, Frida version
mismatches, anti-bot cookies, Windows shell path mangling, and other recurring
traps → `references/troubleshooting.md`.
