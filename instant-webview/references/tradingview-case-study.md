# TradingView Android case study — receipts

Source: reverse engineering of `com.tradingview.tradingviewapp` v1.20.86.0 (versionCode 1002565), JADX decompile + emulator instrumentation, Nov 2026. Full session report: `~/dev/re-tradingview/FINDINGS.md`.

## Measured behavior (emulator, cold start, empty WebView cache)

- App launch → 1.4 s: `ChartLoadingTracerImpl: chart_loading_trace started` (chart WebView boot begins **behind the sign-up onboarding screen**).
- +1.79 s: `chart_loading_trace result is success … Loading time is 1.79369523E9` (nanoseconds) — chart fully booted ~3.2 s after launch, before any user could reach the chart tab.
- Tapping the Chart tab produced **zero** `loadUrl` / `onProgressChanged` events — no navigation; candles already rendered ~1 s later at screenshot time.

## Mechanism stack → decompiled classes

1. **Engine prewarm at splash**
   - `webview/engine/impl/startup/WebViewStartUpDriverImpl.startUp()` → `WebViewCompat.startUpWebView(context, WebViewStartUpConfig.Builder(executor).setShouldRunUiThreadStartUpTasks(true).build(), receiver)`.
   - `ProcessGlobalConfig().setUiThreadStartupModeV2(context, 3)` applied before first WebView.
   - Trigger: `root/presenter/delegate/StartupDelegate` (ctor, i.e. during splash) → `main/interactor/StartUpInteractorImpl.startWebViewEngine()` → `WebEngineStartupServiceImpl.start()` → state machine `Idle → Starting → Settled/Unavailable` in `WebViewEngineImpl` (modes: NO_PROVIDER / FIRST_USE / BACKGROUND).
2. **Eager tab creation**: `main/router/TabViewNavigatorImpl` — `FragmentPagerAdapter` over 5 tabs with `tabView.setOffscreenPageLimit(fragments.size())`; chart fragment + WebView session boot while user is on the Watchlist tab.
3. **App-level WebView singleton**: `feature/chart/impl/service/ChartServiceImpl` holds the session in a shared `ChartWebSessionStore` (`closeOldSetNew`). `core/view/custom/network/WebSessionView.addWebviewFromSession()` re-parents the live WebView into the screen; fullscreen toggles re-parent it back. Defensive recreation: `WebViewSessionBuilder.tryBuild` retries 5× at 2.5 s intervals on render-process death.
4. **Skeleton chart**: `ChartFragment` fields `skeletonChartIv` (ImageView, `R.id.chart_iv_skeleton`), `skeletonContainer`, `reinflateSkeleton()` for theme/land variants. `bindState(WebPageState)`: `isLoading` → skeleton visible; `isReady` → swap in chart panel.
5. **Bundled bridge, remote page, native data**:
   - `assets/feature_chart_kotlin_js_client.js` (368 KB, Kotlin→JS UMD) — native↔chart bridge, `Message::Connection` handshake over `postMessage`.
   - `assets/pushstream_js_client.js` (46 KB) realtime client; `assets/inline_scripts.js` installs `window.AppQuoteSnapshotProvider` (pre-seeded quote snapshot: ch, lp_time, chp, lp, rtc, …) so the page has data before any fetch.
   - Chart page: `Urls.CHART_URL = HOST_URL + "chart/?mobileapp_new=true"` (network) under `settings.setCacheMode(LOAD_DEFAULT)` + DOM storage → HTTP cache serves all runs after first.
   - Bars flow over native websockets (`pushstream.tradingview.com`, `quotes.tradingview.com`) through `feature/webchart/implementation/network/chartsession/ChartSessionConnect` + `lib/barbuilder`, pushed into the page via the bridge.
6. **Load flow details**: `ChartInteractorImpl.redirectChart` → `switchToLoading()` → `updateThemeCookie(isDark)` (native cookie, no theme flash) → `headersService.initWebDefaultHeaders(ua, url)` → `webSession.loadUrl(urlWithTheme, headers)`. Custom UA, locale query param, theme param.
7. **Startup hygiene**: `assets/dexopt/baseline.prof` baseline profile; `WebView.setWebContentsDebuggingEnabled(debug)`; optional software layer `setLayerType(1, null)` behind remote config for bad GPU platforms (`WebViewSoftLayerPlatforms`); `onConsoleMessage` pipes chart console to logcat (`[CHART CONSOLE]`).

## Porting notes (pure native Android/iOS)

- Keep the WebView in an application-scoped session object; screens re-parent, never own.
- Await the engine state machine before constructing WebViews (`WebViewCompat.startUpWebView` receiver).
- On process death (`onRenderProcessGone`), recreate with bounded retries rather than crashing the screen.
