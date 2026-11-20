---
name: tanstack-query-mutations
description: Implement, debug, or review mutations and optimistic updates only in repositories that use TanStack Query (React Query or another TanStack Query adapter). Apply when the task concerns mutation lifecycle, mutation-driven cache updates or invalidation, rollback, or overlapping optimistic writes. Exclude query-only fetching, unrelated UI work, and repositories without TanStack Query.
---

# TanStack Query Mutations

## Scope and version

Apply only when both conditions hold:

- The relevant repository or workspace package uses TanStack Query. Confirm from dependencies, imports, or existing integration; a transitive dependency alone is insufficient. Legacy `react-query` counts, but requires its own version's API.
- The requested work concerns mutations or optimistic updates. Having the dependency does not activate this skill for unrelated work.

Identify the installed version and framework adapter from the package manifest and lockfile. Follow the repository's query-key factories, mutation wrappers, and cache conventions. Do not introduce optimistic behavior or upgrade the library unless the task calls for it.

Verify unfamiliar or version-sensitive APIs against matching documentation and installed types. Follow repository documentation-fetching instructions; use Context7 when available, otherwise official versioned docs. The examples linked below target React v5; adapt them rather than assuming every v5 release or adapter has identical callback signatures.

## Choose the update strategy

- For ordinary mutations, keep the existing success, error, and reconciliation behavior unless the task requires a change. Decide which server responses can update caches directly and which affected queries need invalidation.
- For optimistic results shown in one view, prefer rendering pending mutation variables when it meets the task. In React, `useMutationState` with a `mutationKey` and pending filter can expose multiple concurrent entries across components. Render each entry with a stable identity; do not treat one mutation observer's latest variables as every pending operation.
- For optimistic results shared by cache consumers, update the query cache. Determine the affected detail, list, filtered, paginated, and infinite-query shapes before writing. Preserve immutability, page structure, and absent-cache behavior.
- If the server transformation cannot be predicted reliably, use pending UI and server reconciliation rather than duplicating complex server rules speculatively.

## Mutation lifecycle and recovery

For cache optimism, await cancellation of queries that could overwrite the update, capture the rollback information, and then apply the optimistic change in `onMutate`. Return recovery data for the appropriate error callback. Distinguish that returned value from the newer mutation-function context containing `client`; check the installed callback types.

Define failure recovery explicitly. A whole-cache snapshot is suitable only when restoring it cannot erase another operation's changes. Under overlap, use a scoped inverse update, recomputation from a confirmed base plus pending operations, or prevent overlapping optimistic writes when product behavior permits. Handle absent snapshots deliberately: `setQueryData(key, undefined)` does not remove an optimistic cache entry.

Place required cache maintenance in mutation options or the repository's durable mutation abstraction. In React, callbacks supplied to individual `mutate` calls can be skipped after unmount and behave differently for consecutive calls. Return or await reconciliation promises when pending state should last through the refetch. Inspect global `MutationCache` callbacks as well as local callbacks for duplicate or conflicting invalidations.

## Concurrent optimism

Read [references/concurrency.md](references/concurrency.md) when writes can overlap, an optimistic view flickers, or a proposed change guards invalidation. It explains cancellation, live mutation counts, invalidation-group coverage, rollback conflicts, and stale server responses. Do not apply a last-mutation guard mechanically to every mutation.

## Verify the changed behavior

Use the repository's existing checks appropriate to the change. For concurrency fixes, verify observable UI/cache behavior with controlled request ordering, not only callback invocation counts. Cover the relevant ordering: a refetch already running at mutation start; one write settling while another is pending; reverse completion; and one write failing after another has changed the cache. Include shared-list or filter membership behavior when affected. Avoid adding broad test infrastructure for a small change.

## Sources

- [TanStack Query optimistic updates](https://tanstack.com/query/latest/docs/framework/react/guides/optimistic-updates) — UI versus cache approaches and recovery.
- [TanStack Query mutations](https://tanstack.com/query/latest/docs/framework/react/guides/mutations) — callback lifecycle and consecutive mutations.
- [TkDodo: Concurrent Optimistic Updates in React Query](https://tkdodo.eu/blog/concurrent-optimistic-updates-in-react-query) — cancellation and scoped invalidation under overlap.

Consult documentation matching the installed version when applying these sources.
