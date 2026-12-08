# Frozen semantic benchmark v1

Authored before catalog enrichment for milestone #17, separately from
the source projections. This is a development-only evaluation fixture,
not a catalog input or Flutter asset. The existing 90-term German
exact-label source smoke test stays separate.

Rows: [locale, literal input, expected department ID, preferred purchasing
unit ID]. 150 positive cases, 75 German and 75 English: food 30, drugstore,
household, hardware, garden, baby/pet and office/general 20 each. Twelve
additional [locale, input, reason] cases require abstention from confident
exact classification (six ambiguous, six unknown). Suggestions may still
be offered for ambiguous inputs; literal entry must always work.

These are authored judgments about useful shopping defaults, not measured
package frequencies or a population sample. No independent human review
has taken place. Some retail choices admit alternatives; score only the
frozen first choice, not a later alternative. Department IDs follow the
default order in docs/smart-shopping.md. Unit IDs are stable semantic
labels, not localized display strings and not implied quantities.

For each domain report correct category / total and correct first unit /
total separately, including per-language counts and concrete misses.
At least 95% for each metric means at least 29/30 food and 19/20 in every
other domain. Unmatched and wrongly confident ambiguous positives count
as misses, not exclusions. Report abstentions separately (12 cases).
Do not generate aliases, translations or item-specific exceptions from
this fixture or its errors. Improve source families and mappings
systematically; keep independent regression fixtures for lookup behavior.
Do not remove misses or lower thresholds. Any change to this frozen
version requires explicit maintainer review and a new benchmark version.
No accuracy claim until the runtime lookup has been evaluated.

The schema test pins the fixture's Git blob and checks the shape, domain
denominators, balanced locales and abstention split before enrichment.
Later evaluation must exercise the same lookup semantics used by the app.
