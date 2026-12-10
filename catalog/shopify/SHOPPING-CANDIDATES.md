# Shopping-family candidates

First enrichment slice for #17, after the frozen semantic benchmark commit
ca4aa6a61ea9c50ba97900c5b398394953dad239. The benchmark is not an input.
These are **development candidates, not a finished runtime catalog**.

The pinned bilingual Shopify projection and MIT notice remain unchanged.
[shopping-families.json](shopping-families.json) is independently authored
K.E.K.S. mapping data: 309 selected taxonomy subtree rules and 21 ordered
purchase-unit profiles. The most specific matching ancestor determines
department and profile. Explicit subtree exclusions win. Broad compound
headings, generic accessories and prescription labels are filtered;
explicit frozen labels are excluded from fresh produce/meat families.
Generic fresh/frozen source families use the fresh department only as
a provisional default for unqualified names. Useful parent terms remain.

[shopping-candidates.json](shopping-candidates.json) is generated offline.
Each row is [Shopify ID, German label, English label, department ID,
profile ID]. Unit profiles are ordered lists of semantic unit IDs, not
quantities or nutritional measures. No new dependencies, runtime assets,
database changes or network calls are introduced. Reproduce from the
repository root with:

    python3 -B tools/build_shopify_candidates.py
    python3 -B -m unittest discover -s tools

The source IDs retain provenance to the MIT-licensed taxonomy; see
[README.md](README.md) and [LICENSE](LICENSE). The generator never reads
the semantic benchmark or the older source smoke benchmark.

## Initial candidate inventory

| Department | Source rows |
| --- | ---: |
| Produce | 143 |
| Bakery | 39 |
| Grains | 16 |
| Baking | 20 |
| Breakfast | 10 |
| Preserved | 14 |
| Seasoning | 22 |
| Coffee/tea | 11 |
| Snacks | 43 |
| Household | 435 |
| Hygiene | 133 |
| Baby | 96 |
| Pet | 109 |
| Meat/fish | 10 |
| Deli | 21 |
| Dairy | 44 |
| Frozen | 12 |
| Drinks | 50 |
| Non-food | 482 |
| Total | 1,710 |

These counts describe selected source rows, not unique useful concepts or
correct matches. No semantic accuracy has been measured. Source labels
still include broad headings, plural-only names, translation defects,
and overly specific variants. Identical label pairs can have different
meanings (e.g. pet and human shampoo, bowls); they are deliberately
retained with separate source IDs, not arbitrarily resolved. Same-meaning
duplicates (e.g. milk and muesli) still need consolidation. Some family
unit defaults are provisional; package variants need finer profiles.

Next: combine with the pinned CC0 Ingredient Atlas source, curate
language-tagged names and aliases rather than importing its untagged
multilingual alias list wholesale, qualify context-dependent terms,
deduplicate actual concepts, and improve product-family unit profiles.
Only then ship a runtime asset and measure the frozen benchmark through
the app lookup. No human-independent semantic validation has occurred.
