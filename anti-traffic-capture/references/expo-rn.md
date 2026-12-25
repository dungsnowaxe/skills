# Expo and React Native

Coverage below was measured with wrong pins on Expo SDK 58.1.5 / RN 0.88.2 release builds (Android 15
emulator, iOS 27.3 simulator, December 2026). On other versions, repeat the wrong-pin test in
[verify.md](verify.md).

## Coverage

| Client | Android network security config | iOS `NSPinnedDomains` | `react-native-ssl-public-key-pinning` 1.2.6 |
|---|---|---|---|
| Global `fetch` from SDK 56 (`expo/fetch`) | Pinned | Pinned | **Not pinned** |
| `XMLHttpRequest`, Axios | Pinned | Pinned | Pinned |
| `WebSocket` | Pinned | Pinned | Not measured |
| `expo-image` | Pinned | Pinned | Not measured |
| `react-native-webview` | Pinned | **Not pinned** | Not measured |

From SDK 56, Expo replaces the global `fetch` with `expo/fetch` unless `EXPO_PUBLIC_USE_RN_FETCH=1`.
That library hooks React Native's networking module, which `expo/fetch` does not use, so `fetch` calls
stay capturable while Axios calls fail as expected. Prefer the platform config; it needs no runtime
dependency and applies before JavaScript starts.

Not covered by the app's platform config:

- **iOS WebView**: there is no config for it. Keep authenticated API calls in React Native and pass data
  in with `postMessage`. For login, use `expo-web-browser`'s auth session with PKCE.
- **iOS extensions** (widgets, notification service): each has its own Info.plist and needs the same
  `NSPinnedDomains` entry if it calls the API.
- **SDKs with their own TLS stack** (Cronet, some RPC or analytics SDKs): test each one that carries the
  user's data. `react-native-nitro-fetch` reads its own `nitro-fetch-pinning.json`.

## Apply with the config plugin

For a project using prebuild (no `ios/` or `android/` in git), copy
[../assets/with-capture-hardening.js](../assets/with-capture-hardening.js) to `plugins/`; there is no
need to read it first. Then in `app.config.ts`:

```ts
plugins: [
  ['./plugins/with-capture-hardening', {
    expiration: '2027-12-01',
    // Pins also block your own proxy on iOS; turn them off only in the variant QA captures.
    iosPins: process.env.APP_VARIANT !== 'dev',
    domains: [
      { domain: 'api.example.com', includeSubdomains: false, pins: ['<current CA pin>', '<backup CA pin>'] },
    ],
  }],
],
```

Use the project's own variant variable, and make sure pins stay on when it is unset. The plugin stops prebuild on malformed, single or expired pins
and on a conflicting network security config. It writes:

- **Android release**: system CAs only, no cleartext, pins with the expiration date.
- **Android debug and debugOptimized**: user CAs and cleartext allowed. A network security config makes
  Android ignore `usesCleartextTraffic`, so a hardened file without this overlay stops debug builds from
  loading Metro over http.
- **iOS**: `NSPinnedDomains` with CA pins, in every build configuration, hence `iosPins`.

Then run `npx expo prebuild --clean` if the native folders are ignored by git (the flag deletes them),
check the generated files, and rebuild. Expo Go ignores all of this.

If `ios/` and `android/` are committed, make the same edits there by hand: the three XML files under
`android/app/src/{main,debug,debugOptimized}/res/xml/`, the manifest attribute, and Info.plist.
[native.md](native.md) shows both formats.

Remove an existing JS pinning library only once the platform config is verified, and tell the user.

## Release behaviour to plan for

- **EAS profiles**: a profile without `developmentClient: true` normally builds release, so internal and
  preview builds are hardened too. QA captures a development build.
- **OTA updates cannot change pins.** Treat a pin change as a native change and move `runtimeVersion`.
  Sign updates if tampering matters, and leave the update host unpinned.
- **Expiry differs**: after `expiration` Android drops the pins and keeps working. iOS has no expiry, so
  an old install whose pins no longer match stays offline until the user updates. Choose iOS pins for
  the oldest version still in use, and keep a forced-update check on a host that is not pinned.

## Bundle and logs

- `EXPO_PUBLIC_*`, `extra` in app config and `react-native-config` values are readable in the build.
  Publishable keys are fine there; anything that grants access belongs on the server.
- Hermes bytecode hides source, not strings.
- `console.*` reaches logcat and the iOS log in release. Strip it in the production Babel env, or log
  through a wrapper that drops headers, tokens and bodies.
- Keep tokens in `expo-secure-store`, not AsyncStorage or unencrypted MMKV.

## Only on request

- **Attestation (L3)**: `@expo/app-integrity` wraps App Attest and Play Integrity. It has no effect until
  the server issues the challenge and verifies the result.
- **Ignoring the system proxy**: this adds nothing against VPN tools and breaks users on mandatory
  proxies. It needs native code for both clients: `OkHttpClientProvider.setOkHttpClientFactory` on
  Android; `RCTSetCustomNSURLSessionConfigurationProvider` and
  `ExpoFetchCustomExtension.setCustomURLSessionConfigurationProvider` on iOS.
