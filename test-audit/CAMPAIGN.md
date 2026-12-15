# Whole-subsystem test audit

Use only for an explicitly requested subsystem audit or pruning campaign.
Apply the [audit workflow](references/audit.md) to each group. For frontend
campaigns, inventory component, browser, accessibility, and visual checks across
the relevant viewports and input methods, including suites outside the feature.

1. Establish the scope, baseline revision, test inventory, CI coverage, and
   existing failures before editing. Treat baseline failures as possible bugs.
2. Group tests by the production behavior they protect. Include relevant shared
   suites and integration checks. Every in-scope test must have an owner.
3. Read every candidate test, including parameter rows, and the implementation
   it exercises. Keep a ledger: retain, repair, consolidate, or delete. Record
   the contract, credible regression, supporting evidence, and remaining proof.
4. Review the ledger for redundant layers. Name a retained suite for each
   contract and the assertions to move before removing their previous owners.
5. Apply one coherent group at a time. Coordinate shared support changes,
   remove proven-obsolete test-only seams, and update CI routing for moved tests.
6. Compare removed coverage against retained coverage. Prefer an independent
   reviewer when available and authorized; otherwise perform a separate pass
   and disclose that it was not independent. Investigate assertions that cannot
   fail or fail for the wrong reason.
7. For repaired or restored regression coverage, demonstrate failure on the
   broken behavior and success on the corrected behavior. Use an isolated
   checkout or reversible mutation when practical; preserve user changes and
   restore modified source exactly. Report unavailable proof explicitly.
8. Keep unrelated product defects as follow-ups. Fix an in-scope defect only
   under existing authorization, with a failing control and passing candidate.
9. If the base changes, follow repository Git policy and re-evaluate conflicts
   by behavior. Never blindly keep a deletion: preserve newly added contracts
   in the retained suites. Validate the resulting revision.

Report coverage retained or moved, unresolved risks, baseline versus final
failures, proof actually run, and production versus test/support changes.
Measure success by preserved confidence and simpler maintenance, not deletions.
