# PairIP / anti-tamper

PairIP is Google Play's application-integrity protection. The goal here is to
**understand and detect** it so you know why interception breaks, not to ship a
turnkey protection remover (that veers into license-bypass territory and is out
of scope for authorized API testing).

## What it is

- A native library, `libpairipcore.so`, plus generated Java/VM stubs. The real
  logic runs in a bytecode VM inside the native lib (`executeVM`), so stripping
  Java checks alone does nothing, the native layer holds the integrity and
  signature verification.
- It validates the app's **signature and integrity at runtime**. That is why a
  re-signed or repackaged APK (your static pinning patch) can launch and then
  die, crash, or silently refuse to function: PairIP noticed the tamper.

## Detect it

`scripts/detect_protections.sh` flags `libpairipcore.so` in the APK. Also look
for a `pairip`-named application class in the manifest and VM-stub smali.

## Implications for your workflow

- **Prefer not to repackage.** On a PairIP app, lean on the **dynamic** route:
  rooted device plus Frida/objection for pinning, and a system/APEX cert
  (`cert-stores.md`), so the on-disk APK stays original and integrity checks
  pass. This is usually the path of least resistance.
- If you must run a patched build for research, expect to also neutralize the
  integrity check at runtime (for example, hook or trace `executeVM`), and
  understand this is reverse-engineering of a protection, keep it within
  authorized scope.
- The install being a sideloaded (non-Play) build matters: a later reinstall
  from the Play Store replaces your working build with the stock one and brings
  protections back. Keep your working APK backed up.

## Background (for understanding, not tooling)

Public research on the PairIP VM and `libpairipcore.so` internals exists if you
need to go deep. Reference the concept, not a "remove protection" script, this
skill does not bundle one.
