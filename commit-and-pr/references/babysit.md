# Babysit a pull request

## Stay with the PR

Respect any monitoring-only limits. For authorized fixes, follow the parent skill’s scope, checks and commit rules. Use the available GitHub integration or CLI. Inspect checks, mergeability, review decisions, unresolved threads, and bot summaries. With the CLI, start with `gh pr view` and `gh pr checks`. Inspect failed job steps with `gh run view` and use the review-thread API when you need resolution state. A checks watcher alone misses review comments and conflicts.

- **Failing CI.** Read the first actionable error from the failing job for this revision. For typecheck, reproduce the CI command with the same workspace, configuration, and generated-type prerequisites. For commitlint, identify whether it validates the PR title, a commit range, or a proposed merge message. Correct the input it actually rejected. A new conforming commit leaves an invalid earlier message in the checked range. Preserve hooks and checks. Get authorization for any required rewrite of published history and protect concurrent work with an explicit expected-head lease.
- **Conflicts.** Fetch the current base and PR head. Follow the repo’s integration strategy, preserve the intent of both sides, inspect the combined diff, and rerun affected checks. If resolving a conflict requires a product decision you cannot infer, identify the specific choice.
- **Review findings.** Check each actionable finding against the current code. Fix valid in-scope findings, verify, and push. If a finding is obsolete or incorrect, cite the code or check that demonstrates it. Follow repository conventions and the user’s authorization for posting replies or resolving threads. Leave decisions requiring a maintainer visible.
- **Greptile.** When requested or expected for this PR, inspect its check, review, or PR summary comment, including edits to an existing summary. Find which revision it reviewed and apply the repository’s or user’s acceptance criterion. If no numeric threshold is specified, use the verdict and outstanding findings. After pushing fixes, verify a fresh review covers them. If review requires a manual trigger, use the repository’s documented mechanism within authorization once per relevant revision. A missing, pending, or stale review leaves this gate open.

After every push, including someone else’s, refresh the remote head and reassess affected checks and reviews. Retry a plausibly transient job once, then investigate a repeat failure. Avoid empty commits, repeated bot pings, or rerunning a deterministic failure without a change.

## Wait between rounds

Wait with the skill’s `scripts/wait-pr.sh <pr-url>`, adding `--head <sha>` after you push. Run it in the background (Bash `run_in_background`, or an unawaited command in a REPL) and end your turn or keep working. Its exit notifies you, and the user can talk to you meanwhile. It listens for GitHub events with `gh event listen` and polls every 30 seconds where events aren’t available. It returns when a check fails, all checks finish, a review or non-bot comment arrives, the head moves, a conflict appears or the PR closes. Its summary names failing checks with links, so read logs and threads only for what it reports. Exit 8 means the 30-minute default timeout passed with work pending: start it again, or report what is still pending.

Each check-in re-reads the whole conversation, while waiting itself costs nothing, so wake only when something changed. Don’t sleep before a check, run `gh pr checks --watch` in the foreground or poll from your own turns. A foreground watch blocks the user, misses reviews and conflicts, and is cut off at the shell timeout before slow jobs finish. If the script can’t run, use one background command that exits when the state changes.

## Finish

For a draft, monitor checks and reviews that run in draft mode. Once those settle, report the results and any gates deferred until publication. Leave it in draft and do not claim merge readiness or wait indefinitely for draft-only blockers.

Immediately before reporting readiness, refresh the PR. Verify the same head is still open, out of draft, conflict-free, and satisfies the applicable checks, review requirements, and Greptile criterion. Confirm the local branch has no commits missing from that head, so no fix is left unpushed. Investigate unexpected missing checks or an unknown merge state. If the head changed during verification, check the new revision.

Report the PR link, verified head SHA, and the evidence for readiness. If only an external action remains (for example, required human approval, unavailable CI capacity, or permission to update the branch), report the exact blocker, supporting link, and who can unblock it. If the PR was closed or merged while monitoring, report its observed state.
