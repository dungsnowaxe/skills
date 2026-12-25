# Flutter

Notes on `dart:io` come from the Dart 3.9.2 SDK source. Re-check them on other versions.

## How dart:io differs

- It ignores the system proxy on Android and iOS, so a proxy tool shows nothing while a VPN-mode tool
  still receives the traffic. An empty proxy log is not protection.
- On Android it trusts only the system CA directory and never reads the network security config.
- On iOS it uses platform trust, so a user CA with full trust is accepted.
- WebViews and plugins such as `cupertino_http` and `cronet_http` follow the platform's rules instead: use
  [native.md](native.md) for those.

## Remove first

- `badCertificateCallback` returning `true`: it turns an ignored proxy into readable VPN capture.
- `HttpOverrides.global` or `runZoned`: an override receives every `HttpClient`, including packages', and can
  replace a pinned context.
- `findProxy` set outside `kDebugMode`.
- `LogInterceptor`, `PrettyDioLogger`, `log()` or `print()` of bodies and tokens in release.
- Secrets in `flutter_dotenv` files (plain text under `assets/flutter_assets/`) or `--dart-define`.

## Pin

Give the API client a context that trusts only your CA roots. This works on both platforms:

```dart
// PEM bytes: the root in use and the backup root.
final apiContext = SecurityContext(withTrustedRoots: false)
  ..setTrustedCertificatesBytes(currentRootPem)
  ..setTrustedCertificatesBytes(backupRootPem);

HttpClient pinnedClient() => HttpClient(context: apiContext); // no badCertificateCallback

final dio = Dio()..httpClientAdapter = IOHttpClientAdapter(createHttpClient: pinnedClient);
final client = IOClient(pinnedClient()); // package:http
```

- `WebSocket.connect` takes a `customClient`. `Image.network` takes no client and stays on default trust;
  use a loader that accepts one if the images are sensitive.
- A fingerprint check inside `badCertificateCallback` is not a pin: the callback runs only when validation
  already failed, so a trusted capture CA on iOS never reaches it.
- For QA, set `findProxy` and trust the proxy CA only inside `if (kDebugMode)`.

The release binary still exposes every endpoint and constant (`unzip -l app.apk`, blutter). Treat them as
public.
