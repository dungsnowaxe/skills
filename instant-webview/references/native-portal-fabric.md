# Native WebView Portal on React Native Fabric (iOS & Android)

Reference blueprint and production gotchas for **T1b (Native View Portal)** in Expo Modules / React Native New Architecture (Fabric), validated via live A/B benchmarking on iOS (`iPhone 18 Pro`, iOS 27.2) and Android (`Pixel_8_Pro`, API 35).

## 1. Architecture Overview

Two native views + a process-wide weak registry keyed by `portalKey`:

- **`SourceView`** — mounted once at app root, parked offscreen at real target dimensions (`left: -2000`, `width: windowWidth`, `height: targetHeight`). React renders `<WebView />` (and optional stale-content mask) as direct children of `SourceView`.
- **`SlotView`** — mounted inline inside any pushed screen or `ScrollView` with `portalKey` and `active` props. When `active && attachedToWindow`, the registry moves `SourceView`'s direct native children into `SlotView`. When deactivated or detached, children return to `SourceView`.

### OTA-Safe JS Wrapper

Never fall back to a root overlay on older native binaries lacking the module; fall back cleanly to an inline WebView:

```ts
import {
  requireNativeViewManager,
  requireOptionalNativeModule,
} from 'expo-modules-core';

const nativeModule = requireOptionalNativeModule('PrewarmedChartPortal');
export const isNativePortalAvailable = nativeModule != null;

export const PortalSourceView = isNativePortalAvailable
  ? requireNativeViewManager('PrewarmedChartPortal', 'SourceView')
  : null;

export const PortalSlotView = isNativePortalAvailable
  ? requireNativeViewManager('PrewarmedChartPortal', 'SlotView')
  : null;
```

## 2. iOS (`ExpoView` / UIKit / Fabric) Gotchas

1. **Fabric unmount assertion crash (`childComponentView.superview == self.currentContainerView`)**:
   Because children are reparented into `SlotView`, React Native Fabric's default `unmountChildComponentView` asserts that the child's `superview` is still `SourceView`. Override both hooks on `SourceView` and track `portalChildren` explicitly:
   ```swift
   public override func mountChildComponentView(_ childComponentView: UIView, index: Int) {
     let clamped = min(max(index, 0), portalChildren.count)
     portalChildren.insert(childComponentView, at: clamped)
     let host = PortalRegistry.shared.activeHost(for: self, key: portalKey)
     host.insertSubview(childComponentView, at: min(clamped, host.subviews.count))
     if !host.bounds.isEmpty { childComponentView.frame = host.bounds }
   }

   public override func unmountChildComponentView(_ childComponentView: UIView, index: Int) {
     portalChildren.removeAll { $0 === childComponentView }
     childComponentView.removeFromSuperview()
   }
   ```
2. **Preserve `WKWebView`'s compositor**:
   Move children into `SlotView` using `addSubview(child)` **without** calling `child.removeFromSuperview()` first. UIKit moves the view within the same `UIWindow` in a single CoreAnimation transaction without tearing down `WKWebView`'s compositor.
3. **iOS Accessibility tree ~50-view depth cap**:
   Do **not** insert an intermediate `PortalContentContainerView` inside `SourceView` or extra wrapper `<View>`s around `SlotView`. Reparent `SourceView`'s direct children so the WebView stays at the same hierarchy depth as an inline WebView and exposes inner DOM/iframe accessibility nodes.

## 3. Android (`ExpoView` / Kotlin / Fabric) Gotchas

1. **Register `GroupView` child hooks on `SourceView`**:
   Wire `AddChildView`, `GetChildCount`, `GetChildViewAt`, `RemoveChildView`, and `RemoveChildViewAt` in `ModuleDefinition` to `SourceView`'s `portalChildren` list so Fabric tracks virtual children cleanly even while reparented into `SlotView`.
2. **`react-native-screens` exit-transition `IllegalStateException` & ANR**:
   When popping a screen on Android, `SlotView.onDetachedFromWindow()` fires synchronously inside Fabric's `SurfaceMountingManager.removeViewAt`. Meanwhile, `react-native-screens` exit animations keep `child.mParent` set in `mDisappearingChildren` if you only call `parent.removeView(child)`. Calling `addView()` throws `IllegalStateException: The specified child already has a parent` (crash / ANR).
   - **Fix A — safe detach helper**:
     ```kotlin
     private fun detachFromCurrentParent(child: View): Boolean {
       val parent = child.parent as? ViewGroup ?: return true
       child.clearAnimation()
       parent.endViewTransition(child)
       parent.removeView(child)
       return child.parent == null
     }
     ```
   - **Fix B — defer reattach on window detach**:
     When `SlotView.onDetachedFromWindow()` deactivates the slot, defer returning children to `SourceView` via `source.post { reconcileSource(source, key) }` so you never mutate the view hierarchy mid-`removeViewAt`.
3. **`ExpoView` extends horizontal `LinearLayout`**:
   Without explicit stacking, sibling children (e.g., `<WebView />` + `<StaleMask />`) lay out side-by-side instead of overlapping! On **both** `SourceView` and `SlotView`, set `override val shouldUseAndroidLayout = true` and measure/layout every child to `(0, 0, w, h)` with `MeasureSpec.EXACTLY` in `onLayout` and on attach.

## 4. Empirical A/B Benchmark Receipts (Scrollable Stack Screen)

Measured on a production trading app (TradingView v33 WebView inside a scrollable `ScrollView` with pull-to-refresh, floating bottom bar, and stacked navigation; iPhone 18 Pro Simulator + Pixel 8 Pro Emulator):

| Metric | Baseline (Inline Cold) | Tier 1+2 (Prefetch + Keep-Alive + Imperative Bridge) | Tier 3B (JS Root Overlay) | Tier 3A (Native Portal — Winner) |
|---|---:|---:|---:|---:|
| Cold Open #1 (TTFC) | `4,228 ms` | `3,432 ms` (`-19%`) | `1,149 ms` (`-73%`) | **`1,342 ms`** (`-68%`, 3.15× faster) |
| Tab Switch Return | `2,992 ms` | `385 ms` (`-87%`) | `416 ms` (`-86%`) | **`461 ms`** (`-85%`, 6.5× faster) |
| Warm 2nd Open | `3,733 ms` | `3,245 ms` (`-13%`) | `1,017 ms` (`-73%`) | **`1,251 ms`** (`-67%`, 3.0× faster) |
| Stacked Open | `4,643 ms` | `3,070 ms` (`-34%`) | `1,234 ms` (`-73%`) | **`861–1,255 ms`** (`-73%` to `-82%`) |
| Initial Mount Commit | `225.37 ms` | `146.45 ms` | `160.85 ms` | **`141.89 ms`** (`-37%`) |
| Android Warm Same-Chain | — | — | — | **`1,052 ms`** (`0.0 px` post-PTR drift) |
| iOS Edge Swipe-Back | Native 1:1 | Native 1:1 | **FAIL** (frozen at `x=0`) | **PASS** (1:1 native) |
| Pull-to-Refresh Z-Order | Behind chrome | Behind chrome | **FAIL** (covers bottom pill) | **PASS** (behind chrome) |
| Post-PTR Alignment | `0 px` drift | `0 px` drift | **FAIL** (`+14 px` drift) | **PASS** (`0.0 px` drift) |
