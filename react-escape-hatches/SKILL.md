---
name: react-escape-hatches
description: Apply React Escape Hatches correctness patterns for refs, Effects, Effect Events, custom Hooks, and when not to use them. Use when writing or reviewing useEffect/useLayoutEffect, useRef, useEffectEvent, DOM access, effect dependency arrays, derived state via effects, or when the user mentions escape hatches, synchronizing with external systems, or You Might Not Need an Effect. Prefer this over vercel-react-best-practices for paradigm/correctness; use that skill for performance. Also use when adding or tightening Oxlint or ESLint rules for unnecessary Effects.
---

# React Escape Hatches

Correctness guide from [React Escape Hatches](https://react.dev/learn/escape-hatches). Escape hatches step outside React to talk to non-React systems. Most app logic should not rely on them.

**Not** a performance guide. For waterfalls, bundles, and re-render perf, use `vercel-react-best-practices` instead. Overlap (derived state, move logic to events) is intentional; apply both when both apply.

## When to apply

- Adding or changing `useEffect`, `useLayoutEffect`, `useRef`, `useImperativeHandle`, or `useEffectEvent`
- Focusing, measuring, scrolling, or otherwise touching the DOM
- Syncing with widgets, browser APIs, WebSockets, or other external systems
- Effect deps feel wrong, or someone wants to omit deps / disable the linter
- Reviewing “state + effect” that might belong in render or an event handler
- Installing or configuring lint rules for unnecessary Effects

## Decision checklist

Choose the simplest tool for each concern. A component can use several of these patterns together.

1. **Need a value for rendering?** → Derive it from props/state during render (memoize only if expensive). Use state for values that change independently; use a lazy `useState` initializer for expensive setup, not an Effect.
2. **Need to remember something without re-rendering** (timer ID, imperative instance)? → `useRef`. Don't use a ref to drive rendering.
3. **Need a DOM node** (focus, scroll, measure, imperative widget)? → Attach a ref. For user-triggered work, use the event handler; for synchronization that follows a commit, use an Effect.
4. **Responding to a user action** (click, submit, drag)? → Do the work in the handler. Calculate related state updates together instead of chaining Effects. A purchase POST belongs in the click handler; logging a page view can belong in an Effect.
5. **Resetting state when an identity changes?** → Use a `key` to reset the relevant subtree. For partial resets, first try deriving the value (e.g. store a selected ID, derive the selected item); if unavoidable, React documents a guarded same-component state adjustment during render.
6. **Notifying a parent of a change?** → Lift state or notify the parent in the same handler. Fetch shared data where it's owned and pass it down; return Hook results instead of mirroring them into a callback from an Effect.
7. **Rendering a snapshot of an external store** (online status, third-party store)? → `useSyncExternalStore`, not an Effect that subscribes and calls `setState`.
8. **Need to stay synchronized with an external system?** → Use `useEffect` with cleanup. Use `useLayoutEffect` only when the work must finish before paint (e.g. measuring and positioning a tooltip). Review dependencies and separate non-reactive Effect Events as needed.
9. **Sharing stateful logic across components?** → Extract a focused custom Hook; each call has its own state.

## Core rules

### Refs

- Refs persist across renders; changing `ref.current` does not re-render. Read and write refs from handlers or Effects, not during render. The narrow exception is predictable lazy initialization (e.g. `if (ref.current === null) ref.current = new VideoPlayer()`).
- React attaches DOM refs at commit, not during render. Handle `null` when the node isn't attached. On React 19+, ref callbacks can return cleanup, useful when keeping a `Map` of nodes by ID; on React 18, remove entries when the callback receives `null`.
- Use DOM refs for focus, scrolling, and measurement; don't add or remove children React manages. For third-party integrations that must see a DOM update immediately in a handler, [`flushSync`](https://react.dev/reference/react-dom/flushSync) is a last resort.
- Expose a small imperative API with [`useImperativeHandle`](https://react.dev/reference/react/useImperativeHandle) (e.g. `focus()`) instead of a whole DOM node. A function component can receive `ref` as a prop in React 19+; React 18 requires `forwardRef`.

### Effects and cleanup

- Treat each Effect as one independent synchronization process. React runs setup after commit, cleans up with the old values before re-running setup with new values, and cleans up again when the Effect is removed.
- Without a dependency array, the Effect runs after each commit of the component; `[]` means no reactive dependencies; `[a, b]` re-synchronizes when either value changes (`Object.is`). An empty array is not a guarantee of “once ever.”
- Root Strict Mode stress-tests setup → cleanup → setup in development. Fix missing cleanup (disconnect, unsubscribe, clear timers); don't use a ref to hide extra setup.
- Put truly app-wide initialization in the app entry point, not a component Effect that repeats on remount. Keep per-component setup with its cleanup.
- Prefer the project's existing data-fetching approach over ad hoc fetching in Effects. If an Effect must fetch, keep setup synchronous and abort the request or ignore stale results in cleanup so an older response can't overwrite newer data.

### Dependencies

- Include every reactive value read by setup or cleanup (props, state, and values declared or calculated in the component). A local `useRef` object and state setters have stable identity; `ref.current` is mutable, not reactive.
- Change the code, not the dependency list: split unrelated sync processes, hoist constants, create dynamic objects/functions inside the Effect, depend on the primitive values you actually need, or use a state updater (`setCount(c => c + 1)`) when only calculating from previous state. Don't suppress `exhaustive-deps`.

### Effect Events

- `useEffectEvent` (React 19.2+) reads the latest committed props and state without re-synchronizing. Use it for genuinely non-reactive logic, e.g. read `theme` for a connection notification while keeping `roomId` reactive for the connection itself. Pass the triggering value as an argument when it must describe that specific event.
- Keep Effect Events local: call them from an Effect (including its callbacks) or another Effect Event in the same component or Hook. Don't call them from UI handlers or pass them to other components or Hooks. Don't add them to dependency arrays (identity is intentionally unstable), or use them to hide values that should trigger synchronization.

### Custom Hooks

- Custom Hooks share stateful logic, not state. Prefer purpose-specific APIs such as `useChatRoom(options)` over lifecycle wrappers like `useMount(fn)` that can hide reactive dependencies.
- Pass inputs as reactive arguments, return the state/refs/actions callers need, and keep setup and cleanup inside the Hook. If a callback prop is truly non-reactive, wrap it in an Effect Event inside the Hook; don't pass an Effect Event in from the caller.

## Lint: enforce what can be enforced

Mechanical patterns → lint. Judgment (is this a real external system?) → this skill + review.

### Required baseline

Prefer **Oxlint** for new lint setups; keep **ESLint** in projects that already use it unless a migration is requested. Enable both Rules of Hooks and exhaustive dependencies: `react/rules-of-hooks` and `react/exhaustive-deps` in Oxlint, or `react-hooks/rules-of-hooks` and `react-hooks/exhaustive-deps` in ESLint. See [lint.md](lint.md) for both configurations and optional companion rules.

### Unnecessary Effects

When adding enforcement, consider [`eslint-plugin-react-you-might-not-need-an-effect`](https://github.com/NickvanDyke/eslint-plugin-react-you-might-not-need-an-effect) (ESLint and Oxlint):

| Rule | Catches |
|------|---------|
| `no-derived-state` | `setState` in Effect to mirror props/state |
| `no-chain-state-updates` | cascading `setState` chains in Effects |
| `no-event-handler` | “submit flag” / prop-change as fake events |
| `no-adjust-state-on-prop-change` | partial state adjust on prop change |
| `no-reset-all-state-on-prop-change` | full reset → should use `key` |
| `no-pass-live-state-to-parent` | `onChange(state)` from Effect |
| `no-pass-data-to-parent` | fetch-then-callback-to-parent via Effect |
| `no-external-store-subscription` | store subscribe → use `useSyncExternalStore` |
| `no-initialize-state` | `useEffect(() => setState(...), [])` init |

Start with `recommended` (warnings); promote to `strict` after triage. If the plugin flags a legitimate Effect, keep any suppression narrow and name the external system in the reason. Don't suppress dependency rules to control timing.

### What still needs review

Linters can catch some misuse (including some invalid Effect Event call sites). Review whether the external sync is necessary, cleanup actually undoes setup, Effect Event logic should be non-reactive, and the Hook or `key` boundary matches the feature.

## Agent workflow

When editing React that touches escape hatches:

1. Run the [decision checklist](#decision-checklist) before adding an Effect or ref.
2. If an Effect remains, ensure cleanup, correct reactive deps, and Effect Events where needed.
3. If the repo lacks hooks + unnecessary-effect lint and the user asked for enforcement (or is open to harness hardening), add the config from [lint.md](lint.md)—do not drive-by install otherwise.
4. Prefer deleting unnecessary Effects over memoizing around them.
5. For perf-only refactors (bundle, waterfalls, rerenders), switch to / also apply `vercel-react-best-practices`.

## Official docs

- [Escape Hatches](https://react.dev/learn/escape-hatches)
- [Referencing Values with Refs](https://react.dev/learn/referencing-values-with-refs)
- [Manipulating the DOM with Refs](https://react.dev/learn/manipulating-the-dom-with-refs)
- [Synchronizing with Effects](https://react.dev/learn/synchronizing-with-effects)
- [You Might Not Need an Effect](https://react.dev/learn/you-might-not-need-an-effect)
- [Lifecycle of Reactive Effects](https://react.dev/learn/lifecycle-of-reactive-effects)
- [Separating Events from Effects](https://react.dev/learn/separating-events-from-effects)
- [Removing Effect Dependencies](https://react.dev/learn/removing-effect-dependencies)
- [Reusing Logic with Custom Hooks](https://react.dev/learn/reusing-logic-with-custom-hooks)
- [`useEffectEvent`](https://react.dev/reference/react/useEffectEvent)
