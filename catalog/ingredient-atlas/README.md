# Ingredient Atlas reference vocabulary

Development-time input for [Smart Shopping Alpha #17](https://github.com/DickHorner/KEKS/issues/17).
This is not a Flutter asset, a translated catalog or a validated purchasing
unit table. Use it as a supplementary source to the broader Shopify taxonomy.

Source: [Ingredient Atlas at d61454f74483bc0544fcf2a96824bf100c37f174](https://github.com/ionmesca/ingredient-atlas/tree/d61454f74483bc0544fcf2a96824bf100c37f174).
The actual public compact manifest has 1,896 records, not the 1,830
reported by its README, and 9,100 alias occurrences. The source's
alias lookup duplicates records and is not included. The actual manifest
declares publicReleaseApproved and CC0-1.0 metadata for every imported row.
The verbatim upstream notice is in [LICENSE-DATA.md](LICENSE-DATA.md).
Image review status is not evidence that the vocabulary is semantically correct.

Verified original Git blob IDs:
- data/manifest.compact.json: `80c05481abfbaa10b0d182ff8453bd1faaed0f10`
- LICENSE-DATA.md: `ee85884bab71612d30497b736f68ecf4724c41e8`

Reproduce with `python3 -B tools/import_ingredient_atlas.py`.
Offline tests use `python3 -B -m unittest discover -s tools`, already run by CI.

Rows are [slug, display name, source category, nullable subcategory, aliases].
Exactly 249,365 UTF-8 bytes; Git blob `886020810af63b933cc1c3fe89af98704b9b624b`.
No images, URLs, internal IDs, nutrition, provenance payload or duplicated
lookup index is included. Alias strings are multilingual, not language-tagged.
In particular, none of the records has an aliasesDe field in this export.
Many non-food records have no aliases. Do not copy every alias into the
German/English runtime suggestions or assume source categories and units
are purchase semantics. Curate against shopping concepts and resolve
ambiguous labels; keep unrecognized text usable.

| Source category | Records |
| --- | ---: |
| bakery | 62 |
| beverages | 51 |
| condiments | 159 |
| dairy | 115 |
| frozen | 27 |
| grains | 110 |
| herbs | 60 |
| household | 70 |
| legumes | 60 |
| meat | 193 |
| nuts | 53 |
| pantry | 141 |
| personal | 54 |
| pet | 12 |
| produce | 471 |
| seafood | 132 |
| snacks | 4 |
| spices | 122 |
