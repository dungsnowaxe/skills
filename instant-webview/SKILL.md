---
name: instant-webview
description: Make embedded WebView screens appear instantly in React Native, Expo, and native apps. Use when a WebView opens slowly, flashes blank, reloads on navigation, or needs to be ready before the user opens it.
---

# Instant WebView

Make WebView-based screens (charts, editors, maps, viewers) render **instantly** in React Native, Expo, and native apps. The core idea, reverse-engineered from TradingView's Android app (which shows a fully-rendered chart the moment you tap its tab, ~0 page loads at switch time):

> **Perceived instant = the work finished before the user arrived.**
> Load the WebView behind the first screen, keep it alive forever, and never pay startup costs on navigation.

Use this skill whenever a WebView screen feels slow, flashes blank/white, spins a loader too long, reloads on every visit, or when designing a new screen that embeds web content that must appear with zero delay.

## Step 1 — Diagnose before changing anything

Find the answers in the project (usually within 5 minutes of reading):

1. **Where is the WebView created?** Inside the screen component → it is destroyed on unmount and fully reloads on every visit. This alone is usually most of the slowness.
2. **When does it load?** `loadUrl`/`source` on screen mount (on-demand) vs at app start (preloaded).
3. **Where does the bundle come from?** Remote host (network + cold parse) vs local assets.
4. **Where does data come from?** Page-side fetches (blocked by CORS/network latency) vs injected/bridged from native.
5. **What does the user see on frame one?** Nothing / spinner / skeleton placeholder.

Report the diagnosis, then apply the techniques below in impact order. Not all are needed — fix what the diagnosis found.

## Step 2 — The techniques, in impact order

### T1. App-root singleton WebView (never unmount) — biggest win

React Native cannot re-parent native views, so don't put the WebView in the screen. Hoist it **above all navigation** in the app root, absolutely positioned, and toggle visibility. It mounts once at startup and is never destroyed — equivalent to TradingView's app-level `ChartWebSessionStore` + view re-parenting.

```tsx
// app/_layout.tsx (expo-router) or App.tsx — outside/above the navigator
const ChartWebview = memo(function ChartWebview() {
  const ref = useRef<WebView>(null);
  const visible = useChartStore((s) => s.visible); // zustand/context
  return (
    <View
      style={[StyleSheet.absoluteFill, { display: visible ? 'flex' : 'none' }]}
      pointerEvents={visible ? 'auto' : 'none'}
    >
      <WebView
        ref={ref}
        source={{ uri: CHART_URL }}
        javaScriptEnabled
        domStorageEnabled
        onLoadEnd={() => useChartStore.getState().setBooted(true)}
      />
    </View>
  );
});
```

The "screen" then becomes a skeleton + control surface that flips `visible` and commands the chart via `ref.current.postMessage(...)`. The WebView never reloads on navigation.

For tab navigators, additionally set `lazy: false` (React Navigation / expo-router tabs) so all tabs — including the one hosting or controlling the WebView — mount at startup, like TradingView's `offscreenPageLimit = tabCount`.

### T2. Preload at app start, hidden

Start the `loadUrl` while the WebView is `display: 'none'` behind the first screen (splash/onboarding/home). TradingView's chart finished booting in **1.79 s** behind its sign-up screen — before any user could reach it. Even on a genuinely cold first run, the load overlaps with the user reading the first screen.

Caveat: hidden ≠ paused. Timers/sockets keep running; pause datafeed subscriptions while hidden if battery matters.

### T3. Prewarm the WebView engine (Android, dev build)

`react-native-webview` has **no official prewarm API** (github issues #1670, #3809). T2's early hidden WebView gets most of the benefit. For the last mile on Android with an Expo **dev build** (not Expo Go), add a tiny config plugin + native module calling, before any WebView exists:

```kotlin
// Application.onCreate, or a module invoked from JS right after startup
ProcessGlobalConfig.apply(ProcessGlobalConfig().setUiThreadStartupModeV2(context, 3))
WebViewCompat.startUpWebView(
  context,
  WebViewStartUpConfig.Builder(backgroundExecutor).setShouldRunUiThreadStartUpTasks(true).build(),
  outcomeReceiver,
)
```

This loads the WebView provider APK and starts the browser process in the background. On iOS, the first WKWebView warms the shared WebContent process — T2 covers it.

### T4. Serve the bundle locally

- **Dev build / prebuild**: copy the web bundle folder into the app.
  - Android: config plugin → `android/app/src/main/assets/<bundle>/index.html`, load `file:///android_asset/<bundle>/index.html`.
  - iOS: add the folder as a folder reference (Xcode mod in the config plugin), load the bundle-relative URI.
  - If the page needs `fetch()`, either implement the datafeed via the bridge (T5, no CORS) or serve through a local static server.
- **Expo Go** (no custom native assets): host the page remotely and rely on the WebView's default HTTP cache (`cacheMode` default = `LOAD_DEFAULT`, `domStorageEnabled`) — TradingView itself loads its chart HTML remotely and lets the HTTP cache serve every run after the first.

### T5. Pre-seed data; keep data flow native/bridged

The page should never block first paint on its own network calls:

- Cache last-known state (bars, symbol info, quote) natively — MMKV / SQLite / AsyncStorage.
- The datafeed answers the **initial** request synchronously from cache, then refreshes in the background and streams updates.
- In RN, implement the datafeed in the host page and proxy requests over `window.ReactNativeWebView.postMessage` ↔ `ref.postMessage`. This kills CORS entirely (matters double for `file://` pages) and lets native caching/sockets do the fetching — the TradingView app pushes websocket bars into the page exactly this way.
- For TradingView Advanced Charts specifically, pair with the `charting-library-datafeed` skill.

### T6. Skeleton + theme before load

- Show a chart/page-shaped placeholder (Image or VectorDrawable) as the screen's first frame; hide it when the page signals ready (e.g. charting library `onChartReady` → `postMessage` → store flip → hide skeleton). TradingView ships `skeletonChartIv` + theme/land variants for this.
- Set theme (dark/light) **before** first paint — URL query, constructor options, or `localStorage` written before `loadUrl` — to avoid a white flash and a re-layout. TradingView sets a native cookie pre-load for the same reason.

## Platform capability matrix

| Technique | Expo Go | Expo dev build | Pure native |
|---|---|---|---|
| T1 root singleton | ✅ | ✅ | ✅ (keep WebView in app-scoped session; re-parent like TradingView's `WebSessionView`) |
| T2 hidden preload | ✅ | ✅ | ✅ |
| T3 engine prewarm | ❌ | ✅ (Android, androidx.webkit) | ✅ Android; iOS: covered by T2 |
| T4 local bundle folder | ❌ | ✅ | ✅ |
| T5 pre-seeded/bridged data | ✅ | ✅ | ✅ |
| T6 skeleton + theme | ✅ | ✅ | ✅ |

## Verification

After applying, verify with evidence, not vibes:

1. Navigate away and back → **zero** new page loads (no `onLoadStart`, no loading spinner). On native Android, `adb logcat` should show no reload traces.
2. Measure cold start: time from app launch to "chart ready" event logged from the page, and time from tab tap to rendered pixels (screenshot at ~1 s should show full content).
3. Kill the app, relaunch, switch immediately → still fast (HTTP/local cache warm path).

## Reference

- `references/tradingview-case-study.md` — the reverse-engineered TradingView Android evidence (class names, timings, architecture) backing every technique above. Read it when you need native-side details, receipts, or are implementing the pure-native variant.
