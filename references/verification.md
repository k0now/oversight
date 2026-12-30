# Phase 4 - Verify

Don't declare victory on *some* 200s. Confirm you have real, decrypted,
authenticated traffic for the target.

## Checklist

1. **Plaintext in the proxy.** The target host's requests show readable
   method/path/body and JSON (or protobuf) responses, not a TLS error and not an
   opaque tunnel.
2. **The right host.** You're looking at the app's API host, not just analytics
   or CDN calls. Filter history by host.
3. **Authenticated.** Requests carry the app's real session token / cookie, and
   responses return account-scoped data (not a logged-out / public view).
4. **Status sanity.** A login / session call returns `200` with a session body.
   A scattering of `401`/`403` on specific endpoints can be normal (permissions),
   but a blanket `403` on everything means Phase 3 isn't done.
5. **Modify path works.** You can edit a request (Repeater / resend) and the
   server acts on the change. If edits are ignored or always `403`, something in
   the chain is bypassing your modify point (e.g. the proxy's in-process sender
   skipping the upstream, `troubleshooting.md`).

## Telltales that pinning still blocks you

- App shows a generic "network error" with the proxy on, nothing in history.
- Proxy logs a TLS alert like `certificate_unknown` / `handshake_failure` for
  the target host. => pinning not fully bypassed, back to Phase 2.

## Record the baseline

Capture one known-good authenticated request/response per key endpoint before
you start tampering. It's your diff baseline for Phase 5 and your proof the
setup works if something regresses mid-session.
