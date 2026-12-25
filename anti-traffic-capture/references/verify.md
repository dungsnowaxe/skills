# Verify

Test the build type users get. Development builds deliberately allow capture. Before setup that changes
a device (proxy, CA, reinstall), tell the user, and undo it afterwards.

## 1. Artifact check (no device)

`python3 -I scripts/audit_rn.py app.apk` (or `.ipa`; build an APK to check Android config, since AABs are
only scanned for contents). Expect: not debuggable, no cleartext, no user CAs, every pinned domain
present, no secret-shaped values. For Flutter and native apps the manifest and Info.plist parts still apply.

## 2. Wrong-pin test (proves which clients are pinned)

In a throwaway local build, replace all pins of one owned host with well-formed wrong values, such as 43
`A`s then `=`, and 43 `B`s then `=`. Exercise every client from the inventory against that host.

- Fails with a TLS or pin error: that client is pinned.
- Loads: that client is **not** pinned.

Use a host with correct pins and an unpinned host as controls. Start from a fresh install, because cached
responses can look like success. Restore the real pins and confirm that every client works.

## 3. Capture test (L1 and L2)

1. Run the proxy on the computer, for example `mitmweb --listen-port 8080`.
2. Route the device through it:
   - Android emulator: `adb shell settings put global http_proxy 10.0.2.2:8080`; undo with
     `adb shell settings put global http_proxy :0`.
   - Phone: set the Wi-Fi proxy to the computer.
   - iOS simulator: it uses the Mac's proxy settings.
3. Install the tool's CA: as a user CA on Android; on an iPhone, also enable full trust in Certificate
   Trust Settings; on a simulator, `xcrun simctl keychain booted add-root-cert <ca.pem>`.
4. Confirm a browser is captured. Without this control, an empty list proves nothing.
5. Cold-start the app, log in, and open the main screens, including WebView and live-data ones.
6. For L2, repeat on a phone with a VPN-mode tool (Reqable, HttpCanary, PCAPdroid with decryption).

| Seen for your hosts | Meaning |
|---|---|
| Host name or CONNECT, then a TLS error | Pass |
| Nothing at all | Unproven: the client may bypass the proxy; use a VPN-mode tool |
| Readable request | Fail: find the client (`okhttp/`, `CFNetwork`, `Dart/` or browser user agent) and fix it |

## 4. Optional: L3 and L4

Repackage with `apk-mitm`, or unpin with Frida on a rooted emulator, only on the user's own app. Expect the
client to lose. Record what was readable and which server control limits it.

## Record

| Check | Build | Device / OS | Tool | Result |
|---|---|---|---|---|

List a check that was not run as `not run`, with the reason.
