# Anti-bot / TLS fingerprint bypass

Symptom: the TLS handshake succeeds and you see traffic, but the target API
returns `403` or an anti-bot challenge page, while a real browser from the same
IP works fine. The edge (Cloudflare, Akamai, DataDome, etc.) is fingerprinting
the **client**, not checking auth.

## Why it happens

Anti-bot providers fingerprint two layers at once:

1. The **TLS ClientHello** (JA3 / JA4): cipher suites, extensions, curves, order.
2. The **HTTP/2** fingerprint: SETTINGS frame values, header order, priority.

When your proxy (Burp/Caido/mitmproxy) re-originates the request, its TLS+H2
stack looks nothing like a browser, so it gets blocked. A proxy-side **user
agent** header change does not help: the fingerprint is below HTTP.

**A JA3-only spoof is not enough.** Tools that only rewrite the ClientHello (some
Burp TLS extensions) can still be blocked, because the HTTP/2 fingerprint gives
it away. You need a client that replays a real browser's **full** TLS+H2 stack.

## The fix: full impersonation upstream

Chain your proxy to a local `mitmproxy` whose addon re-issues the target host's
requests through `curl_cffi` (a binding over curl-impersonate that reproduces a
real Chrome TLS+H2 fingerprint):

```
app -> proxy (Burp/Caido: decrypt + modify) -> mitmproxy (bundled addon)
     -> curl_cffi (Chrome impersonation) -> origin   => 200
```

Setup:

```sh
pip install mitmproxy curl_cffi
OVERSIGHT_TARGET_HOSTS="api.example.com" \
  mitmdump -p 8889 -s scripts/cf_addon.py --set block_global=false
```

Then set your proxy's **upstream** to `http://127.0.0.1:8889`, scoped to the
target host (`proxy-setup.md`, section 4). The addon only re-issues requests to
hosts in `OVERSIGHT_TARGET_HOSTS`; everything else passes straight through, so the
rest of the app is undisturbed.

### Wiring it in Burp (exact settings)

- **Settings → Network → Connections → Upstream proxy servers → Add.**
  Destination host: the target (e.g. `api.example.com`) or `*` if you keep the
  scope in the addon. Proxy host `127.0.0.1`, port `8889`. Leave auth empty.
- Scope the rule to the target host so Burp's own traffic (update checks, other
  domains) doesn't get funneled through the addon.
- The upstream is applied to requests Burp **forwards** - i.e. traffic coming in
  through the Proxy listener. Burp's in-process senders (Repeater is fine;
  extensions/Montoya `sendRequest` may not be) can skip it, which is why you
  verify through the listener with `curl -x` below.
- Caido: same idea under its forwarding/upstream settings; mitmproxy-as-upstream
  for another mitmproxy uses `--mode upstream:http://127.0.0.1:8889`.

Verify with a request *through the proxy listener* (not the proxy's in-process
sender, which may bypass the upstream):

```sh
curl -sk -x http://127.0.0.1:<proxy-port> https://api.example.com/<path> -o /dev/null -w "%{http_code}\n"
```

A `200` with real JSON means the chain works.

## Simpler alternative (with a caveat)

A Burp TLS extension that spoofs JA3 natively is quicker to set up and may be
enough against weaker configs. But it is **TLS-only**: if the edge also checks
HTTP/2, it will still block you. Reach for the `curl_cffi` chain when JA3 alone
fails.

## What this does NOT solve

TLS/H2 impersonation defeats passive fingerprinting only. It does **not** solve
an interactive JavaScript challenge or CAPTCHA/Turnstile (those need a real
browser running JS). If you hit one of those, this is the wrong layer.
