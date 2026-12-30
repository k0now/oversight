# Phase 5 - Hunt

Interception is the means, not the end. Now that you can see and modify every
request, test the API where mobile backends are weakest. Mobile clients are
often thinner than web, so server-side checks are frequently missing.

## Working method

1. **Map.** Drive the app through its features once; let the proxy record the
   API surface. Group by endpoint.
2. **Pick high-value requests.** Anything that reads/writes user data, changes
   state, handles money/permissions, or takes an ID or a role.
3. **For each request, ask "what if I change this?"** and send the variant
   through Repeater. One variable at a time.
4. **Diff** the response against your baseline (`verification.md`). A change in
   status, size, or fields is the signal.

## Bug classes to try (generic)

- **Type confusion / coercion.** Send a value in an unexpected type: a string
  where it wants an int (or the reverse), an array, `null`, `true`, a negative
  or huge number. Backends that silently drop or mishandle the wrong type can
  skip validation, null a field, or crash. (A single mis-typed field can break a
  whole flow.)
- **Mass assignment.** Add fields the client never sends: `"isAdmin":true`,
  `"role":"owner"`, `"userId":"<someone-else>"`, `"price":0`. If the server
  binds them blindly, you just escalated.
- **IDOR / BOLA.** Swap an ID for another user's (`/users/123` -> `/users/124`,
  or an object/order/file id). Read or write what isn't yours. The most common
  and highest-impact mobile API bug.
- **Broken auth / access control.** Drop or tamper the token; replay it; call a
  privileged endpoint as a low-priv user; hit step 3 of a flow without steps
  1-2. Check that server-side authorization matches the client-side gating.
- **Business logic.** Replay a one-time action, reorder a sequence, apply a
  coupon twice, go negative, skip a payment/verification step the UI enforces.
- **Info leak.** Look at what responses over-return: internal flags, other
  users' fields, emails, tokens, debug data. Mobile endpoints often return the
  full object and let the client hide fields.

## Notes

- **Prefer the proxy's own sender / Repeater** for test requests when an anti-bot
  upstream is in play, so requests keep the real TLS fingerprint. A raw
  out-of-band HTTP call will get fingerprinted and `403`'d.
- Keep each finding reproducible: exact request, exact response, and the minimal
  change that triggers it. Report within program scope; never pivot into real
  users' data.
