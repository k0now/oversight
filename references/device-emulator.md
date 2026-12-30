# Emulator (AVD)

Emulators are usually the fastest path: `adb root` works on Google-APIs (non-
Play) images, so you get the system/APEX store without Magisk.

## Create / launch writable

Use a **Google APIs** image (not "Google Play") so the system is writable and
`adb root` is allowed. Launch with a writable system:

```sh
emulator -avd <name> -writable-system
```

Avoid `-wipe-data` unless you want to reset the whole guest (it drops installed
apps, certs, and sign-in state).

## Proxy

Either launch with a proxy:

```sh
emulator -avd <name> -writable-system -http-proxy http://10.0.2.2:<port>
```

…or set it at runtime. From inside the guest the host is **`10.0.2.2`**. `adb`
reverse is an alternative that avoids guest proxy settings:

```sh
adb reverse tcp:<port> tcp:<port>    # guest localhost:<port> -> host:<port>
```

## Root + cert

```sh
adb root                             # -> running as root
adb shell getprop ro.build.version.sdk
sh scripts/inject_cert.sh --cert ca.pem --run
```

API 34+ → APEX store (`cert-stores.md`). The injection restarts the framework;
you don't need a full reboot.

## Persistence across reboot

A tmpfs-mounted system/APEX cert and `setenforce 0` **do not survive a reboot**.
After rebooting the AVD, re-run the cert injection. A framework restart
(`adb shell stop; adb shell start`) is enough to make apps pick up a freshly
re-mounted store and is faster than a reboot. See `troubleshooting.md`.
