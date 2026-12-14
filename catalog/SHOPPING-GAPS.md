# Alltagslücken (#39)

## Vorgehen und Ergebnis

Abgleich von 111 typischen Supermarkt-, 56 Drogerie- und 71 Baumarktbegriffen
aus plausiblen KI-Entwicklungslisten (Grundversorgung, Küche/Backen,
Kühl-/Tiefkühlware, Hygiene/Erste Hilfe, Haushalt, Reparatur/Garten).
Die Begriffe wurden vor dem exakten Namensabgleich formuliert. Keine
empirische Stichprobe, keine Filialbestandsrecherche und keine Prozentabnahme.
Die historischen Benchmarks waren keine Auswahlquelle.

- 48 eigenständige generische Produktformen neu, jeweils mit stabiler
  Shopify-Quellreferenz bzw. authored `#variant` auf einem vorhandenen
  gepinnten Elternkonzept; DE/EN, Kaufprofil, explizite Relevanzentscheidung.
- 11 bestehende Konzepte um gebräuchliche Aliase ergänzt, ohne ihre
  bisherigen Namen, IDs oder Einheiten zu ersetzen.
- Limonade über `relevance-overrides.json` mit KEEP für Supermarkt und
  Drogerie wieder aufgenommen. Keine neue Identität und keine Änderung
  der eingefrorenen Rohurteile.
- Insgesamt 2.106 bekannte Konzepte, 1.850 mit mindestens einem KEEP.
  1.499 KEEP-Zuordnungen Supermarkt, 959 Drogerie, 613 Baumarkt.
  Die vorherigen 2.058 Konzepte und 6.174 Bereichsentscheidungen bleiben
  erhalten. 48 zusätzliche Konzepte, 144 zusätzliche Bereichsentscheidungen.

## Auswahl

Backen und Frühstück: Cornflakes, Vanillezucker, Puddingpulver,
Tortenguss, Trinkkakao, Milchpulver. Haltbare Formen: Gemüsebrühe als
Pulver bzw. flüssige Form, Instantnudeln, Tüten-/Dosensuppe,
Doseneintopf, Dosenravioli und Dosenerbsen. Kühlschrank:
frischer Nudelteig, Spätzle, Maultaschen, Schupfnudeln, frische Lasagne,
gekühlte Fertigsuppe/Fertiggerichte, Sandwich und Fertigsalat. TK-Nudeln
und TK-Kräuter sind eigene Formen. Wiener Würstchen und Cola separat.

Drogerie: Pflaster, Mullbinde, Wunddesinfektion, Kondome, Verbandkasten.
Baumarkt: Arbeitshandschuhe, Staubmaske, Gehörschutz, Brett/Holzplatte/
Kantholz, Lichtschalter, Steckdosenleiste, Kabelkanal, Dichtungsring,
Duschkopf, Wasserhahn, Siphon, Schlauchschelle, PTFE-Band und Baugips.
Schutzmasken/-ausrüstung sind generische Einkaufsbegriffe, keine Aussage
über Schutzklassen oder Eignung für bestimmte Arbeiten.

Alias-Defaults: Salat als Gartensalat, Spülung als Haarspülung, Silikon
als Dichtmasse und Pflanzenstütze als Pflanzenstab. Allgemeine mehrdeutige
Begriffe (Öl, Acryl, Heu, Nüsse, Eis) bleiben frei eingebbar, solange
unterschiedliche kaufbare Formen gemeint sein können. Printer-Toner/
Nachfülltinte bleiben bewusst ausgeschlossene, korrigierbare Konzepte:
keine hinreichend naheliegende Standardaufnahme für diese drei Profile.
Tiefgekühlte Tomaten sind nicht als offensichtlicher stationärer
Alltagsartikel vorausgesetzt; keine erfundene Verfügbarkeit. Bei
unqualifizierten Spätzle, Maultaschen, Schupfnudeln und Sandwich wird der
Kühlbereich als korrigierbarer Default gewählt. Separater To-go-Gang oder
Fertigkonserven-Gang nicht eingeführt.

## Quelle und Reproduktion

`shopping-gap-refinements.json` enthält die vollständigen neuen Zeilen
und additiven Aliase. Die gepinnte Shopify-Taxonomie unter MIT-Lizenz
([Lizenz](shopify/LICENSE)) liefert die Referenzen; die konkreten
kaufbaren Varianten, Übersetzungen, Einheiten und Relevanzentscheidungen
sind redaktionelle KI-Ergänzungen, keine Behauptung, dass die Quelle sie
wörtlich enthält. Der eingefrorene Atlas-/Shopify-Audit wird unverändert
reproduziert. Der vorhandene Refinement-Validator prüft die neuen
Quellreferenzen und Kaufsemantik, danach werden explizite Korrekturen
aus #37 für alte und neue IDs angewandt. Neue cross-locale Namenskollisionen
führen zum Buildfehler. `python3 -B tools/build_shopping_candidates.py`
reproduziert Katalog und Einkaufsbereiche; deutsche Zahlformen wurden
aus der unveränderten gepinnten Wörterbuchquelle nach dem vorhandenen
Verfahren ergänzt. Neue Material-/Massenbegriffe nutzen die bestehende
Invarianzregel. Siehe [GERMAN-NUMBER-SOURCE.md](GERMAN-NUMBER-SOURCE.md).

Keine Änderungen an UI-/DB-/Sync-Architektur oder Kaufsemantik
bestehender Konzepte. #33/#40 bleiben für Integration und sichtbare
Bereichsgruppen zuständig. Laufzeitprüfungen in DE/EN und die bestehende
Korrektur-Regression behalten ihre Assertions. Historische Audit-/
Benchmark-Dateien bleiben bytegleich.
