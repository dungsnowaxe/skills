---
name: react-escape-hatches
description: Use when writing or reviewing React refs, DOM access, Effects, Effect Events, custom Hooks, dependency arrays, or unnecessary-Effect lint rules. Covers stale closures, duplicate subscriptions, and state mirrored from props. For performance alone use vercel-react-best-practices.
---

# React escape hatches

Check the installed React version before choosing APIs. If unknown, give a compatible solution and label version-specific alternatives. Consult the [React references](references/sources.md) for API details.

## Decide what triggers the work

- **Render:** Derive values from props and state, including filtered counts and selected items by ID. Use a `key` on the smallest subtree that should reset when identity changes.
- **User action:** Perform the action, update related state and notify the parent in the same handler. A purchase belongs in submit, not in an Effect watching a flag.
- **External store:** Read snapshots with `useSyncExternalStore`. Custom Hooks share logic, not state.
- **External synchronization:** Give each independent process its own Effect. Reserve `useLayoutEffect` for work that must finish before paint.

## Keep subscriptions correct

Include reactive inputs used by setup and cleanup. Move options inside the Effect and depend on their primitive inputs. Append with `setMessages(prev => [...prev, incoming])`; keep side effects outside updaters. Fix the code rather than suppressing `exhaustive-deps`.

Keep setup synchronous. Return cleanup that removes listeners, disconnects the same resource, clears timers or aborts/ignores stale requests. Verify setup → cleanup → setup works under Strict Mode without a run-once guard.

Separate **what restarts synchronization** (room ID) from **what a callback reads at delivery** (mute, theme):

- React 19.2+: accept an ordinary callback and wrap it with `useEffectEvent` inside the Hook owning the Effect. Call the Effect Event only from that Hook's Effects, their callbacks or another local Effect Event. Omit it from dependencies. Pass ordinary functions across component/Hook boundaries and use ordinary handlers for clicks.
- Earlier versions: initialize a ref with the current value, update it after commit in a separate Effect keyed by that value, and read it in the listener. Writing during render can leak uncommitted values.
- Capture the source ID in setup and pass it to the callback, or ignore obsolete deliveries. Use the actual subscription contract; don't assume the emitter supplies event metadata.

## Refs and DOM

Keep Hooks at the top level. Read or write refs in handlers or Effects, except predictable lazy initialization. Ref changes don't trigger renders.

For dynamic lists, keep one ref to a Map keyed by stable row IDs. In callback refs, register nodes and delete on `null`; return nothing for React 18 compatibility. React 19 also supports returned cleanup.

Expose a narrow API with `useImperativeHandle`. Use `forwardRef` when supporting React 18; React 19 accepts `ref` as a prop. Look up nodes at call time, handle missing nodes and ensure focus targets are focusable. Leave React-managed children to React.

For requested lint enforcement, follow [lint.md](lint.md) for Oxlint or existing ESLint setups, rule selection and rollout. Keep tooling changes out of unrelated fixes.
