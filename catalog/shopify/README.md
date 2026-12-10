# Shopify source vocabulary

This is a development-time reference, **not the finished K.E.K.S. shopping
catalog**. It is not registered as a Flutter asset in this slice.

Source: [Shopify Standard Product Taxonomy v2026-11](https://github.com/Shopify/product-taxonomy/tree/0b9ed7a4bdd4325aa7761c54ca25955fa70fc9db),
commit `0b9ed7a4bdd4325aa7761c54ca25955fa70fc9db`. The two text exports in that tagged tree
are used as-is (their generated header says 2026-11-unstable). We have
verified the exact upstream Git blob hashes:

| File | Git blob SHA-1 |
| --- | --- |
| dist/de/categories.txt | `ef676fc97b2e2e5c9b25800a228e9a7c8289919e` |
| dist/en/categories.txt | `3170622c9541fe601090364a8e7bc986e7a9d050` |
| LICENSE | `c8e7e9e16f459c9fee61d2b86896bb6dec8f4e5a` |

The upstream MIT license is preserved verbatim in [LICENSE](LICENSE).
The original files are not vendored. Reproduce the projection from the
repository root with `python3 -B tools/import_shopify_taxonomy.py`
(network needed only to import). CI validates the committed projection
offline with `python3 -B -m unittest discover -s tools`.

Each JSON row is [short category ID, German label, English label].
The ID prefix encodes the parent; remove the last hyphen-separated
segment to find it. Every original node, including intermediate nodes,
is retained; no attributes, brand/SKU data or images are imported.
Rows are sorted by ID and encoded as UTF-8. Both languages have 14,606
unique matching IDs and no missing parent. There are 26 root categories,
11,942 leaves and 2,664 non-leaves. The projection is 870,276 bytes;
Git blob `33ec55cb9819219832dfeac78fcbae2e99453eaf`.

## Baseline quality

The separate [German benchmark](../benchmark.de.json) contains 90
ordinary shopping terms across six shopping domains. It is an authored
smoke benchmark, not a representative population sample. Exact normalized
German/English label matching yields:

| Domain | Unique ID | Multiple IDs | No exact match |
| --- | ---: | ---: | ---: |
| Food | 8 | 1 | 6 |
| Drugstore | 4 | 2 | 9 |
| Household | 5 | 1 | 9 |
| Hardware | 7 | 1 | 7 |
| Garden, pet, baby | 7 | 0 | 8 |
| Office, general | 5 | 2 | 8 |
| Total | 36 | 7 | 47 |

Unique labels do not establish semantic correctness. Missing exact
matches do not prove a concept is absent. Across both languages there
are 28,239 distinct normalized label keys, 480 of which match multiple
IDs. For example human and pet shampoo have different IDs. Useful
everyday aliases, plural variants, German translations, disambiguation,
retail department mapping and purchase-unit profiles still need to be
curated. No unit accuracy or app-size delta is claimed here.

Keep the reference complete so later enrichment can use the hierarchy;
select and normalize only useful shopping concepts in the eventual
runtime catalog. Do not copy the full e-commerce attribute schema, and
do not force users to resolve missing or ambiguous taxonomy entries.
See [smart shopping design](../../docs/smart-shopping.md).
