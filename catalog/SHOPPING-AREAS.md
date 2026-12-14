# Physische Einkaufsbereiche (#38)

## Auftrag und Geltung

Fachliche Zuordnung für Supermarkt, Drogeriemarkt und Baumarkt. Die
aktuellen Issues #35 und #38 sind der Qualitätsvertrag: plausible
Alltagsbereiche, keine Filialbestandsrecherche, keine unabhängigen
Prozentgates, keine menschliche Einzelklassifikationsabnahme. Die
Zuordnung ist eine begründete KI-Arbeitsannahme, keine Beobachtung realer
Regalpläne. Die Reihenfolge ist ein plausibler Startwert.

- `shopping-area-rules.json`: zweisprachige stabile Bereichs-IDs,
  Reihenfolge je Profil, Zuordnung homogener bisheriger Warengruppen,
  spezifische gepinnte Quellfamilien und konzeptbezogene Default-Regeln.
- `shopping-area-overrides.json`: ausdrücklich freigegebene Korrekturen
  je erster stabiler Konzeptreferenz und Profil, z. B. das Objekt
  `{"atlas:egg":{"supermarket":"eggs"}}`. Derzeit leer; keine
  persönlichen Listendaten. Eine Korrektur ist nicht an Namen oder Alias gebunden.
- `shopping-areas.json`: deterministische Projektion in der Reihenfolge
  des vollständigen Review-Katalogs. Jede Zeile enthält ID, genau drei
  Bereichs-IDs und genau drei Entscheidungs-/Regel-IDs; die Spaltenreihenfolge
  ist durch `profiles` definiert. Alle 2.058 bekannten Konzepte sind
  enthalten, auch die derzeit 257 ausgeschlossenen, damit eine
  Relevanzkorrektur aus #37 nicht ohne Bereich bleibt. 1.801 Konzepte
  haben mindestens ein KEEP; wirksame KEEP-Zuordnungen: Supermarkt
  1.465, Drogeriemarkt 941, Baumarkt 596. Insgesamt 3.002 KEEP-Zuordnungen.
  Profilfremde Artikel werden nicht gelöscht.

Die Zuordnung ergänzt die bestehende Produktsemantik, statt Warengruppen
in gespeicherten Listen oder den Audit zu überschreiben. Der Compiler
`python3 -B tools/build_shopping_candidates.py` generiert die Projektion
zusammen mit den bisherigen Katalogassets. Der Compiler prüft Identitäten,
Bereichs-IDs, Sprachbezeichnungen, Referenzen, Vollständigkeit und
Widersprüche. Freigegebener stabiler Override > explizite Konzeptregel >
spezifischste passende Quellfamilie je Quelle > gröbere homogene
Warengruppe > Sonstiges. Bei widersprechenden zusammengeführten Quellen
muss eine explizite Konzeptregel oder Korrektur entscheiden; sonst bricht
der Build ab. Der zusammengeführte Klebeband-Eintrag erhält darum
Schreibwaren im Supermarkt/Drogeriemarkt und Klebstoffe im Baumarkt.

## Plausible Defaults und Abgrenzungen

- Backzutaten einschließlich Mehl, Backpulver und Trockenhefe zusammen;
  frische Hefe bei Kühlmilchprodukten. Eier separat; H-Milch und nicht
  näher qualifizierte Pflanzendrinks im haltbaren Regal. Nicht näher
  qualifizierte Kuhmilch/Laktosefrei-Milch im Kühlbereich als korrigierbarer
  Default, nicht als gesicherte Lagerform. Pflanzliche Sahne als
  haltbarer Default; Kaffeeweißer bei Kaffee, Butterschmalz bei Speiseölen.
  Eierzeugnisse unbestimmter Lagerform bei Eiern, zubereitete Eier bei
  Convenience, Volleipulver bei Backzutaten.
- Trockene Nudeln/Reis/Hülsenfrüchte, frische Pasta/Gnocchi/Fertigteige
  und ausdrücklich gefrorene Formen getrennt; die alte Deli-Zuordnung
  der Frischpasta aus #32/#34 ist in der fachlichen Bereichsprojektion
  korrigiert. Unqualifizierte Gnocchi, Pizza-/Blätterteig als
  Kühl-Default; Udon als Trocken-Default. Tofu/Tempeh/vegetarische
  Alternativen bei gekühlter Feinkost, getrockneter Tofu und TVP bei
  Trockenware, Ei-Ersatz bei Backzutaten als Default. Frisches
  Fleisch/Fisch, Wurst/Aufschnitt, geräucherter Fisch und Kühlfeinkost,
  Konserven getrennt. Kimchi im haltbaren Regal als Default (Kühlware
  existiert). Fertige Salate/Dips bei Kühlfeinkost. Käse bleibt bei
  Kühlmilchprodukten; kein eigener Käsegang behauptet.
- Keine getrennte To-go-/Instantmahlzeiten-Gruppe ohne entsprechenden
  Bestand. Trinkkakao, gewöhnliche TK-Pasta/TK-Tomaten und Instantgerichte
  sind in der jetzigen Datenbasis nicht als eigene passende Konzepte
  nachgewiesen; Lückenprüfung gehört zu #39. Kontraste im Test nutzen
  tatsächlich enthaltene TK-Lasagne, TK-Fertigteige und TK-Bohnen.
  Frische/konservierte Tomaten sind separat. Alkohol separat,
  fertig abgepackte Kekse/Fudge/Eiswaffeln bei Snacks, nicht bei Brot.
- Haushaltspapier, Folien, Backpapier und Beutel zusammen; Waschen und
  Reinigen getrennt von Kochgeschirr/Haushaltswaren. Langlebige
  Wäscheausstattung bei Haushaltswaren. Drogerie teilt Körperpflege in
  Haar, Körper/Rasur, Zähne, Gesicht/Kosmetik, Menstruation/Intim und
  Gesundheit/Erste Hilfe. Lebensmittel/Drinks dort gemeinsam;
  Schreibwaren, Leuchtmittel und saisonale Pflanzenbedarfsartikel
  haben plausible eigene Bereiche. Keine neue Sortimentsrelevanz.
- Baumarkt trennt Befestigung/Beschläge, Werkzeuge, Elektro, Farbe,
  Klebstoffe, Baustoffe/Holz, Bad, Garten und Haushaltsbedarf. Tierbedarf
  bleibt zusammen, weil die bisherigen relevanten Heimtierfamilien
  als ein Bereich behandelt werden. Relevante Lebensmittel ohne
  nachvollziehbaren Baumarktregalbereich bleiben Sonstiges, insbesondere
  elf frische Küchenkräuter, deren Produktform keinen Topf oder eine
  Gartenpflanze zusichert, normales Wasser und Schnürsenkel. Destilliertes
  Wasser und Natron bei Reinigung, Babybadewanne bei Bad, Windeleimerbeutel
  bei Haushaltspapier/Beuteln. 13 KEEP-Zuordnungen im Baumarkt zu
  Sonstiges; keine im Supermarkt oder Drogeriemarkt. Diese sind
  ausdrücklich unsichere Defaults, keine neue EXCLUDE-Entscheidung.

## Historischer Schnittstellenstand und Abnahme von #38

Im fachlichen Slice #38 keine Änderung an Flutter-Code, SQLite, Sync, Aliasauflösung,
Katalogmitgliedschaft, bisherigen Department-IDs, Kaufmengen oder
Einheiten. Die Projektion ist Entwicklungsdaten, noch kein neues
Runtime-Asset; keine APK-/Startkosten. #33 aktiviert die passende
Bereichsfolge im Planer und Einkaufsmodus und muss eine vorhandene
gespeicherte manuelle Zuordnung vor der generierten Profilzuordnung
berücksichtigen (einschließlich freier Texte und mehrdeutiger Namen).
#40 prüft die integrierte Darstellung und keine Doppelanzeige.
Die Katalogkorrektur-UI aus #37 bleibt wirksam für Relevanz; neue
Bereichskorrekturen sind in diesem fachlichen Slice als stabiler
Compiler-Override möglich, nicht als zusätzliche UI oder DB-Migration.

Die Tests `tools/test_build_shopping_areas.py` prüfen Vollständigkeit,
DE/EN, Formkontraste, profilspezifische Zuordnung, Reproduzierbarkeit,
Priorität freigegebener Korrekturen bei erneuter Relevanzaufnahme bzw.
Namensrevision und die Ablehnung unbekannter Referenzen/Konflikte.
`tools/test_build_shopping_candidates.py` prüft die Projektion zusätzlich
gegen den aus gepinnten Quellen neu aufgebauten Bestand. Alte
Benchmarkdateien und ihre Runtime-Semantik bleiben unverändert.

## Erweiterung durch #39

Die oben genannten Bestandszahlen dokumentieren den abgeschlossenen #38-Slice.
Die Lückenergänzung erweitert die Projektion auf 2.106 Konzepte und 6.318
Bereichsentscheidungen; die Zuordnungen der vorherigen 2.058 Konzepte sind
unverändert. Neue gekühlte Fertiggerichte, Erste Hilfe, Arbeitsschutz und
Sanitärbedarf erhalten spezifische Regeln. Details: [SHOPPING-GAPS.md](SHOPPING-GAPS.md).

## Runtime-Integration (#33/#40)

Das vorhandene Projektionsasset wird zusammen mit dem Review-Katalog
gebündelt und beim Laden einmalig auf vollständige IDs, gültige Profile,
Bereiche und zweisprachige Labels geprüft. Die Indizes werden bei einer
lokalen Relevanzkorrektur wiederverwendet. Keine neue Datenquelle oder
zusätzliche generierte Katalogkopie. Der ungepackte Projektionsumfang
am Integrations-Ausgangsstand beträgt 277.150 Byte; APK-Größe und
Startzeit sind nicht aus dieser Dateigröße ableitbar.

Allgemein erhält die bisherige Standarddarstellung. Bei den drei
expliziten Profilen bestimmen Bereichsfolge und Bereichslabels dieses
Asset. Gespeicherte Warengruppen behalten Vorrang; vorhandene Gruppen,
die nicht im Profil vorkommen, werden vor Sonstiges eingeordnet.
Unbekannte oder nicht eindeutig aufgelöste freie Texte bleiben sichtbar.
Planer und Einkaufsmodus verwenden dieselbe Zuordnungslogik. Das Profil
ist eine gerätelokale Listenpräferenz, keine neue Firestore-Eigenschaft.
Die Runtime-Integration ist in PR #50 gemergt und technisch abgenommen
(siehe [#40](https://github.com/DickHorner/KEKS/issues/40)).
Folgeissue [#51](https://github.com/DickHorner/KEKS/issues/51) ergänzt
profilgerechte manuelle Bereichswahl und getrennte Konzeptauflösung als
gerätelokale Metadaten (SQLite v10). Alte gespeicherte Warengruppen
bleiben erhalten; Automatisch kann sie für das gewählte Profil
ausdrücklich übersteuern. Die fachlichen Regeln und generierten Daten
bleiben unverändert. Siehe [Datenvertrag](../docs/agrama-reference.md).
