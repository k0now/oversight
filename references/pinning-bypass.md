# Certificate pinning bypass

Pinning = the app trusts only a specific cert/key, so a trusted proxy CA isn't
enough. Two routes; pick by root status and your tolerance for touching the APK.

## Decision

| Situation | Route |
|---|---|
| Rooted device/emulator, Ok to run an agent | **Dynamic** (Frida / objection) - fastest, nothing to rebuild |
| Non-rooted, or you want a standalone APK | **Static patch** - edit + re-sign the APK |
| App also has PairIP / integrity checks | Static re-sign will be detected → read `pairip-antitamper.md` first |

## Dynamic (Frida / objection)

Requires a rooted device with a matching `frida-server` running, or a gadget.

- objection: `objection -g <package> explore` → `android sslpinning disable`.
- Frida: run a universal unpinning script that hooks the common pinners
  (OkHttp `CertificatePinner.check`, `X509TrustManagerExtensions`,
  Conscrypt `TrustManagerImpl.verifyChain`, `javax.net.ssl` default).

Write/keep your own vetted script in `scripts/` rather than pulling one from a
remote codeshare at runtime. Match `frida-server` to the client version exactly
(version skew is the usual failure - `troubleshooting.md`).

## Static patch (rootless)

1. Decode: `apktool d app.apk -o app_src`.
2. Make the app trust user (and your) CAs: add/replace a
   `res/xml/network_security_config.xml` with a `<trust-anchors>` block that
   includes `<certificates src="user"/>` (and `system`), and reference it from
   `AndroidManifest.xml` (`android:networkSecurityConfig`). Remove any
   `<pin-set>`.
3. If pinning is in code (OkHttp `CertificatePinner`, a custom `TrustManager`),
   patch the smali to no-op the check, or prefer an automated repackager that
   does steps 1-2 for you.
4. Rebuild, zipalign, sign:
   `apktool b`, then `zipalign -p 4`, then `apksigner sign --ks <debug.keystore>`.
   No keystore yet? Make one once:
   `keytool -genkey -v -keystore debug.keystore -alias a -keyalg RSA -validity 10000`.
5. Install the patched APK (`adb install -r`). For a split/XAPK, install the
   whole set with `adb install-multiple`.

### Re-signing split APKs (the usual trap)

A split install (AAB-derived: `base.apk` + `split_config.*.apk`) only works if
**every** split is signed with the **same** key. Android rejects the set if the
base and a split disagree on signer. So:

- Only `base.apk` carries the manifest and `network_security_config` - that's
  the one you decode and patch. The config splits usually just hold resources.
- Sign **each** APK in the set with your one keystore (same alias), zipalign each,
  then `adb install-multiple base.apk split_*.apk`. An unpatched split still has
  to be re-signed, or its signature won't match the patched base.
- A tool like `uber-apk-signer -a <dir>` signs a whole folder of splits with one
  key in a single pass and is the least error-prone option here.

## Framework special cases

- **Flutter** (`libflutter.so`): pins inside the Dart/BoringSSL engine and
  **ignores the Android trust store entirely**. System cert won't help. Options:
  patch the `ssl_verify` check in `libflutter.so` (offset varies by version/ABI),
  or use a Frida hook targeting BoringSSL `session_verify_cert_chain`. Force the
  app's traffic through the proxy with a transparent redirector since it may not
  honor the system proxy.
- **React Native** (`libreactnativejni.so`): usually OkHttp underneath - the
  standard OkHttp hooks/patches apply.
- **NDK / custom** pinning: hook at the BoringSSL/OpenSSL layer
  (`SSL_CTX_set_custom_verify`, `X509_verify_cert`).
