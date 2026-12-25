---
name: anti-traffic-capture
description: Harden a mobile app's networking so proxy and VPN capture tools (Charles, Proxyman, mitmproxy, Burp, HTTP Toolkit, HttpCanary, Reqable) cannot read its requests. Expo and React Native first; also NitroUI, Flutter, Kotlin and Swift. Use when asked to stop API sniffing or man-in-the-middle capture, add or review SSL/certificate/public-key pinning, configure Android network security config or iOS NSPinnedDomains, plan pin rotation, or audit what an APK or IPA leaks.
---

# Anti-traffic-capture

A capture tool reads requests only when traffic is **routed** through it and the app **trusts** its
certificate. A VPN-mode tool always wins the routing, so trust is the control that has to hold, on
every network stack in the app. Pinning one HTTP client leaves the others readable.

## What hardening can reach

| Level | Attacker | Stopped by |
|---|---|---|
| L1 | System proxy with its CA installed on the device | System-only CAs (Android), pins (iOS) |
| L2 | VPN-mode or transparent proxy with its CA | Same as L1; IPs and host names stay visible |
| L3 | Repackaged app with the pins removed | Attestation verified by the server |
| L4 | Rooted or jailbroken device with Frida | Nothing final on the client; server controls |
| L5 | Reading the APK or IPA | Nothing; ship no secrets |

Default target: L1 and L2 in the client, with L3 to L5 reported as server work. Root, VPN or proxy
detection locks out legitimate users, so add it only on request. State this scope in the reply.

## Workflow

Run bundled scripts by their path inside this skill's directory.

1. **Pick the stack reference** and read only that one:
   - Expo or React Native: [references/expo-rn.md](references/expo-rn.md)
   - NitroUI: [references/nitroui.md](references/nitroui.md)
   - Flutter: [references/flutter.md](references/flutter.md)
   - Kotlin or Swift app: [references/native.md](references/native.md)
2. **Inventory.** List every client that reaches a host the user controls: HTTP, WebSocket, WebView,
   images, uploads, background work, app extensions, SDKs. For Expo, RN or NitroUI run
   `python3 -I scripts/audit_rn.py <project>`, then confirm its leads in the code. Done when each
   client is marked covered, not covered, or not the user's host.
3. **Remove what undoes trust**: accept-all certificate callbacks, user CAs or cleartext in release,
   tokens or bodies in release logs, secrets in the bundle. An audit-only request stops here: report
   findings and proposed controls without editing.
4. **Pin**, following the stack reference and the pin rules below.
5. **Verify** a release build with [references/verify.md](references/verify.md). Code reading alone
   supports "configured", not "cannot be captured".
6. **Report** the coverage table (client, Android, iOS), what was measured and what was not run and
   why, pin owner and rotation date, and the server work with its deploy order.

## Pin rules

- **Compute pins** with `scripts/spki-pins.sh <host>` or `--pem <file>`. If the host is unreachable or
  its chain does not verify, leave the config unshipped and give the user the command: a guessed pin
  takes the app offline.
- **Pin CA keys, not the leaf.** Leaf keys can change at every renewal. Use the root or intermediate
  in use plus a backup from a CA the user could switch to. Ask who controls the certificate or CDN; a
  managed CDN may change CA without notice, and that can be a reason not to pin.
- **Two pins that fail independently.** A second hash from the same chain is a weak backup. When the
  script prints both an ECDSA and an RSA chain, cover both roots: clients may be served either.
- **Pin only hosts the user controls**, never analytics, RPC providers, update or third-party hosts.
- **Fail closed**: surface the TLS error; never retry through an unpinned client.
- **Rotate by release**: ship old and new pins, wait for adoption, change the server, then drop the old
  pin. Native pins cannot be changed over the air.

## Server work to report

- Authorise every endpoint as if the API were public, because its paths are readable in the bundle.
- Keep third-party keys behind the backend. Use PKCE without a client secret; the server must accept
  that before the app ships it.
- Use short-lived access tokens and rotate refresh tokens.
- For L3, verify Play Integrity or App Attest on the server with a fresh challenge.

Test only apps the user owns or is authorised to test, on a non-production backend where possible.
