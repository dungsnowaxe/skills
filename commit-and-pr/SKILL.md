---
name: commit-and-pr
description: Use when asked to commit, push, open a pull request (including a draft), or babysit an existing PR through CI and review. Not for implementation alone, writing a proposed PR body, or a read-only PR review.
---

# Commit and PR workflow

## Choose the stopping point

- **Commit:** Commit only the requested changes. Stop before pushing unless also requested.
- **Push:** Push existing commits to the confirmed destination. A push alone does not authorize a new commit, PR or monitoring.
- **Open a PR:** Only an explicit request to open or create a PR authorizes creation. Commit and push the intended changes as needed. Reuse a matching open PR instead of creating a duplicate.
- **Babysit or resume a PR:** Identify the existing PR by URL, number or unambiguous branch match. If missing, report that rather than creating one. A babysitting request includes committing and pushing necessary in-scope fixes unless the user limits it to observation.

For either PR path, start monitoring automatically once the PR exists unless the user opts out (e.g. “don't wait for CI”). A review, status query or request for a draft description is not a publishing request. Merging, enabling auto-merge and marking a draft ready each require separate explicit authorization.

## Prepare the requested changes

Confirm the repository, branch and intended diff. For PRs, verify the base, head branch, remote and existing PRs before publishing. For an existing PR confirm its current head SHA before edits. Preserve unrelated edits, including staged changes; isolate the PR in a separate worktree when needed.

Before committing, run relevant checks, stage only intended paths or hunks and inspect the full staged diff. Keep hooks enabled. Before pushing, verify the outgoing commits and destination.

## Commit messages and PR titles

Check the Git root and hook/CI working directories for `.commitlintrc*`, `commitlint.config.*`, package manifest settings and custom paths in scripts, `commit-msg` hooks and CI. A dependency alone doesn't establish a rule. Resolve inherited rules, overrides and parsers with installed tooling. Validate the actual input: individual commits, commit range, PR title or squash message. Report unresolved rules.

Where the repository has no rules:

- Use `type(scope)!: summary` with optional scope and `!`. Choose `feat`, `fix`, `docs`, `style`, `refactor`, `test`, `chore`, `build` or `perf` to match the change.
- Start with a lowercase imperative verb, omit trailing punctuation and aim for a header or title of at most 50 characters. Separate body and footers with blank lines; wrap body prose at 72 characters.
- Flag breaking changes with `!` or a `BREAKING CHANGE:` footer. Explain impact and migration. Include relevant issue references.

## Publish and follow through

For a new PR, follow the template, explain what changed and why, and report actual check results. Honor requested draft status. Use a closing keyword such as `Closes #12` only when the PR fully resolves the issue; otherwise write `Refs #12` and tell the user the issue will stay open. Closing keywords act only when the PR merges into the default branch. For a visible UI change, include the screenshots or recordings you verified it with. For a reused PR, preserve its status.

When updating an existing PR body, read it with `gh pr view <pr> --json body --jq .body 2>/dev/null`. `gh` prints tips to stderr, and some shells and agent tools merge that into the output. After saving, read the body again and check that it contains only the description.

For monitoring, read and follow [Babysit a PR](references/babysit.md). If the user opted out, return the PR link and head SHA without waiting or claiming readiness.
