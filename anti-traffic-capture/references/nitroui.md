# NitroUI

Margelo's framework (`nitro-ui-renderer`, `nitro-ui-cli`), not the web component library of the same name.
Measured with wrong pins on 0.8.0 release builds (Android 15 emulator, iOS 27.3 simulator, December 2026).
It is young, so repeat the wrong-pin test in [verify.md](verify.md) after upgrades.

| Client | Android network security config | iOS `NSPinnedDomains` |
|---|---|---|
| Global `fetch` | Pinned (Cronet) | Pinned |
| `WebSocket` from `nitro-networking` | **Not pinned** | Pinned |

The Android WebSocket uses its own TLS library with a bundled Mozilla CA list. It ignores the network
security config and offers no pinning API. By source, it also ignores user CAs, so ordinary proxy
certificates should fail; any certificate from a public CA is accepted. Report this gap. If live data
must be pinned on Android, use a Nitro module around OkHttp's WebSocket. It also means QA cannot capture
Android sockets through a proxy, even in debug builds.

## Apply

There is no prebuild or config plugin: `ios/` and `android/` are committed and edited directly. Use the XML
and plist formats in [native.md](native.md).

- **Android**: the hardened file in `android/app/src/main/res/xml/`, a permissive one with the same name in
  `android/app/src/debug/res/xml/` (the dev server needs cleartext), and the manifest attribute.
- **iOS**: add `NSPinnedDomains` to the existing `NSAppTransportSecurity` in `ios/NitroUI/Info.plist`. To let QA
  capture, point the Debug configuration's `INFOPLIST_FILE` at a copy without the pins.
- `NITRO_PUBLIC_*` values ship in the app, like `EXPO_PUBLIC_*`. They are also in `BuildConfig`.
