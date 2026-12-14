# Audit workflow

## Trace the behavior

Keep discovery read-only. Group tests by the production behavior they protect,
not by file, framework, or shared setup. A search hit is a lead, not evidence
for deletion. Prefer a few substantiated findings to a speculative inventory.

Read the full candidate (including parameter rows, fixtures, and mocks), its
production entry point, owner, callers, callees, sibling implementations, and
overlapping tests. Check relevant history, scoped instructions, and CI routing.
For dependency-backed claims, inspect the dependency source or types. If you
only have summaries, give provisional findings and name the missing evidence.

## Check what can actually fail

Apply the [authoring gate](../SKILL.md#authoring-gate). Look for:

- Assertion-free probes, self-comparisons, identity copies, or expected values
  computed by the same helper or renderer under test.
- Copied inventories, fixtures, manifests, export lists, exact source or import
  greps, and broad snapshots that only freeze implementation details.
- Private predicates, call shapes, provider-local replays of shared helpers,
  or repeated invocations already proved at the owning boundary.
- Test-only exports, globals, wrappers, and production paths with only test callers.
- Mocks that implement the assertion or treat distinct APIs as identical.
  A mocked mutation returning success cannot prove the form sent the right data.
- Fixtures that pre-supply persistence, receipts, admission, or callback order;
  assertions against stores the path never writes; capability flags substituted
  for actual delivery or acknowledgement.
- Negative cases blocked by the wrong guard, unreachable rejections, assertions
  inside callbacks that may never run, and names that overstate the inputs.
  For example, an invalid form that never submits can't prove server-error UI.

## Decide what to retain

A suspicious pattern calls for investigation, not automatic deletion. Keep
independent API, SDK, protocol, config, migration, storage, security, platform,
default, prompt-byte, generated cross-language, package, release, architecture,
and observable ordering contracts. Keep credible regressions. Static or slow
isn't a deletion reason. Source inspection can be the cheapest guard if it
catches a changed public key, byte, or path and survives identifier renames.

Shared steps don't imply duplicate coverage. Opening the same dialog can lead
to independent checks for payload, keyboard dismissal, focus restoration, or
responsive appearance. Identify what a snapshot protects before replacing it.
A simulated DOM passing doesn't disprove a browser-only failure.

Reproduce a failing retained test as a possible product defect. Keep the test;
repair the owner only when authorized and in scope, otherwise report the defect.

## Evidence before editing

For each proposed removal, record and report:

- Exact test name and location, and the failure it can actually detect.
- Relevant history, why the test or seam exists, and its non-test callers.
- The retained test and assertion covering that failure, or why no proof is
  needed. Identify any unique assertions to transfer first.
- Production or test-support code made obsolete, risk, and focused validation command.

If evidence is missing, retain the candidate and say what's unknown. For an
approved cleanup, work on one coherent owner at a time. Move unique proof before
removing duplicates. Delete proven-obsolete test-only seams and dead paths rather
than preserving aliases. Consolidate repeated package checks into one independent
contract. Don't trade lost coverage for a smaller diff or a deletion target.

## Validation and handoff

- Run affected owner and sibling suites. For removed static guards, exercise the
  remaining independent script, dry run, or equivalent check. For browser-only
  contracts, state which environments were actually exercised.
- Run relevant formatting, lint, type, and repository gates; in Git worktrees run
  `git diff --check`. Broaden checks for risk or policy, not to repeat green runs.
- Review the final diff for contracts that lost their only proof and follow the
  repository's review workflow. Keep unrelated changes intact.
- Report findings, retained false positives, moved or removed coverage, caller
  evidence for removed seams, and any owner simplifications. Include checks and
  limitations, production versus test/support line changes, follow-ups, and
  publication status when applicable. Omit irrelevant fields for small reviews.
