# Separate department quality sample

This development-only sample is separate from the frozen milestone benchmark.
The fixture was authored before inspecting its results or editing the catalog
for this pass. It contains 126 positive shopping queries, balanced by language
within each department. There are 12 cases each for deli and meat/fish and
six for each of the other 17 catalog departments. Other is the fallback
rather than a catalog department. The existing frozen benchmark continues
to test known ambiguity and unknown input independently.

Each row contains the locale, literal input and preferred purchasing unit.
The enclosing key is the expected department. The runtime audit reports
correct department, correct first unit with correct department, and the
expected unit available among the alternatives with correct department.
Every query contributes to each denominator. Missing or ambiguous matches
score zero. Locale describes the input, not a filter on the runtime index.

The sample is authored and has no independent human review. Units and
retail placement are judgments, and some products can reasonably be bought
in multiple forms. This small, deliberately varied sample does not estimate
population accuracy. Do not copy its names or misses into the lookup
tables. Use the pinned source hierarchy to review families and product
forms and keep regression tests separate.
