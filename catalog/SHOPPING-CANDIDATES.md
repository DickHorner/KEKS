# Combined shopping candidates

Development-only inventory for #17. This is not a Flutter asset, a
runtime lookup or a claim of semantic accuracy.

## Inputs and provenance

- [Shopify candidate projection](shopify/SHOPPING-CANDIDATES.md),
  from the pinned MIT taxonomy; [license](shopify/LICENSE).
- [Ingredient Atlas vocabulary](ingredient-atlas/README.md), from the
  pinned public CC0-1.0 metadata; [license](ingredient-atlas/LICENSE-DATA.md).
- [Curated Atlas names](ingredient-atlas/shopping-names.json), authored
  from the actual source record identifiers, names, categories and
  selected aliases, using the purchase-unit design in
  [smart-shopping.md](../docs/smart-shopping.md). No independent human
  review. The frozen semantic benchmark was not read or used as input.

The curated rows are [Atlas slug, department, ordered purchasing units,
German names, English names, explicitly linked Shopify IDs]. The first
name in each language is the preferred display label; subsequent names
are selected synonyms, singular/plural forms or spelling variants.
The source's untagged multilingual aliases are not imported wholesale.
Only 491 of the 1,896 Atlas records are selected: ordinary groceries,
household, hygiene, baby/pet and general supplies. Obscure nutritional
variants, brand records, medicine and unreviewed translations are not
included in this curated selection. This does not imply the remaining
Shopify candidates are all suitable.

## Consolidation

Generated rows are [source IDs, German names, English names, department,
ordered units]. A Shopify row is merged into a curated Atlas row only
when both normalized language labels match exactly in the same department
and there is a unique target, or when an explicitly reviewed source-ID
link in the same department identifies an equivalent concept despite a
translation or naming difference. Explicit links cannot contradict a
different bilingual match. Curated names and units win; source IDs remain.
For example, the pet shampoo taxonomy label is linked to Tiershampoo /
Pet Shampoo rather than adding an unqualified Shampoo alias. A broad
German source translation is not automatically added to the curated names.

No cross-department merge, fuzzy matching, automatic plural stripping or
first-match resolution. Unmatched Shopify rows and unresolved collisions
remain separate. All 2,201 selected source references occur exactly once.

| Inventory measure | Count |
| --- | ---: |
| Curated Atlas records | 491 |
| Curated German names (including aliases) | 747 |
| Curated English names (including aliases) | 715 |
| Shopify candidates | 1,710 |
| Automatic unique bilingual merges | 119 |
| Explicit source-ID links | 37 |
| Merges with different ordered unit profiles | 59 |
| Combined candidate rows | 2,045 |
| Departments | 19 |
| Distinct normalized German labels | 2,282 |
| Distinct normalized English labels | 2,261 |
| Unresolved German exact-name collisions | 19 |
| Unresolved English exact-name collisions | 8 |

## Remaining collision audit

German: Backformen, Besen, Besteck-Sets, Brezeln, Brotbeutel, Conditioner,
Feuchttücher, Fruchtgummis, Gelstifte, Hähnchen, Kauspielzeug, Maisstärke,
Reiswaffeln, Schlagsahne, Schuhschränke, Trimmer, Wäschekörbe, Wäscheständer,
Zahnstocher.

English: celery, chew toys, flatware sets, laundry detergent, popcorn
kernels, pretzels, toothpicks, trimmers.

These are normalized label collisions, not benchmark misses. Some are
genuine ambiguity (bakery pretzels vs. snack pretzels), some are broad
or defective source translations (cooking starch vs. cornstarch), and
some are duplicate concepts requiring further consolidation. Keep them
unresolved until qualified or reviewed; do not choose a confident exact
match merely because one source appears first.

## Reproduce

    python3 -B tools/build_shopify_candidates.py
    python3 -B tools/build_shopping_candidates.py
    python3 -B -m unittest discover -s tools

The compiler uses only checked-in source projections and curated names.
No new dependencies, runtime assets, database changes or network calls.
The existing source licenses and frozen benchmark remain unchanged.
Further source-family refinement, qualification, everyday hardware and
office vocabulary, runtime lookup, semantic benchmark evaluation, and
device acceptance are still required. The candidate row count is not
a count of validated unique shopping concepts or population coverage.
