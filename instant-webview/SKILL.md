---
name: instant-webview
description: Make embedded WebView screens appear instantly in React Native, Expo, and native apps. Use when a WebView opens slowly, flashes blank, reloads on navigation, or needs to be ready before the user opens it.
---

# Instant WebView

Make WebView-based screens (charts, editors, maps, viewers) render **instantly** in React Native, Expo, and native apps. The core idea, reverse-engineered from TradingView's Android app and validated on React Native Fabric (iOS + Android):

> **Perceived instant = the work finished before the user arrived.**
> Boot the WebView offscreen at startup, keep it alive forever, prefetch its data before the screen mounts, and never pay startup costs on navigation.

Use this skill whenever a WebView screen feels slow, flashes blank/white, spins a loader too long, reloads on every visit, or when designing a new screen that embeds web content that must appear with zero delay.

## Step 1 — Diagnose before changing anything

Find the answers in the project (usually within 5 minutes of reading):

1. **Where is the WebView created?** Inside the screen component → it is destroyed on unmount and fully reloads on every visit. This alone is usually most of the slowness.
2. **Where in the layout does it live?** Full-screen / tab-owned vs. embedded inside a `ScrollView`, pushed stack screen (interactive iOS swipe-back), or underneath floating chrome / bottom sheets. This determines T1a vs. T1b.
3. **When does it load?** `loadUrl`/`source` on screen mount (on-demand) vs. preloaded at app start.
4. **Where does the bundle come from?** Remote host (network + cold parse) vs. local assets.
5. **Where does data come from & what blocks it?** Page-side fetches, missing navigation-tap prefetch, artificial startup delays (`setTimeout(0)` mount gates, double `rAF`, uncached async asset-path hooks), redundant reloads (`key={mountKey}`, unguarded effects), mount-time network contention, or high-frequency React/Expo-DOM prop re-renders.
6. **What does the user see on frame one?** Nothing / spinner / skeleton / stale previous entity.

Report the diagnosis, then apply the techniques below in impact order. Not all are needed — fix what the diagnosis found.

## Step 2 — The techniques, in impact order

### T1. App-root singleton WebView (never unmount) — biggest win

Keep a single live WebView mounted **above all navigation** in the app root so it mounts once at startup and is never destroyed on navigation or sibling tab switches. Choose the hosting strategy by layout:

#### T1a. Root absolute overlay (JS-only) — ONLY for full-screen / tab-level WebViews

Use a root-level overlay **only** when the WebView owns a full screen or tab (no parent `ScrollView`, no interactive stack swipe-back, and no floating bars/sheets that must render above it):

```tsx
// app/_layout.tsx (expo-router) or App.tsx — outside/above the navigator
const ChartWebview = memo(function ChartWebview() {
  const ref = useRef<WebView>(null);
  const visible = useChartStore((s) => s.visible);
  return (
    <View
      style={[
        StyleSheet.absoluteFill,
        visible ? styles.visible : styles.parkedOffscreen,
      ]}
      pointerEvents={visible ? 'auto' : 'none'}
      accessibilityElementsHidden={!visible}
      importantForAccessibility={visible ? 'auto' : 'no-hide-descendants'}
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

For tab navigators, additionally set `lazy: false` (React Navigation / expo-router tabs) so tabs mount at startup.

> **Do NOT use T1a for WebViews inside a pushed stack screen or `ScrollView`.** Live A/B testing proved root overlays suffer three structural UX defects there: (1) interactive iOS edge swipe-back detaches the overlay at `x = 0` over the previous screen, (2) pull-to-refresh pushes the overlay on top of floating tab bars / bottom chrome, and (3) `measureInWindow` + `scrollY` synchronization drifts after pull-to-refresh.

#### T1b. Native View Portal (`SourceView` + `SlotView`) — for scrollable / stack-embedded WebViews

In Expo dev builds and bare React Native (including Fabric), a tiny native module (~220–330 LOC Swift + Kotlin) **can** natively reparent the live `WKWebView` / Android `WebView` from an offscreen root `SourceView` directly into an inline `SlotView` inside any pushed screen or `ScrollView` — giving 100% native scroll, iOS swipe-back, pull-to-refresh, z-order, and accessibility with zero drift.

- Keep `SourceView` and `SlotView` flat (no extra wrapper views — iOS caps AX traversal at ~50 levels).
- For OTA safety on older native binaries, check `requireOptionalNativeModule(...)` and return `null` from the root host so the screen falls back cleanly to an inline WebView (never fall back to a broken T1a overlay inside a scroll/stack screen).
- **Read `references/native-portal-fabric.md` before writing the native module** — it covers mandatory Fabric unmount overrides, `WKWebView` single-transaction reparenting, Android `react-native-screens` exit-transition crash prevention (`endViewTransition` + deferred `post`), and `ExpoView` `LinearLayout` stacking.

### T2. Preload at app start, offscreen (not `display: 'none'`)

Boot the WebView behind the first screen (splash/onboarding/home) so startup finishes before the user ever taps into the screen:

- **Use real target dimensions offscreen, not `display: 'none'`**: WebViews hosting charts, canvases, or responsive iframes often fail to size or initialize at `0×0`. Park the root host at `{ position: 'absolute', left: -2000, top: 0, width: windowWidth, height: TARGET_HEIGHT, overflow: 'hidden' }` with `pointerEvents="none"`.
- **Hide parked WebViews from accessibility**: Set `accessibilityElementsHidden={isParked}` (iOS) and `importantForAccessibility={isParked ? 'no-hide-descendants' : 'auto'}` (Android) so screen readers and E2E selectors never hit the offscreen instance.
- **Delay idle warmup slightly (~300–400 ms)** after startup so initial screen paint isn't contended, but bypass the timer immediately if the user navigates to the WebView screen early.
- **Boot with a zero-network warmup target** (e.g., a synthetic `WARMUP` symbol/page state that resolves synchronously with empty data) so preloading incurs **0 API calls** at startup.
- **Caveat**: Offscreen ≠ paused. Pause WebSocket/datafeed subscriptions and timers while parked or on inactive sibling tabs.

### T3. Prewarm the WebView engine (Android, dev build)

`react-native-webview` has **no official prewarm API** (github issues #1670, #3809). T2's early offscreen WebView gets most of the benefit. For the last mile on Android with an Expo **dev build** (not Expo Go), add a tiny config plugin + native module calling, before any WebView exists:

```kotlin
// Application.onCreate, or a module invoked from JS right after startup
ProcessGlobalConfig.apply(ProcessGlobalConfig().setUiThreadStartupModeV2(context, 3))
WebViewCompat.startUpWebView(
  context,
  WebViewStartUpConfig.Builder(backgroundExecutor).setShouldRunUiThreadStartUpTasks(true).build(),
  outcomeReceiver,
)
```

This loads the WebView provider APK and starts the browser process in the background. On iOS, the first `WKWebView` warms the shared WebContent process — T2 covers it.

### T4. Serve the bundle locally

- **Dev build / prebuild**: copy the web bundle folder into the app.
  - Android: config plugin → `android/app/src/main/assets/<bundle>/index.html`, load `file:///android_asset/<bundle>/index.html`.
  - iOS: add the folder as a folder reference (Xcode mod in the config plugin), load the bundle-relative URI.
  - Cache resolved local asset paths synchronously in JS memory after bootstrap so subsequent screen mounts start `ready: true` on frame 1 (no extra async effect commit).
  - If the page needs `fetch()`, either implement the datafeed via the bridge (T5, no CORS) or serve through a local static server.
- **Expo Go** (no custom native assets): host the page remotely and rely on the WebView's default HTTP cache (`cacheMode` default = `LOAD_DEFAULT`, `domStorageEnabled`).

### T5. Prefetch & pre-seed data; keep bridge updates imperative

The page should never block first paint on cold network calls or fight host-side JS/network churn:

- **Prefetch on navigation tap**: Kick off the WebView's initial data query inside the navigation helper (during the push transition) *and* on screen mount (for deep links), then join/consume that in-flight query inside the WebView's first bridge data request.
- **Cache last-known state natively** (MMKV / SQLite / React Query) so the initial request answers synchronously or from an already-warm promise, then streams updates.
- **Proxy data over the native bridge** (`postMessage` / Expo DOM actions) to avoid CORS (`file://`) and share native HTTP/WebSocket pools.
- **Push high-frequency updates imperatively**: Never pass live WebSocket ticks or rapid state changes as React props to a WebView / Expo DOM component — every tick re-serializes props across the bridge and re-renders the wrapper. Expose an imperative handle (`pushUpdate(...)` / `postMessage`) instead.
- **Eliminate startup delays & mount contention**: Remove `setTimeout(0)` mount gates, replace unconditional double-`rAF` with synchronous `getBoundingClientRect()` checks, replace destructive `key={mountKey}` remounts with in-place soft resets, and audit mount-time network requests (duplicate endpoints, closed modals/sheets fetching via shared query keys, below-the-fold WebSocket bursts).
- For TradingView Advanced Charts specifically, pair with the `charting-library-datafeed` skill.

### T6. Skeleton + theme before load

- Show a page-shaped placeholder (Image or VectorDrawable) as the screen's first frame; hide it when the page signals ready (`onChartReady` / `onDataReady` → `postMessage` → store flip).
- Set theme (dark/light) **before** first paint — URL query, constructor options, native cookie, or `localStorage` written before `loadUrl` — to avoid a white flash and re-layout.

### T7. Singleton reuse & multi-screen lifecycle hygiene

When one prewarmed WebView serves multiple entities, stacked screens (`A → B → Back → A`), or sibling tabs, guard these four failure modes:

1. **Ownership & stale-owner controller**: Track `{ ownerId, slotActive, requestedTarget, paintedTarget }` in a small external store (`useSyncExternalStore`). Unmounting screen B only releases if `snapshot.ownerId === B`; switching sibling tabs keeps ownership (`slotActive: false`) without destroying the WebView.
2. **Stale-content mask**: While active on entity B and `paintedTarget !== requestedTarget`, cover the WebView with an opaque `pointerEvents="none"` mask *inside* the portal until entity B's first data/paint callback fires — prevents flashing entity A's old frame.
3. **Aborted-navigation recovery (`resyncEpoch`)**: If a user opens entity A, backs out *before* it finishes painting (rejecting in-flight bridge calls as stale), and immediately reopens entity A, `requestedTarget` hasn't changed so the WebView won't re-fetch and stays stuck under the mask. If a new `ownerId` claims the same target while `paintedTarget !== target`, bump a `resyncEpoch` prop to force an in-place reset/reload.
4. **In-WebView cleanup & auth isolation**:
   - Close open HTML tooltips/popups/dialogs on entity switch (e.g., `closePopupsAndDialogs()`).
   - When the WebView widget reinitializes in place (e.g., theme/config/chain switch), guard ready-dependent effects with a synchronous `isReadyRef.current` (not just React state) to prevent same-commit calls against an uninitialized widget.
   - Bump `mountEpoch` (hard remount) on auth/account changes so in-WebView storage, cookies, or user layouts never leak across accounts.

## Platform capability matrix

| Technique | Expo Go | Expo dev build | Pure native |
|---|---|---|---|
| T1a root overlay (full-screen/tab) | ✅ | ✅ | ✅ |
| T1b native view portal (scroll/stack) | ❌ (inline fallback) | ✅ (Expo Module + Fabric) | ✅ (re-parent view) |
| T2 offscreen preload | ✅ | ✅ | ✅ |
| T3 engine prewarm | ❌ | ✅ (Android, `androidx.webkit`) | ✅ Android; iOS covered by T2 |
| T4 local bundle folder | ❌ | ✅ | ✅ |
| T5 prefetch + imperative bridge | ✅ | ✅ | ✅ |
| T6 skeleton + theme | ✅ | ✅ | ✅ |
| T7 reuse lifecycle hygiene | ✅ | ✅ | ✅ |

## Verification

After applying, verify with evidence on **both iOS and Android**, not vibes:

1. **Zero reloads on tab switch & warm switch**: Navigate sibling tabs (`Tab A → Tab B → Tab A`) and `Entity A → Entity B` → zero new `onLoadStart` / cold WebView mounts; measure cold open, warm 2nd open, and tab-switch return TTFC.
2. **Record video of native gestures & z-order** (essential for T1a vs T1b): Interactive iOS edge swipe-back (must slide 1:1 with the screen), scroll + pull-to-refresh overscroll (must stay behind floating bars/sheets), and post-PTR layout bounds (`0 px` drift).
3. **Adversarial navigation edge cases**:
   - Stacked push + pop (`A → B → Back → A`) and Android hardware Back (catches Fabric `removeViewAt` / exit-transition crashes).
   - Aborted load (`Open A → Back before paint → Reopen A`) → must paint cleanly, never stick black/masked.
   - Switch entities while an in-WebView tooltip/popup is open → popup must dismiss cleanly.
   - Kill & relaunch → warm cache path still fast.
4. **Accessibility & OTA fallback**: Inspect iOS + Android AX trees (parked offscreen WebView hidden; active WebView exposes inner DOM nodes) and verify clean inline fallback when the optional native portal module is absent.

## References

- `references/native-portal-fabric.md` — iOS Swift & Android Kotlin native view portal implementation blueprint, RN Fabric gotchas (unmount assertions, `WKWebView` compositor, AX depth cap, Android `mDisappearingChildren` crash, `ExpoView` layout), and iOS/Android A/B benchmark receipts.
- `references/tradingview-case-study.md` — reverse-engineered TradingView Android evidence (class names, timings, architecture) backing the startup/prewarm model.
