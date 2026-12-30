<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/logo-dark.png">
    <img src="assets/logo.png" width="150" alt="oversight">
  </picture>
</p>

<h1 align="center">oversight</h1>

<p align="center"><b>Get a hardened Android app's traffic into your proxy - then find the bug.</b></p>

`oversight` is an agent skill (Claude Code, OpenCode, and compatible agents) that
walks an AI agent through making a locked-down Android app interceptable in
Burp, Caido, or mitmproxy, and then hunting its API. It's built for the apps
that make the usual guides fail: certificate pinning, the APEX trust store on
Android 14+, PairIP / anti-tamper, and anti-bot TLS fingerprinting.

It is **for authorized security testing only** - your own apps, lab builds, or
targets inside a confirmed bug-bounty / pentest scope. See [DISCLAIMER.md](DISCLAIMER.md).

## Why it exists

Most mobile-pentest skills stop at "install the user cert" and assume Frida.
`oversight` covers the parts that actually block you in 2026:

- **Cert trust by Android version** - user vs system vs the APEX conscrypt
  store on API 34+, and the `network_security_config` rules that ignore your CA.
- **Pinning without rooting** - a static patch path, not just Frida.
- **PairIP / anti-tamper** - detect it and understand why your re-signed APK
  dies, instead of guessing.
- **Anti-bot (Cloudflare & co.)** - why a JA3-only spoof fails and how a
  full TLS+HTTP/2 impersonation upstream fixes it.

Design choices that keep it clean: **autodetect first** (it inspects your
environment instead of making you answer a questionnaire), **print-before-run**
scripts (nothing touches your device until you pass `--run`), and **zero
runtime-fetched code** (every script is in this repo and auditable).

## Install

Drop it into your agent's skills directory:

```sh
git clone https://github.com/k0now/oversight ~/.claude/skills/oversight
```

Then start your agent and ask it to intercept an app you're authorized to test.
That's it - the agent reads `SKILL.md` and drives the rest.

> Using OpenCode or another agent? Clone into that agent's skills path instead
> (e.g. `~/.config/opencode/skills/`). The skill is plain Markdown + scripts.

## What's inside

```
oversight/
├── SKILL.md            # the workflow the agent follows (phases 0-5)
├── references/         # one short doc per topic, loaded on demand
├── scripts/            # autodetect + cert-injection + anti-bot helpers (bundled, generic)
├── DISCLAIMER.md
└── LICENSE
```

## Requirements

The skill detects what you have and adapts, but the full path expects some of:
`adb` (platform-tools), an intercepting proxy (Burp / Caido / mitmproxy),
`apktool` + `jadx` for static work, and optionally Frida/objection and
`curl_cffi`. Missing tools are reported, never auto-installed.

## License

MIT. Contributions welcome - keep it generic, authorized-use, and script-first.
