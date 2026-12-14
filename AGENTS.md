# Machine Respect Coder — mandatory

The [manifest](docs/handbook-de.md) is authoritative. Follow its repo-first, minimal-scope, data-first, proof-driven discipline.

Before patching inspect two or three similar repository locations; follow local naming, placement, syntax, control flow, validation, errors, tests and tooling. If no precedent exists, say so. Use language-native idioms. Define scope, non-goals, stop condition, data shape, invariants, failure paths, trust boundaries and machine costs.

No speculative architecture, helpers, flags, dependencies, formatting waves or side refactors. No silent errors or duplicate sources of truth. After patching perform Delete-the-Weird, then syntax, type, build, targeted tests and relevant security/resource checks.

## Milestone-driven development

Use GitHub milestone issues (for example #21 and #35) as the durable source of truth for development goals, ordered work packages and acceptance gates. Before implementation, inspect the current milestone, linked issues and open PRs; identify the authorized slice, prerequisites, non-goals and stop condition. Do not start a dependent slice before its predecessor has documented evidence and maintainer approval. Independent workstreams may proceed only within their own authorized scope. Record new discoveries, scope changes and blockers in the relevant issue; do not silently expand the implementation. Link each implementation PR to its work package and report evidence against its acceptance criteria. The human maintainer approves scope changes, merges and milestone completion. Do not treat a green build alone as product acceptance.

For catalog work, shopping relevance and physical shopping usefulness precede taxonomy completeness. Preserve free entry, personal history and existing user data. The completed Shopping-first milestone #35 and docs/smart-shopping.md define the catalog baseline and approved quality contract. Do not revive superseded percentage gates, holdout requirements or human item-by-item classification. Future catalog/profile work needs an explicitly scoped issue (currently #51 for manual shopping-area selection and ambiguity).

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
not just the singular locale. Do not use WidgetTester.pageBack(): its
hard-coded Flutter back-button types are not a reliable navigation
contract for material_ui. When testing system back, use
tester.binding.handlePopRoute(), pumpAndSettle(), and assert the
destination screen and preserved state. When testing an on-screen back
control, tap its actual localized tooltip, then assert the destination.
The Flutter CI rejects pageBack calls in widget and integration tests.
For long dropdowns, open the actual button, scope the finder to the
popup list, scroll until the item is built and hit-testable, then tap.
Do not assume off-screen menu items are mounted or widen the test
viewport just to bypass scrolling. Use expectSync for assertions inside
asynchronous fake stream callbacks, not guarded top-level expect calls.
For changes to input or transient feedback,
cover keyboard insets, failed writes and retry while feedback is visible.
Run the existing analyze and test commands before marking a PR ready;
when a local Flutter toolchain is unavailable, keep the PR draft until
the corresponding remote CI run is verified.

Create or update a pull request; the human maintainer merges. Verify the actual remote commit and CI results before claiming readiness. Report DONE / NOT DONE / CHECKS / READY FOR NEXT STEP. Name concrete precedents and unverified checks. Stop when the slice is complete.
