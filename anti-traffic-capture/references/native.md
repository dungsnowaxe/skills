# Native Android and iOS

These formats also apply to React Native projects that commit `ios/` and `android/`. The platform config
and pin coverage were measured through a React Native app (see [expo-rn.md](expo-rn.md)); the code
samples come from platform documentation, so compile and test them.

## Android

`android:networkSecurityConfig="@xml/network_security_config"` on `<application>`, and in
`src/main/res/xml/network_security_config.xml`:

```xml
<network-security-config>
  <base-config cleartextTrafficPermitted="false">
    <trust-anchors><certificates src="system" /></trust-anchors>
  </base-config>
  <domain-config cleartextTrafficPermitted="false">
    <domain includeSubdomains="false">api.example.com</domain>
    <pin-set expiration="2027-12-01">
      <pin digest="SHA-256">CURRENT_CA_PIN</pin>
      <pin digest="SHA-256">BACKUP_CA_PIN</pin>
    </pin-set>
  </domain-config>
</network-security-config>
```

- Put a permissive file with the same name in each debug source set to allow capture there.
  `<debug-overrides>` can only add trust anchors; it cannot allow cleartext for a dev server.
- The config covers OkHttp, HttpURLConnection and WebView. Cronet, Flutter and custom `TrustManager`s
  need their own handling.
- After `expiration` the pins are ignored. OkHttp's `CertificatePinner` has no expiry; add it only when a
  client bypasses the platform trust manager.
- Search for: `X509TrustManager`, `HostnameVerifier`, `onReceivedSslError` calling `proceed()`,
  `HttpLoggingInterceptor`, `src="user"`, `usesCleartextTraffic`.

## iOS

Info.plist pins cover URLSession and the stream API used by SocketRocket. They do **not** cover WKWebView:

```xml
<key>NSAppTransportSecurity</key>
<dict>
  <key>NSPinnedDomains</key>
  <dict>
    <key>api.example.com</key>
    <dict>
      <key>NSIncludesSubdomains</key><false/>
      <key>NSPinnedCAIdentities</key>
      <array>
        <dict><key>SPKI-SHA256-BASE64</key><string>CURRENT_CA_PIN</string></dict>
        <dict><key>SPKI-SHA256-BASE64</key><string>BACKUP_CA_PIN</string></dict>
      </array>
    </dict>
  </dict>
</dict>
```

- `NSPinnedCAIdentities` matches intermediates and roots. Leaf pins go in `NSPinnedLeafIdentities`.
- The values are the same SPKI hashes Android uses, and they have no expiry.
- iOS trusts a user-installed CA once full trust is enabled, so without pins an iPhone is capturable.
- Each app extension has its own Info.plist.
- For WKWebView, or to report pin failures, evaluate `serverTrust` in the authentication challenge:
  run `SecTrustEvaluateWithError` first, then compare keys. `SecKeyCopyExternalRepresentation` returns the raw
  key, **not** the SPKI, so its hash will not match these pins; use TrustKit or add the SPKI header.
- Search for: `NSAllowsArbitraryLoads`, `URLCredential(trust:` without evaluation, `.useCredential`.
