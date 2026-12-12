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

## First source-family pass

These are preflight counts from exact matching on the generated JSON.
The Flutter test runs the same queries through the app lookup and prints
every miss. The first source pass reviewed butcher cuts, seafood forms,
cold cuts, chilled pasta and salads. It also checked the pinned families
across the other departments. A second pass expanded distinctions such
as bagged versus loose tea, dairy forms, dog waste bags and infant care.
The same assistant authored and curated, and first-pass aggregate results
were known for the second pass. This was not a blinded evaluation.

| Department | Cases | Department before → after | First unit before → after | Offered unit before → after |
| --- | ---: | ---: | ---: | ---: |
| produce | 6 | 2 → 5 | 2 → 5 | 2 → 5 |
| bakery | 6 | 2 → 5 | 1 → 4 | 2 → 5 |
| grains | 6 | 2 → 3 | 2 → 3 | 2 → 3 |
| baking | 6 | 1 → 5 | 1 → 5 | 1 → 5 |
| breakfast | 6 | 1 → 5 | 1 → 5 | 1 → 5 |
| preserved | 6 | 0 → 5 | 0 → 5 | 0 → 5 |
| seasoning | 6 | 1 → 2 | 1 → 2 | 1 → 2 |
| coffee_tea | 6 | 0 → 5 | 0 → 5 | 0 → 5 |
| snacks | 6 | 1 → 3 | 1 → 3 | 1 → 3 |
| household | 6 | 1 → 4 | 1 → 4 | 1 → 4 |
| hygiene | 6 | 0 → 6 | 0 → 6 | 0 → 6 |
| baby | 6 | 2 → 6 | 2 → 6 | 2 → 6 |
| pet | 6 | 0 → 5 | 0 → 5 | 0 → 5 |
| meat_fish | 12 | 3 → 12 | 3 → 12 | 3 → 12 |
| deli | 12 | 0 → 12 | 0 → 12 | 0 → 12 |
| dairy | 6 | 3 → 6 | 2 → 6 | 3 → 6 |
| frozen | 6 | 0 → 5 | 0 → 5 | 0 → 5 |
| drinks | 6 | 0 → 5 | 0 → 5 | 0 → 5 |
| non_food | 6 | 1 → 2 | 1 → 2 | 1 → 2 |
| TOTAL | 126 | 20 → 101 | 18 → 100 | 20 → 101 |

The four first-unit misses in the original benchmark remain visible and
the original fixture is byte-identical. Further department coverage and
independent human semantic review are open.

## Follow-up pass

The vacuum-accessory subtree is excluded from automatic taxonomy import.
Only useful, explicitly qualified vacuum bags, filters, and belts retain
their source references in the curated catalog. The app abstains on the
unqualified Filter, Filters and Starter Kits, while qualified aquarium,
coffee and vacuum filters remain distinct.

Additional source-family reviews cover ground and dried seasonings,
dry noodles and grains, ready-to-eat popcorn, and general-purpose
fasteners, bits and plant supports. Neither evaluation fixture changed.

## Taxonomy extension (12 December 2026)

The convenience department was added after the frozen sample. Fresh cheese
tortellini and fresh potato gnocchi are now intentionally classified as
convenience rather than deli. Historical scores are not directly comparable
for those rows. The sample and its checksum remain unchanged; targeted
regression cases for the new group are separate.
