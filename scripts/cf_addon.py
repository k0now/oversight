"""
oversight - generic anti-bot TLS-fingerprint bypass addon for mitmproxy.

Chain:
    app -> front proxy (Burp/Caido: decrypt + modify)
        -> mitmproxy running this addon
        -> curl_cffi (full Chrome TLS + HTTP/2 impersonation)
        -> origin

Why: anti-bot providers fingerprint the TLS ClientHello (JA3/JA4) AND the
HTTP/2 layer. A JA3-only spoof is not enough; curl_cffi replays a real
browser's full stack, so the edge sees "Chrome" instead of "a proxy".

Only requests to hosts in OVERSIGHT_TARGET_HOSTS are re-issued through curl_cffi;
everything else passes straight through so the rest of the app is undisturbed.

Usage:
    pip install mitmproxy curl_cffi
    OVERSIGHT_TARGET_HOSTS="api.example.com,api2.example.com" \
        mitmdump -p 8889 -s cf_addon.py --set block_global=false

Then point the front proxy's UPSTREAM proxy at http://127.0.0.1:8889, scoped
to the same host(s). See references/cloudflare-tls-bypass.md.
"""
import os

from mitmproxy import http

try:
    from curl_cffi import requests as creq
except ImportError as exc:  # pragma: no cover
    raise SystemExit(
        "oversight: curl_cffi is required. Install with: pip install curl_cffi"
    ) from exc

TARGET_HOSTS = {
    h.strip().lower()
    for h in os.environ.get("OVERSIGHT_TARGET_HOSTS", "").split(",")
    if h.strip()
}
IMPERSONATE = os.environ.get("OVERSIGHT_IMPERSONATE", "chrome")

_STRIP_REQ = {"content-length", "accept-encoding", "connection", "proxy-connection"}
_STRIP_RESP = {"content-encoding", "content-length", "transfer-encoding", "connection"}


def request(flow: http.HTTPFlow) -> None:
    if not TARGET_HOSTS:
        return
    if flow.request.pretty_host.lower() not in TARGET_HOSTS:
        return

    req = flow.request
    headers = [(k, v) for k, v in req.headers.items() if k.lower() not in _STRIP_REQ]
    try:
        r = creq.request(
            req.method,
            req.url,
            headers=headers,
            data=req.content if req.content else None,
            impersonate=IMPERSONATE,
            timeout=30,
            allow_redirects=False,
            verify=True,
        )
    except Exception as exc:  # noqa: BLE001 - surface the error to the proxy
        flow.response = http.Response.make(
            502,
            f"oversight cf_addon error: {exc}".encode(),
            {"Content-Type": "text/plain"},
        )
        return

    resp_headers = [
        (k, v) for k, v in r.headers.items() if k.lower() not in _STRIP_RESP
    ]
    flow.response = http.Response.make(r.status_code, r.content, dict(resp_headers))
