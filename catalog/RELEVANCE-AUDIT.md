# Sortimentsrelevanz · #36

Zwei vollständige KI-Bewertungen bilden den vorläufigen Ausgangsbestand. Keine Filialbestandsrecherche oder menschliche Klassifikationsabnahme. Rohurteile und Begründungscodes bleiben unverändert; die verworfene Nachprüfung bleibt in Git bei cfefd3b6f7dc358a84d1b1c9e1f76b704e53245c nachvollziehbar.

Je Profil gilt KEEP vor UNCLEAR vor EXCLUDE. Bei gleichem Status gilt der erste Begründungscode. UNCLEAR ohne KEEP wird nicht automatisch aufgenommen. Explizite spätere Korrekturen anhand stabiler Konzeptreferenzen haben Vorrang, auch bei Neugenerierung. Keine Runtime-Änderung in #36.

| Profil | KEEP | EXCLUDE | UNCLEAR |
|---|---:|---:|---:|
| supermarket | 1465 | 590 | 3 |
| drugstore | 941 | 1115 | 2 |
| hardware | 596 | 1461 | 1 |

1801 Konzepte mit mindestens einem KEEP. 5.744/6.174 übereinstimmende Rohurteile sind keine empirische Genauigkeitsmessung.

## Explicit relevance corrections (#37)

`relevance-audit.json` and `relevance-cleanup.json` remain the frozen audit and
initial cleanup evidence. Approved corrections go into
`relevance-overrides.json`: an object keyed by the first stable source ID,
with an object of profile IDs (`supermarket`, `drugstore`, `hardware`) and
explicit `KEEP` / `EXCLUDE` values. Omitted profiles retain the audit decision.
The compiler validates IDs and decisions and applies the corrections without
mutating the audit. Review and merge exported local corrections deliberately;
never automatically import shopping history or personal data.

`python3 -B tools/build_shopping_candidates.py` generates both the filtered
`shopping-candidates.json` and the complete compact
`relevance-candidates.json` (the same five product columns plus the three
effective profile decisions in audit order). The latter replaces the filtered
asset in the app so previously excluded concepts remain individually correctable.
The app proposes only concepts with at least one effective KEEP. If approved
corrections change default membership, also rebuild German number forms using
the pinned lexicon as documented in [GERMAN-NUMBER-SOURCE.md](GERMAN-NUMBER-SOURCE.md).

## Everyday gaps (#39)

The 2,058-row original audit and cleanup diff stay frozen. Later source-linked
additions and additive aliases live in `shopping-gap-refinements.json`, with
explicit authored profile decisions for new IDs. They are validated after the
original audit and before `relevance-overrides.json` is applied to the combined
set. No fabricated historical audit votes. See [SHOPPING-GAPS.md](SHOPPING-GAPS.md).
