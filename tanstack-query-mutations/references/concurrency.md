# Concurrent optimistic writes

## Cancellation and deferred invalidation

TkDodo identifies two races: an existing refetch can overwrite optimism, and an earlier mutation can start a refetch while a later mutation is still pending. Await cancellation before writing the cache. For overlapping mutations with compatible reconciliation, invalidate only when the settling mutation is the last relevant pending write.

Read `queryClient.isMutating` inside `onSettled`, immediately before invalidation. The settling mutation is still counted, so the condition is `=== 1`. A value captured from `useIsMutating` can be stale. Filter by a meaningful `mutationKey` so unrelated writes do not suppress reconciliation.

Illustrative React v5 fragment; it shows only the settlement guard:

```ts
mutationKey: ['records', 'write', recordId],
onSettled: () => {
  if (
    queryClient.isMutating({
      mutationKey: ['records', 'write', recordId],
      exact: true,
    }) === 1
  ) {
    return queryClient.invalidateQueries({
      queryKey: ['records', 'detail', recordId],
      exact: true,
    })
  }
},
```

Source: [TkDodo's concurrent optimistic updates article](https://tkdodo.eu/blog/concurrent-optimistic-updates-in-react-query).

## Additional design checks

The guard does not solve every concurrency problem. Derive these decisions from the application's cache topology and server contract:

- **Coverage of skipped invalidations.** Every suppressed query must eventually be reconciled. Grouping writes to different records while the final mutation invalidates only its own detail query leaves earlier details stale. Use per-record guards for details, or track the union of affected keys and reconcile that union when the group finishes.
- **Shared lists.** Per-record guards alone do not protect a list modified by several records. Coordinate list invalidation across all relevant writers while preserving independent detail reconciliation. Do not choose a broad group unless its final reconciliation covers that group's affected queries.
- **Rollback ownership.** An early failure must not restore a snapshot that erases a later optimistic or confirmed change. Pick a recovery strategy that preserves other writes. Inverse patches need ownership/order checks too, especially for writes to the same field.
- **Server responses and order.** An older success response can overwrite newer optimism even when refetches are guarded. Merge only compatible responses, defer replacement while conflicting writes remain, or use a confirmed-state/pending-operation model. Client completion order is not evidence of server commit order.
- **List semantics.** Edits may change filter membership, ordering, or pagination. Recompute only rules the client actually knows; otherwise reconcile those views with the server.

When verification is needed, control request completion order and assert that the later optimistic change survives an earlier success, failure, or refetch, and that all affected queries eventually reflect server state. These checks complement the article's invalidation pattern; they are not guarantees provided by `isMutating`.
