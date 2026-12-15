---
name: test-audit
description: Use when writing, changing, reviewing, or pruning tests, including frontend component, accessibility, visual, and end-to-end coverage. Check what regression each test catches and require evidence before removing coverage.
---

# Test audit

Start with the failure a user or consumer would notice. A new function, hook,
or component alone doesn't need a new test.

- **Authoring:** apply the gate below to the change at hand. Keep the reasoning
  brief; surface only gaps or meaningful tradeoffs.
- **Review or cleanup:** read [the audit workflow](references/audit.md) before
  judging existing coverage. Reviews are read-only. When cleanup is authorized,
  report the evidence and apply supported changes without another approval step.
- **Whole-subsystem audit or pruning campaign:** also read [CAMPAIGN.md](CAMPAIGN.md).
  Keep ordinary work scoped to the requested behavior.

Follow root and scoped repository instructions. Discover the project's actual
harness, commands, and CI routing. Use existing tools; report missing access or
unavailable checks. The skill grants no authority to delegate, commit, push,
open a PR, or merge.

## Authoring gate

Before adding a case, answer these questions. If an answer is missing, resolve
it first or explain why you're not adding the test.

1. **What breaks?** Name the observable contract and a credible change that
   violates it. Skip runtime assertions that only repeat a type guarantee;
   untrusted data crossing a runtime boundary is a different risk.
2. **What's missing?** Check nearby coverage. Extend an existing case table or
   shared fixture first. Give each contract one primary test; another layer
   needs a distinct failure mode. Share duplicated setup, not expected results.
3. **Where can it fail?** Choose the cheapest reliable boundary that would catch
   the bug. If the helper stays green with a broken caller, exercise the caller.
   Many internal mocks or a test-only export, flag, wrapper, or injection hook
   suggest moving to the next public interface or reconsidering the design.
4. **Would a refactor break the test?** Check for real behavior changes first.
   If the contract holds, rewrite the assertion rather than preserving internals.
   Derive expectations independently. Ensure negative cases reach the intended
   guard and mocks or fixtures don't supply the result being proved.

## Choose the frontend boundary

- **Pure logic:** test formatting, parsing, or state transitions directly when
  the input/output rule is the contract. Keep fast independent tests even when
  an end-to-end flow touches the same code.
- **Component or route:** drive the interaction through accessible names, roles,
  labels, and keyboard input where applicable. Assert visible feedback, focus,
  navigation, or the submitted payload, not hook state, render counts, CSS
  classes, or component nesting. Mock external I/O, not the behavior under test.
- **Async UI:** control the clock or response order instead of sleeping. For a
  stale search, issue two queries, show the newer results, settle the older
  request, then verify the newer results still own the screen. Wait for the
  competing update to finish so the assertion can't pass before it runs.
- **Browser:** use a real browser when layout, hit testing, native focus, or
  navigation determines the outcome. For an obscured button, reproduce the
  viewport, activate it without forcing the action, and assert the outcome.
  An approved screenshot can protect appearance; it doesn't prove operability.

## Regression proof and handoff

For a bug, demonstrate failure on the pre-fix behavior for the intended reason
and success after the repair. If a baseline isn't available, label any
reconstruction and state what remains unverified. A passing test alone isn't
regression proof.

Run the smallest meaningful affected suites and required project checks. Keep
files stable during active runs. Report behavior protected, checks actually
run, failures, and skipped proof. For audits, use the detailed handoff in the
[audit workflow](references/audit.md#validation-and-handoff).

Adapted from [OpenClaw test-audit](https://github.com/openclaw/openclaw/tree/main/.agents/skills/test-audit). See [LICENSE.txt](LICENSE.txt).
