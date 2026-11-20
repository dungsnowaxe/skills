---
name: test-audit
description: "Use when writing, changing, or reviewing tests, or when asked to audit test quality. Check regression value, duplication, and implementation coupling; require evidence before pruning coverage."
---

# Test Audit

Portable adaptation of [OpenClaw test-audit](https://github.com/openclaw/openclaw/tree/main/.agents/skills/test-audit), adapted 2026-09-25; upstream license is in LICENSE.txt.

## Scope and modes

Use the authoring gate for new or changed tests. Keep it lightweight: answer from
the code and task context, and surface only missing requirements or meaningful
tradeoffs. It does not require adding tests to every change.

For requested test reviews, perform read-only discovery and report findings.
For authorized cleanup, report evidence and then apply the supported changes;
do not add a new approval step when the user already requested fixes.
Read [CAMPAIGN.md](CAMPAIGN.md) only when the user requests a whole-subsystem
audit or pruning campaign. Ordinary test work must not expand into a broad audit.

Follow the repository's root and scoped instructions and discover its actual
test commands, CI routing, and tools. This skill requires no particular harness,
test framework, companion skill, or remote service. Do not invent unavailable
commands. If source or execution access is missing, report that limitation and
do only the supported review; never claim unobserved test results.

## Authoring gate

Before adding any test, answer four questions; a missing answer means do not
add it yet:

1. What observable behavior, invariant, or independent contract does it protect?
2. What credible regression makes it fail?
3. Why does existing coverage not already catch that failure? Each contract has
   one primary test owner at the strongest boundary; another layer needs its
   own distinct risk, such as a transport or lifecycle failure the owner cannot
   reach. Prefer extending a table-driven case or shared fixture over a
   near-duplicate test; consolidate duplicated setup in the same change.
4. Does it need a production seam (export, flag, wrapper, injection hook) that no
   production caller needs? If yes, move the test to the real boundary instead.

Then check the test against every [junk pattern](#junk-patterns); a match fails
the gate unless the [retention bar](#retention-bar) names the contract it
independently guards. A test that would break under behavior-preserving
refactoring is asserting implementation, not behavior; rewrite it at the
owning boundary before landing it.

Bug regression tests must fail on the pre-fix code for the intended reason and
pass after the owner-boundary repair. If a pre-fix run cannot be performed,
explain why and mark the regression proof as unverified; a passing post-fix
test alone does not establish it. One regression at the owner boundary covers
the bug; another layer needs a distinct failure mode.

## Junk patterns

The shared checklist for both modes: the authoring gate rejects a new test that
matches one, and audits hunt for existing tests that do.

- assertion-free coverage probes;
- self-comparisons and identity copiers;
- copied fixtures, inventories, manifests, or export lists;
- exact source, import, or string greps;
- private predicate or call-shape tests duplicated at real boundaries;
- duplicate invocations of the same contract;
- provider-local replays of shared helpers;
- tests whose only purpose is preserving test-only exports, globals, or wrappers;
- dead production code whose only callers are tests;
- expected values produced by the helper or renderer under test;
- mocks that implement the asserted behavior, or one identical mock standing in
  for different APIs;
- fixtures that supply the receipt, admission, or callback ordering the owner
  should produce, or persistence asserted against a store the path never writes;
- capability tests that restate declared flags instead of exercising the
  delivery or acknowledgement the flag promises;
- negative controls that pass for an unrelated reason, such as a denial from a
  different guard or a rejection the production path never reaches;
- names or fixtures that promise more than the input exercises, such as a
  "retires the window" test asserting the window was not cleared.

## Value bar

Tests justify their maintenance cost by protecting behavior, a credible
regression, or an independently meaningful contract. In an audit, an existing
test that must change for behavior-preserving source reorganization is suspect,
not automatically deletable; the authoring gate still rejects new ones.

Before judging a candidate, read the complete test and production owner, its
entry point, callers, callees, sibling implementations, overlapping tests, CI
routing, and relevant history. Read root and scoped `AGENTS.md` files first.
When the test claims dependency-backed behavior, inspect the dependency source
or types directly.

## Discovery

Keep discovery read-only and report evidence before editing. Inspect complete
candidate tests, the production behavior they exercise, overlapping coverage,
callers, relevant history, and CI routing. Search results are candidate leads,
not deletion evidence. Prefer a few high-confidence findings over a speculative
inventory. Split broad work by production ownership; use separate agents only
when the user or applicable environment instructions authorize delegation.

## Retention bar

Keep a test when it independently enforces a public API, plugin SDK, protocol,
config, migration, storage, security, platform, default, prompt-byte, generated
cross-language, package, release, or architecture contract. Also keep:

- call ordering when order is observable behavior;
- regressions with a credible failure mode;
- source inspection when it is the cheapest independent guard: it fails when
  the contract changes (the user-facing key, byte, or path) and survives an
  identifier-only refactor;
- a retained test that fails on the baseline: treat it as a possible product
  bug and reproduce it. Repair the owner if authorized and in scope; otherwise
  retain the test and report the defect.

Static or slow is not a deletion reason. A test that resembles implementation
may still be the independent contract; prove otherwise before removing it.
The appropriate owner may be a unit, component, integration, or end-to-end
boundary. Do not replace fast independent unit coverage with expensive
end-to-end tests merely because the latter are farther from the implementation.

## Candidate evidence

Record every field below before editing. A missing field means the candidate is
not ready for deletion:

- exact test name and location;
- what failure it can actually detect;
- non-test callers of the covered production or support seam;
- stronger remaining owner-boundary proof, or why no proof is needed;
- relevant history and the reason the test or seam exists;
- production or test-support deletion unlocked;
- risk and the focused validation command.

## Edit shape

Choose one coherent owner-boundary batch. Delete obsolete test-only exports,
globals, wrappers, and dead production paths instead of preserving aliases.
Move retained regressions to their canonical owners. Consolidate repeated
package or dependency assertions into one generic contract.

Prefer simpler production code; reduced line count is not a success criterion.
Do not add replacement tests that restate the same implementation, and do not
convert uncertain candidates into cleanup to increase deletion counts.

## Validation

Keep the checkout stable during validation; do not edit files that an active
test run is reading. Use repository-supported commands and execution policy.

1. Run the smallest meaningful owner and sibling suites affected by the change.
2. For a removed static assertion, exercise the script, dry-run, or other
   independent check that still protects the contract.
3. Run relevant formatting, lint/type checks, and required repository gates;
   for Git worktrees, run `git diff --check`.
4. Inspect the final diff for contracts that lost their only proof. Use the
   repository's review workflow if required; do not assume a named review tool.
5. Report checks actually run, failures, and skipped or unavailable checks.
   Broaden testing when risk or repository policy requires it; do not repeatedly
   rerun passing checks without new changes or an unresolved concern.

## Landing and continuation

Follow existing user authorization for commits, pushes, PRs, and merges.
Installing or invoking this skill grants none of these actions by itself.
Keep cleanup batches coherent and follow the current repository's contribution
workflow. Continue beyond the requested scope only when authorized.

## Handoff

For an audit, report the relevant items below; for a small authoring change,
give a concise behavior and validation summary. Omit inapplicable fields.

- root cause and removed low-value categories;
- production owner simplifications;
- retained false positives and why they remain valuable;
- focused and full proof actually run;
- production versus test LOC;
- PR and merge state;
- named follow-ups.
