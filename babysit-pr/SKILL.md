---
name: babysit-pr
description: Commit scoped changes, open or resume a GitHub pull request, and babysit it through CI, conflicts, and applicable reviews (including Greptile) until it is ready to merge. Use for requests to ship changes through PR review or to babysit an existing PR.
---

# Babysit a pull request

## Publish or resume

For an existing PR, start from its URL or number. Confirm the repository, base, head branch, and current head SHA before changing anything. For new work, inspect the intended diff, existing branch PRs, repository instructions, hooks, and PR template. Preserve unrelated working-tree edits. Use a separate worktree if the PR branch needs isolation.

Stage only the intended paths or hunks. Run the repo’s relevant checks, inspect the staged diff, and commit using the repo’s actual message rules, including any scope or emoji requirement. Push to the PR’s head branch and reuse its open PR, or create one against the intended base with a focused summary and accurate test results. Honor requested draft status.

## Stay with the PR

Use the available GitHub integration or CLI. Inspect checks, mergeability, review decisions, unresolved threads, and bot summaries. With the CLI, start with `gh pr view` and `gh pr checks`. Inspect failed job steps with `gh run view` and use the review-thread API when you need resolution state. A checks watcher alone misses review comments and conflicts.

- **Failing CI.** Read the first actionable error from the failing job for this revision. For typecheck, reproduce the CI command with the same workspace, configuration, and generated-type prerequisites. For commitlint, identify whether it validates the PR title, a commit range, or a proposed merge message. Correct the input it actually rejected. A new conforming commit leaves an invalid earlier message in the checked range. Preserve hooks and checks. Get authorization for any required rewrite of published history and protect concurrent work with an explicit expected-head lease.
- **Conflicts.** Fetch the current base and PR head. Follow the repo’s integration strategy, preserve the intent of both sides, inspect the combined diff, and rerun affected checks. If resolving a conflict requires a product decision you cannot infer, identify the specific choice.
- **Review findings.** Check each actionable finding against the current code. Fix valid in-scope findings, verify, and push. If a finding is obsolete or incorrect, cite the code or check that demonstrates it. Follow repository conventions and the user’s authorization for posting replies or resolving threads. Leave decisions requiring a maintainer visible.
- **Greptile.** When requested or expected for this PR, inspect its check, review, or PR summary comment, including edits to an existing summary. Find which revision it reviewed and apply the repository’s or user’s acceptance criterion. If no numeric threshold is specified, use the verdict and outstanding findings. After pushing fixes, verify a fresh review covers them. If review requires a manual trigger, use the repository’s documented mechanism within authorization once per relevant revision. A missing, pending, or stale review leaves this gate open.

While CI or automated review is progressing, wait and poll at a reasonable interval. After every push, including someone else’s, refresh the remote head and reassess affected checks and reviews. Retry a plausibly transient job once, then investigate a repeat failure. Avoid empty commits, repeated bot pings, or rerunning a deterministic failure without a change.

## Finish

Immediately before reporting readiness, refresh the PR. Verify the same head is still open, out of draft, conflict-free, and satisfies the applicable checks, review requirements, and Greptile criterion. Investigate unexpected missing checks or an unknown merge state. If the head changed during verification, check the new revision.

Report the PR link, verified head SHA, and the evidence for readiness. Leave merging and enabling auto-merge to a separate user instruction. If only an external action remains (for example, required human approval, unavailable CI capacity, or permission to update the branch), report the exact blocker, supporting link, and who can unblock it. If the PR was closed or merged while monitoring, report its observed state.
