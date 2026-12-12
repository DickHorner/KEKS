# Combined shopping candidates

Inventory for #17. The generated candidate JSON is now the provisional
bundled Flutter vocabulary; this is not a claim of semantic accuracy.

## Inputs and provenance

- [Shopify candidate projection](shopify/SHOPPING-CANDIDATES.md),
  from the pinned MIT taxonomy; [license](shopify/LICENSE).
- [Ingredient Atlas vocabulary](ingredient-atlas/README.md), from the
  pinned public CC0-1.0 metadata; [license](ingredient-atlas/LICENSE-DATA.md).
- [Curated Atlas names](ingredient-atlas/shopping-names.json), authored
  from the actual source record identifiers, names, categories and
  selected aliases, using the purchase-unit design in
  [smart-shopping.md](../docs/smart-shopping.md).
- [Source-linked refinements](shopping-refinements.json), authored from
  the pinned Shopify taxonomy and the combined source-label audit.
  No independent human review. The frozen semantic benchmark was not
  read or used as input for the curation passes.

The Atlas rows are [Atlas slug, department, ordered purchasing units,
German names, English names, explicitly linked Shopify IDs]. The first
name in each language is the preferred display label; subsequent names
are selected synonyms, singular/plural forms or spelling variants.
The source's untagged multilingual aliases are not imported wholesale.
Only 491 of the 1,896 Atlas records are selected: ordinary groceries,
household, hygiene, baby/pet and general supplies. Obscure nutritional
variants, brand records, medicine and unreviewed translations are not
included in this curated selection.

## Consolidation

Intermediate rows are [source IDs, German names, English names, department,
ordered units]. A Shopify row is merged into a curated Atlas row only
when both normalized language labels match exactly in the same department
and there is a unique target, or when an explicitly reviewed source-ID
link in the same department identifies an equivalent concept despite a
translation or naming difference. Explicit links cannot contradict a
different bilingual match. Curated names and units win; source IDs remain.
No automatic cross-department merge, fuzzy matching, plural stripping or
first-match resolution. All 2,201 initial selected source references
occur exactly once in this intermediate projection.

## Source-linked refinement

Refinements use the same row shape as the generated candidates. Every
raw source reference must exist in the consolidated rows or pinned taxonomy.
An authored variant uses `shopify:<pinned-id>#<stable-ascii-slug>` as its
single reference. The base ID must occur in the pinned taxonomy; the
suffix and localized names describe a K.E.K.S.-authored narrower concept,
not a new Shopify record or a source-provided translation. Multiple
variants may share a parent, but their IDs must be unique. They cannot
replace or split the original consolidated source row. No runtime schema
or lookup change is needed: the full reference is an opaque catalog ID.
A refinement replaces an entire consolidated row or explicitly combines
multiple rows; partial replacement, splitting, unknown or duplicate IDs
are rejected. This permits reviewed cross-department consolidation of
the same product (e.g. rice cakes or toothpicks), not automatic inference
from a shared label. New taxonomy references may identify a useful
subset of a broad source heading; they are provenance, not assertions
that every product in that heading is equivalent.

For non-food, retain the curated Atlas concepts and explicitly selected
Shopify concepts rather than passing through all descendants of broad
hardware, garden and office families. Select everyday fasteners, hand
tools, abrasives, paint supplies, electrical supplies, garden supplies,
stationery, paper and general goods. Include ordinary German and English
singular/plural forms and regional names. For example, the source's
generic German label for Duct Tape becomes Gewebeband/Panzerband, while
the broad adhesive-tape heading supports Klebeband. Distinguish tool
pliers from kitchen tongs; keep the ambiguous Zange alias on both.
Exclude 321 unselected Shopify-only non-food rows (including specialist
industrial equipment, unnecessary tool variants and brand-like labels)
from this candidate projection, not from the pinned source files.
Thirty-eight additional source references recover useful concepts or
headings omitted by the initial family filter, such as printer paper
and general office scissors. All selected Atlas references are retained.

| Inventory measure | Initial consolidation | Refined |
| --- | ---: | ---: |
| Candidate rows | 2,045 | 1,748 |
| Non-food rows | 490 | 199 |
| Source references | 2,201 | 1,918 |
| Departments | 19 | 19 |
| Distinct normalized German labels | 2,282 | 2,244 |
| Distinct normalized English labels | 2,261 | 2,214 |
| German exact-name collisions | 19 | 5 |
| English exact-name collisions | 8 | 3 |

The refinement table has 223 rows, including 193 non-food rows.
The initial consolidation still has 491 Atlas rows, 1,710 Shopify rows,
119 unique bilingual automatic merges, 37 explicit links and 59 merges
with different ordered unit profiles. The curated Atlas name table has
747 German and 715 English names including aliases.

## Cleaning and personal-care source-family pass (9 December 2026)

A second curated pass covers the pinned household cleaning and laundry
families, selected food-wrap/paper consumables, bath, oral-care, hair,
skin-care and shaving families. It adds everyday singular/plural forms,
regional names and missing useful source headings, and combines reviewed
equivalent Atlas/Shopify rows. Source IDs remain attached; no raw
multilingual alias dump or benchmark-derived dictionary entries. Examples:
Wischmopp/Mop and replacement heads, Fliesenreiniger/Tile Cleaner,
Schaumbad/Bubble Bath, Haarwachs/Hair Wax and Rasierhobel/Safety Razor.
Profiles distinguish packs, pieces, tubes and volumes; unit alternatives
remain suggestions, not amounts. Generic detergent remains multi-unit.
The inventory above records the previous refinement pass; the new
projection has 1749 rows, 1941 unique source references,
292 refinement rows and 177599 UTF-8 bytes.
The original non-food selection is unchanged. Personal and pet combs
share their literal generic aliases; both departments remain selectable.
No independent human review.

## Garden, infant and pet families (9 December 2026)

The pinned source contains broad categories such as fertilizers, soil,
edible plant seeds, dog/cat food, small animal food and infant formula.
A broad source heading is not a suitable single purchase profile for
every subvariant: dry and wet pet food, liquid and granular fertilizers,
and seed varieties need independently selectable concepts. The additional
rows are authored from these families, not extracted from the benchmark.
The pass also revises ordinary baby feeding, changing and care supplies,
pet bowls/leashes/toilets, aquarium supplies, animal bedding, garden tools,
plant supports and growing supplies. The compiler checks parent IDs and
variant syntax; the new tests verify distinct identities, reject missing
parents, malformed IDs and mixed/duplicate variant references. Labels,
unit ordering and taxonomy membership still require human review.

Current inventory: 1829 rows, 2025 unique catalog references
(1966 raw source IDs and 59 authored subvariant IDs),
424 refinement rows, 189845 UTF-8 bytes.
317 original specialist non-food references remain unselected.
The preceding tables are historical snapshots. No new source or license,
dependency, runtime schema, network or SQLite behavior is introduced.

## Hardware, stationery and general supplies (9 December 2026)

This pass reviews everyday fasteners, drill accessories, paint and sealing
supplies, protective eyewear, school paper goods, printer consumables,
household batteries and laces. Variants follow pinned source families:
metal and tile drill bits, contact adhesives, loose drawing paper versus
pads, refill ink versus toner, and cylindrical versus coin cells.
Profiles distinguish individual tools, fastener and battery packs, liquid
adhesives and sealant tubes. The generic screw still offers pieces first.
The source taxonomy and both licenses are unchanged. The frozen benchmark
was not an input to the catalog changes. Previous evaluation results were
known, and this pass has no independent human review.

Current inventory: 1875 rows, 2071 catalog references (1976 raw source IDs
and 95 authored variants), 470 refinement rows, 197468 UTF-8 bytes.
The inventory test checks retained IDs and exact refinement rows directly
against source and selection data, while the benchmark fixture hash,
collision checks and size budget remain fixed.

## Grocery purchase forms (9 December 2026)

The grocery pass reviews dry legumes and rice, flour, jam, tinned pulses,
milk, water, coffee, snacks and the freezer aisle. Both pinned sources
remain the only input. The Atlas selection now includes 499 records.
The Shopify refinements add narrower purchase forms where the pinned
parent is broad. For example, coffee capsules take packs while ground
coffee takes grams, and fresh and frozen pizza dough remain distinct.
Tinned pulses use cans or grams. Tomato paste keeps the tube first and
offers packs, cans and jars for other formats. Changes add no quantities
or new units. The frozen benchmark was kept separate and had no
independent human reviewer. Results from preceding evaluations were known.

Current inventory is 1908 rows, 2104 references (1984 raw source IDs and
120 authored variants), 496 refinement rows and 202291 UTF-8 bytes.
The exact-name ambiguities below remain unchanged.

## Household and personal-care purchase forms (9 December 2026)

This pass follows the existing Shopify and Atlas references for laundry,
surface care, waste bags, kitchen textiles and drinkware, then hair,
sun care, nails, shaving, bathing and oral care. It distinguishes liquid
detergent from powders, pods and sheets, scouring cream from powder,
and sunscreen lotions and sprays from sticks. Generic laundry and drain
cleaner offer packs first and retain units for specific forms. Floss
retains rolls first and packs as an alternative. Established source IDs
remain attached, and the same microfiber cloth is represented by one row.

The projection contains 1939 rows and 2136 references (1990 raw source
IDs and 146 authored variants), 550 refinement rows and 208233 UTF-8 bytes.
The published taxonomy projections and the two license notices are
unchanged. Previous findings from the frozen benchmark were known. The
evaluation is not blinded and no independent human review has taken place.

## Acrylic coatings, art supplies and wood adhesives (9 December 2026)

The pinned Shopify hardware paint family supports a litre-first profile
for acrylic coatings, with ml available for smaller packs. Art and craft
acrylics and acrylic ink have their own source-linked ml-first profiles.
Acrylic sealant continues to suggest tubes. For examples of the retail
forms, see [acrylic coating](https://www.caparol.de/produkte/bautenschutz/betoninstandsetzung-schutz/oberflaechenschutz-anstriche/disbocret-530-1k-acryl-betonanstrich)
and [artists' acrylic](https://www.schmincke.de/produkte/acryl/akademie-acryl-color).
The unqualified catalog name Acrylic Paint uses the hardware profile and
offers ml and tube as alternatives.

Wood glue retains bottle as the first choice and offers both grams and
millilitres. [Ponal](https://www.ponal.de/products/central-pdp.html/ponal-classic/SAP_0201FTP14EI1/variation/1680332.html)
lists grams and kilograms, while [Titebond](https://www.titebond.com/product/glues/d4d28015-603f-4dfc-a7d9-f684acc71207)
lists fluid-size bottles and jugs. The two examples do not establish which
unit dominates the market. These pages inform the profiles only. The
pinned catalog sources, licenses and frozen benchmark remain unchanged.

This projection has 1943 rows and occupies 208951 UTF-8 bytes.

## Convenience / prepared foods (12 December 2026)

A new department separates fresh or ready-to-heat convenience products
from deli counter goods, dried pasta, canned and frozen products.
Existing fresh egg pasta, chilled tortellini, ravioli, gnocchi, pizza
dough and puff pastry retain their source IDs and use the new department.
The pinned Shopify families for pasta, dough, prepared meals and soups
support narrower authored variants: fresh pasta and pasta dough,
Maultaschen, Schupfnudeln, fresh Spätzle, chilled lasagna, prepared meals
and ready-made soups. Dry instant and canned soups remain shelf-stable
preserved foods; frozen products keep their existing category. Unqualified
Tortellini and Ravioli default to the fresh form, with qualified variants
where available. Pack is the initial unit for most prepared foods.

The frozen original benchmark and department sample are unchanged.
The historical deli sample now intentionally scores its two moved fresh
pasta cases against the old category. New exact-name regressions are
separate; no accuracy claim is made from those curated examples.
Existing German number forms remain valid; new aliases are literal until
a future lexicon regeneration. Original source licenses and IDs retained.
The combined projection has 2,070 rows and 20 departments, including 17
prepared-food records. A byte-exact reconstruction of the previous
projection and the new projection using the existing merge/refinement
algorithm found no new normalized-name collisions.

## Remaining exact-name ambiguity

German: Brezeln, Brotbeutel, Feuchttücher, Kamm, Kämme, Trimmer, Zange.
English: celery, comb, combs, pretzels, trimmers.

These are deliberately retained ambiguities, not benchmark misses.
Qualified names remain selectable. Exact lookup must abstain on a
shared normalized label rather than choosing a row by source order.
The counts are within-language collisions under NFC/lowercase/whitespace
normalization, not a proof that every synonym or translation is correct.
Other raw food, household and personal-care taxonomy rows remain
provisional; some labels and unit profiles still need refinement.

## Reproduce

    python3 -B tools/build_shopify_candidates.py
    python3 -B tools/build_shopping_candidates.py
    python3 -B -m unittest discover -s tools

The compiler uses only checked-in source projections and curated names.
The generated JSON is bundled with the two source license notices.
No new dependencies or network calls. The existing
source licenses and frozen benchmark remain unchanged. Runtime exact
lookup abstains on ambiguous aliases; exact shared aliases display the
same literal name with alternative departments. Literal input is always
available. Explicit choices are stored per list/name. SQLite v4 retains
existing quantities and distinguishes new unspecified amounts. The planner
opens the editor before adding items. The six common unit choices and
catalog-specific alternatives never assign an amount automatically.
The runtime test reports every frozen benchmark miss and per-domain and
per-language category/unit counts; quality gates remain unchanged.
Further source-family refinement, integration checks and device acceptance
remain necessary. The candidate row count is not a count of
validated unique shopping concepts or population coverage.
