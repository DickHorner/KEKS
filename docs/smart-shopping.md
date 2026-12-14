# Smart grocery defaults and store order

Status: Shopping-first implementation (#33, #35–#40) merged on 14 December 2026 in [PR #50](https://github.com/DickHorner/KEKS/pull/50). The original design proposals below are retained where useful; proposed future features are not implemented unless explicitly stated. This complements [the Agrama reference](agrama-reference.md).

## Shopping-first quality contract — current

[#35](https://github.com/DickHorner/KEKS/issues/35) prioritizes everyday shopping relevance and plausible physical shopping areas over taxonomy completeness. The maintainer-approved issue descriptions govern acceptance: plausible defaults, technical regression, reproducible catalog, preserved user data and human merge. No mandatory external shelf evidence, human item-by-item classification, semantic percentage gates, holdout lists, inventory research or claims of empirically measured placement quality. The older quantitative acceptance draft is superseded; it remains available in the [historical document](https://github.com/DickHorner/KEKS/blob/35973e990c172f4da6022722ceb45337c2ba4780/docs/smart-shopping.md). Frozen benchmark files and audit inputs remain unchanged.

Three decisions remain distinct: relevance to the standard catalog, typical shopping area for a specific purchasable product form and plausible area order. Explicit approved corrections by stable concept ID take precedence over generated defaults. Use pinned sources and respect licenses; preserve free entry, history, manual assignments, quantities, units, notes, list identity and synchronization boundaries. No new runtime AI, dependencies, store detection or route optimization.

### Completed work packages

- [x] [#36 — Relevance audit](https://github.com/DickHorner/KEKS/issues/36): two complete AI assessments of 2,058 concepts; frozen raw decisions and deterministic KEEP/UNCLEAR/EXCLUDE combination. Model judgments are working assumptions, not measured accuracy.
- [x] [#37 — Standard catalog and relevance correction](https://github.com/DickHorner/KEKS/issues/37): one KEEP-union catalog, reproducible projection, explicit stable-ID overrides and SQLite v8 local correction UI with reset/export; excluded concepts remain reviewable.
- [x] [#38 — Shopping areas](https://github.com/DickHorner/KEKS/issues/38): bilingual stable area IDs, profile-specific order, product-form contrasts, explicit compiler overrides and complete assignment. See [SHOPPING-AREAS.md](../catalog/SHOPPING-AREAS.md).
- [x] [#39 — Everyday gaps](https://github.com/DickHorner/KEKS/issues/39): 48 additional concepts, aliases and approved relevance corrections. See [SHOPPING-GAPS.md](../catalog/SHOPPING-GAPS.md).
- [x] [#40 — Runtime integration and regression](https://github.com/DickHorner/KEKS/issues/40): same profile grouping in planner and trip, migration, persistence, corrections, offline and shared-list boundaries. See the [acceptance record](https://github.com/DickHorner/KEKS/issues/40#issuecomment-7701575869).

### Implemented assortment profiles (#33)

SQLite v9 stores an independent profile for each list: General, Supermarket, Drugstore or Hardware. General preserves the legacy default order and KEEP-union suggestions for migrated lists. The three explicit profiles use the generated area projection, prioritize relevant suggestions and allow cross-profile fallback; explicit local EXCLUDE decisions for the selected profile remain effective. History and saved manual departments take precedence. Free/unknown or unresolved ambiguous items remain visible. Empty groups are not displayed. Creation and change of profile leave list UUID, title, items, amounts, units, notes and trip history intact.

The same catalog and grouping logic serve planner and shopping trip. Profile selection is a device-local display preference, including for shared lists. A guest starts with General; changing it does not change remote articles or access controls. Production sharing remains a separate milestone (#21); the release entry point is local SQLite.

Follow-up [#51](https://github.com/DickHorner/KEKS/issues/51) separates explicit concept selection from manual shopping area assignment. Schema v10 stores sparse local item placement metadata without changing existing item identity or legacy department values. The editor offers profile-specific areas, automatic inference and existing saved legacy assignments. Local choices survive profile switches and history; the selected concept informs inference and unit hints independently of the chosen area. Shared-list choices are local and do not alter the Firestore schema. See the [data contract](agrama-reference.md). No custom per-store ordering, drag-and-drop or learning is implemented.

### Integration evidence

The merged runtime at `35973e990c172f4da6022722ceb45337c2ba4780` has 2,106 known concepts, 1,850 KEEP-union standard concepts and 6,318 area assignments with 43 bilingual area IDs. KEEP counts are 1,499 supermarket, 959 drugstore and 613 hardware; these overlap and are not coverage percentages.

The tested PR #50 head `8a11253` has the same Git tree as the merge. [Flutter CI](https://github.com/DickHorner/KEKS/actions/runs/49299436699): 51 Python tests, 75 Flutter tests, clean analysis, debug and ARM64 release builds, lockfile/scaffold and disposable signing checks. [Android process restart](https://github.com/DickHorner/KEKS/actions/runs/49299436673) and [shared-list emulator](https://github.com/DickHorner/KEKS/actions/runs/49299436731) passed. This is functional evidence, not a real-store or production two-device validation.

The signed user-facing [alpha.138](https://github.com/DickHorner/KEKS/releases/tag/v0.1.0-alpha.138) is published from that merge. [Release CI](https://github.com/DickHorner/KEKS/actions/runs/49304979316) successfully rebuilt, tested, signed, verified and published the ARM64 APK. It introduces per-list assortment profiles, more relevant bilingual catalog suggestions, finer shopping areas, everyday catalog additions and local relevance corrections. Existing lists retain their previous default display. There is no new production sharing feature in this alpha.

## Goal

An item can be entered by name alone, reviewed in the details editor
and saved into a plausible shopping area with a useful suggested unit.
Local shopping remains offline and registration-free. The same list can
be arranged for different generic assortment profiles. The user can
correct suggestions and shop without an initial setup wizard.
K.E.K.S. is a general shopping list, not a food or recipe app. Food, household,
personal care, baby, pet, office/school supplies, basic DIY/garden supplies
and everyday non-food purchases are first-class catalog coverage. A grocery,
drugstore, hardware-store or mixed list uses the same item-entry workflow.
Store profiles can select relevant departments without requiring a second
catalog or blocking items from other departments.
The user never has to create a catalog record, select a category or choose
an initial unit in order to add an item. The optional catalog-correction UI is separate from the ordinary
shopping flow.

## Evidence and reuse

German store layouts are similar at the level of broad zones but are not
a universal aisle sequence.

- [ALDI Nord store concept](https://www.aldi-nord.de/unternehmen/immobilien-und-expansion/filialkonzept.html):
  produce, bakery and selected convenience products near the entrance;
  deposit return commonly near the entrance.
- [ALDI Süd store concept](https://www.aldi-sued.de/unternehmen/ueber-uns):
  produce and chilled meat/fish near the entrance; dairy, cheese and cold
  cuts along the far wall; baby products toward checkout.
- [ALDI Nord/Süd common building specification, first store, 24 November 2025](https://www.aldi-nord.de/unternehmen/presse/pressemitteilungen/aldi-nord-und-aldi-sued-baubeschreibung-erste-filiale-in-wolfsburg-oeffnet.html):
  fresh products at entry, outer circulation route.
- [Kaufland planning interview, 3 February 2025](https://unternehmen.kaufland.de/presse/kaufland-corporate-blog/stimmt-es-eigentlich-dass-man-im-supermarkt-immer-gegen-den-uhrzeigersinn-laeuft):
  produce/bakery/to-go, dry foods, chilled foods and service counters,
  frozen and dairy, drinks near checkout. The planner explicitly notes
  different floor areas and directions of circulation.
- [Lidl non-food layout, 7 May 2026](https://unternehmen.lidl.de/pressemitteilungen/2026/260507_non-food-themenwelten?enddate=&search=&startdate=):
  thematic non-food blocks between chilled area and checkout.
- [AnyList category sets](https://help.anylist.com/articles/category-sets/)
  and [OurGroceries categories](https://www.ourgroceries.com/user-guide):
  automatic grouping and reorderable categories are established UX.
  AnyList supports different category sets for the same list.

### Open-source reference: KitchenOwl

Direct inspection of [KitchenOwl at fce44b6](https://github.com/TomBursch/kitchenowl/tree/fce44b6e7200100d0258f46e1ac7ca2c2a059160)
found:
- [German names](https://github.com/TomBursch/kitchenowl/blob/fce44b6e7200100d0258f46e1ac7ca2c2a059160/backend/templates/l10n/de.json)
  and English names: 655 item keys and 10 categories in each locale.
- [Attributes](https://github.com/TomBursch/kitchenowl/blob/fce44b6e7200100d0258f46e1ac7ca2c2a059160/backend/templates/attributes.json):
  655 item keys with category/icon metadata; not a verified unit-default catalog.
- [Ordering implementation](https://github.com/TomBursch/kitchenowl/blob/fce44b6e7200100d0258f46e1ac7ca2c2a059160/backend/app/jobs/item_ordering.py):
  records item precedence from shopping sequences, accumulates a decaying
  pairwise cost matrix, then produces a greedy order. This implementation
  operates on item IDs, not geographic locations. Its dense matrix uses
  quadratic storage and its repeated sum-and-remove ranking has cubic
  worst-case time in the number of learned items.
- Repository/backend license: AGPL-3.0. GPLv3 section 13 permits combination
  with AGPLv3 subject to the applicable terms; it does not silently relicense
  copied code/data under GPL. See [GNU license FAQ](https://www.gnu.org/licenses/gpl-faq.html).
  Do not import templates or code until their specific terms, attribution
  and combined-work obligations are reviewed. The proposal below uses
  independently specified grocery defaults and a smaller category-level
  approach. No KitchenOwl files are copied.

[Open Food Facts](https://openfoodfacts.github.io/openfoodfacts-server/api/tutorials/license-be-on-the-legal-side/)
is a useful future source for barcode lookups, but its product database is
ODbL, not a ready-made localized list of likely shopping units. Do not bundle
the full product database or add a runtime service for this feature.

### Broad catalog sources (reviewed 6 December 2026)

- [Shopify Standard Product Taxonomy v2026-11](https://github.com/Shopify/product-taxonomy/releases/tag/v2026-11)
  (13 November 2026), MIT, is the preferred general merchandise
  vocabulary candidate, not an integration with Shopify's platform.
  Directly parsed dist/de/categories.txt and dist/en/categories.txt in
  the tagged repository tree: 14,606 distinct category IDs, matching
  German and English labels, 26 top-level groups. The generated text
  header says 2026-11-unstable; the numbers refer to the inspected tag
  files, not a byte-verified release download. Verified branches include
  1,122 hardware, 906 health/beauty, 2,286 home/garden, 243 office,
  418 animal/pet, 252 baby/toddler and 764 food/beverage categories.
  These counts include intermediate nodes, not distinct shopping items.
  Examples: ha-6-14-6 screws, ha-6-14-1 wall anchors,
  hg-10-7-4 toilet paper, hb-3-10-13-3 shampoo,
  hb-3-12-19 toothpaste. The compact UTF-8 JSON projection of
  [short category ID, German terminal label, English terminal label]
  for all 14,606 records measured 855,668 bytes, before aliases,
  shopping-unit profiles, index and APK compression. Preserve the MIT
  notice. Prefer the pinned official release assets for a reproducible
  import; filter irrelevant categories, retain meaningful parent terms,
  and use hierarchy to disambiguate duplicate labels. No full attribute
  schema, product SKUs, manufacturer names, SDK or runtime API.
  The source classifies goods; it does not supply preferred purchase units
  or physical store layouts. Map the useful concepts onto K.E.K.S. departments
  and independently curated unit profiles. Enrich common singular/plural
  forms, colloquial aliases and food/non-food gaps from appropriately
  licensed sources. A user can still decide on the actual product in store.
- [EU Common Procurement Vocabulary](https://ted.europa.eu/de/simap/cpv)
  provides 9,454 codes according to the German federal economics ministry
  (https://www.bundeswirtschaftsministerium.de/Navigation/DE/Service/CPV/suche.html).
  Useful cross-check for generic hardware, office and other goods, but
  includes public-sector services and technical procurement language;
  verify reuse terms for the chosen distribution before importing.
- [GS1 Global Product Classification](https://www.gs1-germany.de/standards/produktklassifikation-gpc/)
  covers consumer goods including DIY and electronics, with free
  multilingual access. Redistribution rights for the data have not been
  verified; free access alone is insufficient. Prefer the MIT taxonomy
  and CC0 sources rather than introduce unnecessary license restrictions.

- [Ingredient Atlas at d61454f](https://github.com/ionmesca/ingredient-atlas/tree/d61454f74483bc0544fcf2a96824bf100c37f174):
  promising initial source for generic food AND non-food concepts. The
  directly inspected README reports 1,830 records, 18 categories, 157
  subcategories and 8,735 aliases; food, household, personal-care and pet
  coverage. Its [data license](https://github.com/ionmesca/ingredient-atlas/blob/d61454f74483bc0544fcf2a96824bf100c37f174/LICENSE-DATA.md)
  explicitly releases project-authored metadata as CC0-1.0; tooling is MIT.
  The reviewed schema has kind, category, subcategory, displayName,
  aliases and aliasesDe. The full catalog has not yet been parsed or audited,
  so the published record counts and German coverage are not independently
  verified. Import only relevant public, approved generic metadata; exclude
  images, nutrition, prompts, image metadata and other unused fields.
  No image assets or resolver dependency are needed.
- [Wikidata structured data](https://www.wikidata.org/wiki/Wikidata:Licensing)
  is CC0 and supports multilingual labels and aliases beyond food. Use
  targeted, reproducible development-time extracts for missing generic
  household, stationery, tools, garden and other shopping terms. Review
  category, ambiguity and buying-unit assignments; do not bundle a general
  knowledge graph or query it from the phone.
- [Open Beauty Facts, Open Pet Food Facts and Open Products Facts](https://github.com/openfoodfacts/openfoodfacts-server/blob/main/docs/api/tutorials/scanning-cosmetics-pet-food-and-other-products.md)
  are additional candidate sources for package-unit and category evidence
  outside food. Verify dataset-specific licensing and provenance before
  reuse; prefer generic concepts over branded barcode records.

- [Bundeslebensmittelschlüssel 4.0](https://blsdb.de/download),
  Max Rubner-Institut (2025), DOI
  [10.25826/Data20251217-134202-0](https://doi.org/10.25826/Data20251217-134202-0).
  7,140 food/dish records in German and English, CC BY 4.0. Preferred
  candidate for a broad generic vocabulary with attribution and documented
  transformations. It is not a shopping-unit dictionary. Filter cooked
  variants, prepared dishes and redundant nutrition-specific descriptions;
  do not infer a shopping amount from nutrient reference units. The raw
  XLSX has not yet been imported or profiled.
- [Mealie at 256b1d3](https://github.com/mealie-recipes/mealie/tree/256b1d3cf58cec29ac0286e77de3a90782a2478d/mealie/repos/seed/resources):
  directly parsed German and English food JSON: 580 food rows, 20 category
  keys (18 nonempty), names and plural names; German unit JSON has 30
  entries, not linked to per-item purchasing defaults. A compact UTF-8
  JSON projection of ID, category, German singular/plural and English
  singular/plural measured 38,830 bytes for all 580 rows (no APK compression,
  lookup index or unit hints included). Repository license AGPL-3.0.
- [Open Tandoor Data at be88a6e](https://github.com/TandoorRecipes/open-tandoor-data/tree/be88a6e6c2dec16bb889a87f56789351ad17d53e):
  directly parsed build/de.json: 391 foods, 22 categories, 14 units,
  51 store entries and 163 conversion entries. Includes store category
  assignments and conversions, not verified preferred supermarket purchase
  units. Some store orders are empty. The README specifies ODbL for schema
  and DbCL for contents. If reused, keep the derived data as an independently
  licensed database with attribution and satisfy applicable ODbL obligations.
- [Groly at 1c560ef](https://github.com/peterthepeter/groly/tree/1c560ef5583537cab7ebffe5b560ed3b060dd3ef):
  directly inspected src/lib/categories.ts: 1,341 literal keyword
  occurrences (1,255 distinct strings), 12 keyword groups including
  household and personal care, both German and English. Its
  genericFoodsSeed.ts has optional g/ml/piece nutrition-tracking defaults;
  these are not supermarket purchasing units (e.g. milk in ml). Repository
  license AGPL-3.0.
- Open Food Facts product data provides package-unit evidence and
  multilingual taxonomies, but millions of branded SKUs, nutritional data
  and package reference units are not appropriate for the bundled catalog.
  Use only a targeted, reproducible offline analysis if needed and observe
  the applicable data license. No API dependency or user data transfer.

The earlier example table is a unit-profile specification, not the intended
catalog size. Prefer openly licensed generic source data, then filter,
deduplicate, normalize translations/aliases and assign departments and
purchase-unit profiles offline during development. Do not copy AGPL source
files into the GPL-only application or treat ODbL data as GPL. Check
source-specific terms, provenance, attribution and distribution obligations
before any import. Do not merge incompatible source data into one
untraceable catalog.

No examined source supplies comprehensive German supermarket purchase-unit
defaults as-is. The likely retail unit must be explicitly supplied as
curated data, based on grocery use rather than recipe/nutrition measures:
milk -> l, flour -> kg, rice -> g, apple -> piece, cream -> tub, etc.
Use reusable purchase-unit profiles per product family with specific overrides,
not a hand-written conditional per article. The profiles are authored
and validated by the project, never by the end user.

## Data and UX design

Maintain one comprehensive, compact bundled catalog of generic grocery
concepts with stable IDs, localized names/aliases, default department ID
and ordered unit hints. Aim for thousands of relevant concepts and
aliases covering everyday food, household, personal care, baby, pet and
non-food purchases rather than thousands of brand SKUs. The exact count
is secondary to shopping usefulness; no empirical coverage is claimed. Use one canonical
record per concept and reusable department/unit-profile IDs; keep the
read-only catalog separate from the user's mutable SQLite shopping lists.
Group products by plausible profile-specific shopping area, not by
nutritional classification; preserve existing department overrides.
Do not enumerate brands or package SKUs. Author German and English labels;
allow independent aliases (e.g. Paprika/bell pepper, Paprikapulver/paprika
powder, Quark, Topfen). Preserve the literal user-entered name and existing
(list_uuid, name) identity. A catalog match is metadata, not a rename or
merge of rows.

Lookup: exact normalized name/alias first (trim, case normalization,
whitespace normalization); known specific variants before generic matching.
Avoid arbitrary substring matching. Support tested common inflections,
spelling variants and exact aliases without forcing autocomplete selection.
Unrecognized or unresolved ambiguous entries can be saved as plain text
in Other through the normal details editor; no mandatory catalog creation
or fabricated quantity. The editor offers the piece fallback unit.
Corrections use ordinary item editing, with existing manual departments
taking precedence over catalog inference. History preserves previous
details, including amount and unit; keep free-text units. Profile-specific
manual area choice and concept disambiguation remain follow-up #51.

A unit suggestion is not a guessed quantity. The revised planner opens
the details editor before saving a name, catalog choice or history entry.
Prefill the likely purchase unit or piece and show common unit choices;
do not silently turn 'Reis' into an order for 1 g. Display an actual
quantity only when specified. Explicit units and stored details win.
The earlier no-dialog quick-add proposal is superseded by device feedback
on 12 December 2026. Parsing numeric quick input remains outside this slice.
SQLite v4 stores an explicit quantity-presence marker so that a
new plain entry and an actual quantity of one remain distinguishable.
Legacy values are retained rather than guessing which were user-entered.
Explicit user input and previously saved amounts win.
Do not infer prices, pack sizes, quantities, units from locale, or medical
dosage. Whole amounts follow PR #11; decimal amounts (0.5 l / 1.5 kg) are
a follow-up decision with validation and migration tests.

### Unit-profile examples: German supermarket

The following table is a reviewable specification of likely unit defaults,
not a measured frequency distribution, exhaustive product catalog, or
retailer planogram. Expand the actual catalog from reviewed data sources,
not merely these examples. Units listed in order: first suggested, then useful
alternatives. A single row may cover several independently matched names.
Translate labels for English in the runtime catalog. Department IDs and
relative order are K.E.K.S. proposals.

| Department (ID) | Product names / examples | Suggested units |
| --- | --- | --- |
| Produce (produce) | Apfel, Birne, Banane, Orange, Mandarine, Zitrone, Limette, Grapefruit, Kiwi, Mango, Avocado, Pfirsich, Nektarine, Granatapfel, Ananas, Melone | Stück, kg, g |
| Produce | Erdbeeren, Himbeeren, Heidelbeeren, Brombeeren, Johannisbeeren, Kirschen, Trauben, Pflaumen | g, kg, Schale |
| Produce | Kartoffeln, Zwiebeln, Möhren, Karotten, Rote Bete, Pastinaken, Süßkartoffeln | kg, g, Stück |
| Produce | Gurke, Paprika, Tomate, Zucchini, Aubergine, Kürbis, Brokkoli, Blumenkohl, Kohlrabi, Lauch, Fenchel, Sellerie, Radieschen, Weißkohl, Rotkohl, Wirsing | Stück, g, kg |
| Produce | Kopfsalat, Eisbergsalat, Romanasalat, Chinakohl, Endivie | Stück, g |
| Produce | Feldsalat, Rucola, Spinat, Champignons, Pilze, Spargel, Rosenkohl, grüne Bohnen, Erbsenschoten | g, kg, Packung |
| Produce | Petersilie, Schnittlauch, Dill, Koriander, Basilikum, Minze, Frühlingszwiebeln | Bund, Topf, g |
| Produce | Knoblauch, Ingwer | Stück, g |
| Bakery (bakery) | Brot, Baguette, Toastbrot, Brötchen, Croissant, Brezel, Laugenstange, Kuchen, Muffin, Berliner | Stück, Packung, g |
| Dry grains (grains) | Reis, Couscous, Bulgur, Quinoa, Hirse, Grieß, Polenta, Graupen, Haferflocken | g, kg, Packung |
| Dry grains | Nudeln, Spaghetti, Penne, Makkaroni, Lasagneplatten, Glasnudeln | g, kg, Packung |
| Dry grains | Linsen, Kichererbsen, getrocknete Bohnen, getrocknete Erbsen | g, kg, Packung |
| Baking (baking) | Mehl, Zucker, Rohrzucker | kg, g, Packung |
| Baking | Puderzucker, Speisestärke, Kakao, Kuvertüre, Kokosraspeln, gemahlene Mandeln, Backmohn, Rosinen | g, Packung, kg |
| Baking | Backpulver, Vanillezucker, Trockenhefe, Tortenguss, Gelatine | Päckchen, g, Packung |
| Baking | Frische Hefe | Würfel, g |
| Breakfast & spreads (breakfast) | Müsli, Cornflakes, Granola, Frühstücksflocken | g, kg, Packung |
| Breakfast & spreads | Marmelade, Konfitüre, Honig, Nuss-Nougat-Creme, Erdnussbutter | Glas, g |
| Breakfast & spreads | Knäckebrot, Reiswaffeln, Zwieback | Packung, g |
| Preserved food (preserved) | Mais, Dosentomaten, geschälte Tomaten, Erbsen, Kidneybohnen, Kichererbsen (Dose), Thunfisch (Dose), Kokosmilch | Dose, g, ml |
| Preserved food | Gewürzgurken, Oliven, Sauerkraut, Apfelmus, Rotkohl (Glas), Kapern, Pesto | Glas, g |
| Preserved food | Passierte Tomaten, Tomatenmark, fertige Tomatensoße | Packung, g, Glas, Tube |
| Oil & seasoning (seasoning) | Olivenöl, Rapsöl, Sonnenblumenöl, Sesamöl, Essig, Balsamico | ml, l, Flasche |
| Oil & seasoning | Salz | g, kg, Packung |
| Oil & seasoning | Pfeffer, Curry, Paprikapulver, Zimt, Muskat, Kreuzkümmel, Kurkuma, Oregano, Thymian, Rosmarin, Lorbeer | g, Glas, Packung |
| Oil & seasoning | Senf, Ketchup, Mayonnaise, Sojasoße, Worcestersoße, Tabasco, Salatdressing | Flasche, Glas, g, ml |
| Oil & seasoning | Brühe, Brühwürfel, Suppenpulver | Packung, g, Stück |
| Coffee & tea (coffee_tea) | Kaffee, Kaffeebohnen, Espressopulver, Instantkaffee | g, kg, Packung |
| Coffee & tea | Tee, Kräutertee, Früchtetee | Packung, g |
| Coffee & tea | Kaffeefilter, Kaffeepads, Kapseln | Packung, Stück |
| Snacks & sweets (snacks) | Schokolade, Pralinen, Riegel | Tafel, Stück, g, Packung |
| Snacks & sweets | Chips, Salzstangen, Cracker, Kekse, Gummibärchen, Popcorn, Studentenfutter, Nüsse | g, Packung |
| Snacks & sweets | Kaugummi, Bonbons | Packung, g |
| Fresh meat & fish (meat_fish) | Hackfleisch, Rinderhack, Schweinefleisch, Rindfleisch, Hähnchenbrust, Pute, Geschnetzeltes, Lachs, Kabeljau, Forelle, Garnelen | g, kg, Packung |
| Fresh meat & fish | Steak, Schnitzel, Kotelett, Bratwurst, Hähnchen, Fischfilet | Stück, g, kg |
| Cold cuts & deli (deli) | Salami, Schinken, Mortadella, Aufschnitt, Fleischwurst, Bacon, Räucherlachs | g, Packung |
| Cold cuts & deli | Hummus, Antipasti, Feinkostsalat, Krautsalat, Tofu, Tempeh, frische Falafel | g, Becher, Packung |
| Cold cuts & deli | Frische Tortellini, Gnocchi, frischer Pizzateig, Blätterteig | Packung, g |
| Dairy & eggs (dairy) | Milch, Vollmilch, Frischmilch, Buttermilch, Kefir, Haferdrink, Sojadrink, Mandeldrink | l, ml, Packung |
| Dairy & eggs | Sahne, Schlagsahne, saure Sahne, Schmand, Crème fraîche | Becher, ml, g |
| Dairy & eggs | Joghurt, Quark, Skyr, Frischkäse, Mascarpone, Pudding | g, Becher, Packung |
| Dairy & eggs | Butter, Margarine, Gouda, Emmentaler, Parmesan, Feta, Mozzarella, Camembert | g, Packung, Stück |
| Dairy & eggs | Eier | Stück, Packung |
| Frozen (frozen) | TK-Erbsen, TK-Spinat, TK-Gemüse, TK-Beeren, TK-Fisch, Pommes, Kroketten, Eiswürfel | g, kg, Packung |
| Frozen | Tiefkühlpizza, TK-Brötchen, Fischstäbchen | Stück, Packung, g |
| Frozen | Speiseeis, Eiscreme | ml, l, Packung |
| Drinks (drinks) | Wasser, Mineralwasser, Saft, Apfelsaft, Orangensaft, Limonade, Cola, Eistee, Bier, Wein, Sekt | l, Flasche, Kasten, ml |
| Drinks | Sirup, Spirituosen, Konzentrate | ml, l, Flasche |
| Household (household) | Toilettenpapier, Küchenrolle, Taschentücher, Müllbeutel, Gefrierbeutel, Backpapier, Alufolie, Frischhaltefolie, Schwämme | Packung, Rolle, Stück |
| Household | Waschmittel, Weichspüler, Spülmittel, Allzweckreiniger, Glasreiniger | l, ml, Flasche, kg |
| Household | Geschirrspültabs, Waschmittelpods | Stück, Packung |
| Hygiene (hygiene) | Shampoo, Duschgel, Flüssigseife, Mundspülung, Bodylotion | ml, Flasche |
| Hygiene | Zahnpasta, Sonnencreme, Handcreme | Tube, ml, g |
| Hygiene | Zahnbürste, Rasierer, Rasierklingen, Deo, Seife, Tampons, Binden, Wattepads | Stück, Packung |
| Baby (baby) | Windeln, Feuchttücher, Wickelunterlagen | Packung, Stück |
| Baby | Babybrei, Babynahrung, Milchpulver | g, Glas, Packung |
| Pet supplies (pet) | Katzenfutter, Hundefutter | Dose, g, kg, Packung |
| Pet supplies | Trockenfutter, Katzenstreu, Kleintierstreu | kg, Packung, l |
| Non-food (non_food) | Batterien, Glühbirnen, Kerzen, Blumen, Geschenkpapier, Klebeband, Stifte, Haushaltsgegenstände | Stück, Packung |
| Other (other) | Unknown / ambiguous | none; free text |

Ambiguity examples: fresh tomatoes versus canned tomatoes; fresh spinach
versus frozen spinach; fresh salmon versus smoked or frozen salmon; cream
versus hand cream; butter versus peanut butter; coconut milk versus milk;
fresh milk versus shelf-stable UHT milk; fresh yeast versus dry yeast.
Use explicit product aliases and contextual variants. UHT milk can be
assigned to a shelf-stable department when the store requires it; the
fresh-milk default is not an immutable fact. Allow store-specific placement
corrections if experience shows category-level ordering is insufficient.

## Planner interaction — device feedback, 12 December 2026

The planner opens details when the item name or amount is tapped. Only
the separate checkbox changes checked state; the shopping trip controls
are unchanged. Every name entry, catalog suggestion and history
reactivation opens the same details editor before writing. Cancel leaves
the list and name input unchanged. The editor preloads previous details;
new entries prefer the catalog's first unit, otherwise piece. Standard
unit choices are piece, pack, kg, l, ml, g in that order, with additional
product-specific alternatives. Custom units and unspecified amounts remain
valid. The draft is saved as one local transaction or one Firestore
document merge, not a name-only write followed by a details write.
Reactivation sends only changed detail fields for a known shared item.

## Store order: current defaults and future options

The implemented generic profiles use the compiled area orders, with
General retaining the legacy department sequence. Empty groups and
completed trip items are excluded from the remaining route. Unknown
items remain visible. A profile is independent of list identity and can
be changed before a trip; no arbitrary store-layout editing or learning
is implemented. These are plausible defaults, not asserted store layouts.

Custom per-store order, drag-to-reorder and branch templates are future
proposals, not part of #33 or #35. No GPS, indoor map, retailer API, paid
service or traveling-salesman solver is required. Do not claim an
optimal physical path from category order alone.

### Learning from actual shopping (future proposal, not authorized for implementation)

KitchenOwl proves the feasibility of learning precedence from purchase
sequences. For K.E.K.S., use category-level observations initially, not a
dense item-by-item matrix. Record only the order of local, deliberate
check-offs in a store-specific shopping session; ignore remote check-offs,
bulk operations, undone checks, and repeated appearances of the same
department when extracting a first-visit sequence. Do not derive a trip
from last_confirmed alone: it is overwritten by later checks and has no
store/session identity. A completed session must be explicitly identified;
the existing cleanup action may offer to finish it, but not every cleanup
is a shopping trip. Store only necessary local observations, with reset
and opt-out. No location tracking or analytics.

Illustration: successive trips yield produce before bakery, bakery before
dairy, dairy before frozen. Accumulate pairwise evidence only among
departments actually observed together. Missing categories provide no
evidence. Compare repeated trips, not the number of items checked.
A sparse/ambiguous record leaves the prior order intact. Derive a stable
ranking minimizing disagreements with reliable precedence, breaking ties
using the current manual order; handle inconsistent cycles without
dropping categories. Start with a proposed order after sufficient
consistent observations (e.g. at least three independent sessions and
75% agreement, thresholds to validate); apply after user approval at
session boundaries. Manual correction wins over learning. Automatic
updates may be considered later if stable and reversible. This is a
design proposal, not an implementation of KitchenOwl's exact algorithm.

Resource target: around 20 categories gives at most 400 pair counters
(about 1.6 KiB raw at 32 bits each, before storage overhead), versus
hundreds of thousands of cells for a catalog with hundreds of products.
Lookup by normalized alias should be an in-memory map after loading
the small catalog; no SQL or network call for each typed character.
Measure actual catalog bytes and ARM64 APK delta when implemented.
Do not add an ML runtime, embedding database, extra images, or network
service.

### Non-food coverage is mandatory

Examples for independent acceptance tests (not an exhaustive catalog):
toilet paper -> pack/roll; laundry detergent -> kg/l/pack (powder vs
liquid); dishwashing tablets -> pack/piece; shampoo -> ml/bottle;
toothpaste -> tube/ml; diapers -> pack/piece; cat litter -> l/kg;
dog food -> kg/can/pack; printer paper -> pack/sheet; pens -> piece/pack;
batteries -> pack/piece; screws and wall plugs -> piece/pack;
cable -> m/roll; paint -> l; potting soil -> l/bag; seeds -> pack.
Prefer the appropriate variant-specific unit when the text identifies it.
Ambiguous forms such as detergent retain a plausible pack default or a
short alternative choice, without forcing a selection.

These are product-family coverage requirements, not a commitment to add
specialized product attributes (sizes, voltages, screw threads, dosages,
etc.) or extra store-specific data models. Users can always enter the
desired description as ordinary free text. Use the same small catalog
and general item model across all lists.

## Implementation status and remaining work

Completed on main (14 December 2026):
- [PR #11](https://github.com/DickHorner/KEKS/pull/11): quantity/unit editing and migration.
- [PR #18](https://github.com/DickHorner/KEKS/pull/18), [milestone #17](https://github.com/DickHorner/KEKS/issues/17): offline bilingual catalog, history-first suggestions, unit hints, automatic merchandise grouping and persistent corrections. Historical benchmark and CI evidence remain in the milestone; independent semantic review is still outstanding.
- [PR #24](https://github.com/DickHorner/KEKS/pull/24): local shopping sessions, outcomes and undo.

- [PR #43](https://github.com/DickHorner/KEKS/pull/43), [PRs #46–#50](https://github.com/DickHorner/KEKS/pull/50): Shopping-first (#35–#40) and per-list assortment profiles (#33), as documented above.

The previous catalog's benchmark success does not establish shopping
relevance or physical placement quality. Retain frozen fixtures and
document intentional semantic changes separately. Continue measuring
catalog bytes and ARM64 APK delta; the original provisional catalog
budget was 1 MiB UTF-8.

Remaining work and proposals:
- [#51](https://github.com/DickHorner/KEKS/issues/51): profile-appropriate manual area assignment and ambiguous concept selection; implementation and technical acceptance tracked in its PR.
- Learning from local store-specific sessions only after real-use feedback and explicit authorization; test noise, undo, remote updates, stable ordering, reset and bounded memory. No mid-trip reordering.
- Shared-list production acceptance remains a separate milestone (#21).

For later synchronization, category overrides may be shared as list-item
metadata where intentionally edited, but personal shopping-route profiles
and session learning remain local unless the maintainer explicitly decides
otherwise. This avoids collecting shopping behavior and prevents one
participant's store layout changing another participant's list view.
Do not postpone core sharing indefinitely for optional learning polish.

## Non-goals

No product inventory, full grocery SKU database, barcode scanning, recipe
parser, location permission, route coordinates, retailer scraping,
unverified aisle number prediction, generalized recommendation engine,
or imported proprietary Agrama code. The goal is faster shopping with
the least interaction and small, testable changes.
