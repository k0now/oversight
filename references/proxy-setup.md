# Proxy setup (Burp / Caido / mitmproxy)

The proxy differs in only two things that matter here: **where its CA lives**
and **how you set its upstream proxy** (needed for the anti-bot bypass in
`cloudflare-tls-bypass.md`). Everything else is identical.

## 1. Listener

Bind the proxy on all interfaces so the device can reach it, and note the port.

- **Burp**: *Proxy → Proxy settings → Add* a listener on `0.0.0.0:<port>`.
- **Caido**: *Settings → Listening* / proxy address, bind `0.0.0.0:<port>`.
- **mitmproxy**: `mitmdump -p <port> --listen-host 0.0.0.0`.

Find the host's LAN IP (`ip addr` / `ipconfig`). For an emulator, the host is
reachable at the special address `10.0.2.2` from inside the guest.

## 2. Export the CA certificate

You need it in **PEM** form for Android.

- **Burp**: *Proxy → Proxy settings → Import / Export CA certificate →
  Certificate in DER*. Convert: `openssl x509 -inform DER -in cacert.der -out ca.pem`.
- **Caido**: export the CA from *Settings*, convert to PEM if it's DER.
- **mitmproxy**: already PEM at `~/.mitmproxy/mitmproxy-ca-cert.pem`.

Hand `ca.pem` to `scripts/inject_cert.sh` (system/APEX trust) or install it as a
user cert - see `cert-stores.md` for which one this Android version needs.

## 3. Point the device at the proxy

Per device type: `device-physical.md` (Wi-Fi proxy) or `device-emulator.md`
(`-http-proxy` / `adb` settings).

## 4. Upstream proxy (only for the anti-bot bypass)

When the target is behind TLS-fingerprinting anti-bot, you chain the proxy to a
local `mitmproxy` that re-issues requests via `curl_cffi`
(`cloudflare-tls-bypass.md`). Set the **upstream** to `http://127.0.0.1:8889`,
scoped to the target host only:

- **Burp**: *Settings → Network → Connections → Upstream proxy servers → Add*,
  destination `*.target-host`, host `127.0.0.1`, port `8889`.
- **Caido**: upstream/forwarding proxy in settings, same host:port.
- **mitmproxy** (as the front proxy): `--mode upstream:http://127.0.0.1:8889`.

> **Gotcha:** some proxy APIs report "upstream configured" but write nothing -
> verify by exporting the config, or add the rule in the UI. And a proxy's
> *in-process* request sender (e.g. an extension's HTTP client) may bypass the
> upstream entirely; route test requests through the **listener** instead.
