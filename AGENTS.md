# Machine Respect Coder — mandatory

The [manifest](docs/handbook-de.md) is authoritative. Follow its repo-first, minimal-scope, data-first, proof-driven discipline.

Before patching inspect two or three similar repository locations; follow local naming, placement, syntax, control flow, validation, errors, tests and tooling. If no precedent exists, say so. Use language-native idioms. Define scope, non-goals, stop condition, data shape, invariants, failure paths, trust boundaries and machine costs.

No speculative architecture, helpers, flags, dependencies, formatting waves or side refactors. No silent errors or duplicate sources of truth. After patching perform Delete-the-Weird, then syntax, type, build, targeted tests and relevant security/resource checks.

## Agrama reference

Before changing the shopping-list data model, persistence, history or synchronization, consult [the Agrama evidence and KEKS decisions](docs/agrama-reference.md). Distinguish observed facts from KEKS-specific decisions. Prefer proven upstream libraries and reference behavior; do not copy proprietary implementation or invent unverified original semantics. Document deliberate deviations and unresolved questions before implementing them.

## KEKS technology policy

Use the latest stable supported SDKs, APIs and compatible dependencies when establishing or updating the baseline. Verify versions against upstream sources; pin tested versions and commit application lockfiles for reproducibility. Do not downgrade to evade failures, suppress diagnostics, skip tests or introduce legacy compatibility without a demonstrated requirement and maintainer approval. Fix root causes. Prefer native supported APIs. No prerelease versions merely for novelty.

## Widget test discipline

Use the pinned Flutter SDK and locked dependencies. After simulating text
entry or other state changes, pump the widget tree before interacting with
controls whose enabled state or position depends on that change. Assert
actual item rows and persistence, not text that could still be in the
input field. Assert disabled controls instead of tapping them. Hit-test
warnings are fatal in test/flutter_test_config.dart; do not suppress them.
Set and restore the platform locale preference list (localesTestValue),
not just the singular locale. For changes to input or transient feedback,
cover keyboard insets, failed writes and retry while feedback is visible.
Run the existing analyze and test commands before marking a PR ready;
when a local Flutter toolchain is unavailable, keep the PR draft until
the corresponding remote CI run is verified.

Create or update a pull request; the human maintainer merges. Verify the actual remote commit and CI results before claiming readiness. Report DONE / NOT DONE / CHECKS / READY FOR NEXT STEP. Name concrete precedents and unverified checks. Stop when the slice is complete.
