# Physical device

## Root (if needed)

System/APEX cert injection and dynamic (Frida) pinning bypass need root.
Typical path: unlocked bootloader → patch `boot.img` with Magisk → flash. This
is device-specific and out of scope for this skill to automate; confirm the
device is already rooted (`adb shell su -c id` → `uid=0`) or take the
**non-rooted static-patch** route in `pinning-bypass.md`.

If you can't root and can't repackage the app, you can't intercept a
pinned/modern app on that device - say so plainly rather than looping.

## Point the device at the proxy

Same Wi-Fi network as the proxy host, then:

*Settings → Wi-Fi → (your network) → Proxy → Manual*, host = the proxy host's
LAN IP, port = the proxy port.

Then open `http://<proxy-host-ip>:<port>` (or `http://mitm.it`) in the device
browser to download/verify the CA before dealing with the app.

## Persistence

- A **user cert** installed via Settings survives reboot.
- A **system/APEX cert injected over a tmpfs mount does NOT survive a reboot**
  (the mount is dropped and SELinux returns to enforcing). Re-run
  `inject_cert.sh --run` after any reboot, or make the Magisk mount persistent
  with a module. See `troubleshooting.md`.

## Keep the proxy off the critical path when idle

A manual Wi-Fi proxy breaks all connectivity if the proxy stops listening.
Remove the proxy setting (or use a per-app VPN-based redirector) when you're not
actively capturing.
