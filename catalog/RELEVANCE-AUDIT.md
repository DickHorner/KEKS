# Stationäre Sortimentsrelevanz · #36

**Stand 13. Dezember 2026. Menschliche Prüfung und Freigabe offen.**
[relevance-audit.json](relevance-audit.json) enthält alle Urteile. Die bisherige
Fassung liegt in Git bei `677d388`. Das Audit entscheidet über Standardvorschläge
in Deutschland. Der produktive Katalog, persönliche Eingaben und Einkaufsbereiche
bleiben unverändert.

| Geschäftsart | KEEP | EXCLUDE | UNCLEAR | A = B vor Klärung | Konflikte |
|---|---:|---:|---:|---:|---:|
| Supermarkt | 1.352 | 705 | 1 | 1.893/2.058 (91,98 %) | 165 |
| Drogerie | 818 | 1.240 | 0 | 1.884/2.058 (91,55 %) | 174 |
| Baumarkt | 515 | 1.542 | 1 | 1.967/2.058 (95,58 %) | 91 |

Von 2.058 Konzepten haben 1.711 mindestens ein KEEP, 345 ausschließlich
EXCLUDE und zwei nur EXCLUDE und UNCLEAR. Pro Durchgang gab es 6.174
Einzelurteile. Vor der Klärung stimmten 5.744 davon überein (93,04 %).
Das ist ein Vergleich der Modelle. Ihre gemeinsamen Annahmen können falsch sein.

## Wie die Entscheidung zu lesen ist

Jede Zeile enthält die vollständige Referenzliste und die beiden Hauptnamen,
dann die drei verbindlichen Statuswerte dieses Auditstands in Profilreihenfolge,
drei Begründungscodes, ein Prüfkennzeichen, beide Rohurteile und gegebenenfalls
die ID der Nachprüfung. Nummern in Hinweisen sind Positionen ab 1 in der
gepinnten Reihenfolge. Die Identität ist immer die Referenzliste.

* `rules` entschlüsselt jeden Buchstaben in Status und Grund. Beispielsweise
  bedeutet `XBX` ein reguläres Babyprodukt in der Drogerie, außerhalb des
  üblichen Angebots von Supermarkt und Baumarkt. Die Codes fassen jeweils
  getroffene Urteile zusammen. Es gibt keine automatische Produktzuordnung.
* A und B enthalten je drei Codes, ggf. ein angehängtes `!` für möglichen
  Spezialbedarf und ggf. einen Originalhinweis. Bei gleichem Status blieb
  grundsätzlich die Begründung von A bestehen. Abweichende Rohhinweise bleiben
  als solche lesbar. Das separate Prüfkennzeichen umfasst auch nachträglich
  erkannte Risiken.
* `reviews` dokumentiert die Nachprüfung mit Hauptgrund, Erläuterung und
  Quellen-IDs. Sie präzisiert die finalen Codes und hat Vorrang vor den
  Rohhinweisen. `sources` nennt URL, Abrufdatum, Befund und Grenzen. Alle
  Urteile sind Modellwissen, soweit ein Befund die konkrete Aussage nicht
  ausdrücklich stützt. EXCLUDE behauptet keine universelle Nichtverfügbarkeit.

## Herkunft und Blindvergleich

Gepinnt sind [shopping-candidates.json](https://github.com/DickHorner/KEKS/blob/2e12a9782888a699035bff92f0a99ac3f91308b3/catalog/shopping-candidates.json)
und die [Shopify-Quellhierarchie](https://github.com/DickHorner/KEKS/blob/2e12a9782888a699035bff92f0a99ac3f91308b3/catalog/shopify/categories.json).
Der aktuelle Katalog war identisch mit der Baseline. Aus der Reihenfolge
entstanden zwölf Blöcke mit abwechselnd 171 und 172 Zeilen. Die Grenze nach
Block i ist `floor(i * 2058 / 12)`. Eingabe pro Zeile war die laufende Nummer
und je eine durch Tabulator getrennte Spalte mit allen deutschen bzw. englischen
Namen, verbunden durch `/`. Die alten Gruppen kommen ausschließlich bei der
Reproduktion der Stichprobe zum Einsatz.

A verwendete `gpt-6.3-astra`, B `gpt-6.2-sol`. Je drei neue Kontexte ohne
übernommenen Chatverlauf bearbeiteten parallel die Blöcke 1–4, 5–8 und 9–12.
Beide Seiten erhielten denselben Auftrag in `modelTask` und nur ihre
Namensblöcke. Die Trennung erfolgte über Kontext und Leseauftrag im gemeinsamen
Arbeitsverzeichnis. Es gab keine technische Dateisandbox je Bewerter.
Erst nach Abschluss beider Durchgänge wurden die Ergebnisse verglichen.
Gemeinsame Modellfamilie, gleicher Auftrag und gleiche Reihenfolge können
korrelierte Fehler verursachen. Die gespeicherten Stimmen und Auswertungen
sind reproduzierbar, eine erneute Modellabfrage kann andere Antworten liefern.

| A → B | K→K | K→E | K→U | E→K | E→E | E→U | U→K | U→E | U→U |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Supermarkt | 1.301 | 126 | 5 | 32 | 590 | 0 | 1 | 1 | 2 |
| Drogerie | 769 | 76 | 4 | 92 | 1.115 | 0 | 0 | 2 | 0 |
| Baumarkt | 506 | 55 | 2 | 33 | 1.461 | 1 | 0 | 0 | 0 |

K, E und U stehen für KEEP, EXCLUDE und UNCLEAR. Nach Status von A stimmte B
bei 2.576/2.844 KEEP, 3.166/3.324 EXCLUDE und 2/6 UNCLEAR zu.
In `summary.before` und `sampleBefore` fehlen Paare mit Häufigkeit null.

## Nachprüfung und Grenzen

430 Abweichungen betrafen 382 Konzepte. Gezählt wird pro abweichendem Profil
ein Hauptgrund der Nachprüfung, auch wenn mehrere Einflüsse denkbar sind.

| Hauptgrund | Anzahl | Ausschlaggebender Unterschied |
|---|---:|---|
| Breite | 271 | Reguläres erweitertes Sortiment gegenüber bloßer Aktion oder unsicherer Einzelvariante |
| Identität | 50 | Quellzweck, mehrdeutiger Name oder Oberbegriff |
| Nutzung | 46 | Zweitnutzen etwa im Garten, am Grill oder in der Werkstatt |
| Form | 25 | Verarbeitungszustand, Gebinde oder konkrete Ausführung |
| Dublette | 20 | Kein eigener Kaufzweck neben einem anderen Konzept |
| Passung | 16 | Universalartikel, Verbrauch oder gerätegebundenes Ersatzteil |
| Spezial | 2 | Nischenbedarf |

A nahm besonders im Supermarkt mehr an als B. Bei der Drogerie schwankten
die Annahmen über Bio-Vorräte und Küchenwaren. Beide Modelle überschätzten
mitunter die Haushaltssortimente im Baumarkt oder deuteten Tierpflege als
Menschenpflege. Die Nachprüfung bezog deshalb auch übereinstimmende Urteile
ein. Sie änderte 58 übereinstimmende Profilurteile, darunter Staubsaugerfilter
und mehrere Dubletten. Die ursprünglichen Stimmen bleiben unverändert.

Unter 131 kritischen Konzepten hatten 59 bei A und 63 bei B mindestens ein
KEEP. Sieben der 39 schließlich als Spezialteile ausgeschlossenen Konzepte
hatten mindestens eine solche Stimme. Das betraf Ersatzkissen für Wimpernzangen,
Hautreinigungs-Bürstenköpfe, Schnellkochtopf-Dichtungen, -Griffe und -Ventile,
Druckertintenpatronen und Staubsaugerfilter. Bei 56 markierten Konzepten
verbleibt ein begründetes KEEP, etwa für standardisierte Bits, übliche
Nachfüllprodukte und vollständige Aquariumfilter. Diese Ausnahmen gehören
in die menschliche Zusatzprüfung.

Die 55 Quellenprotokolle umfassen auch unergiebige Suchen. Besonders hilfreich
waren konkrete Bestandsanzeigen für HORNBACH Bornheim, etwa bei Hundefutter,
Aquariumfilter und Spülmaschinensalz. Das sind Momentaufnahmen eines Markts.
GLOBUS beschreibt vor allem große Verbrauchermärkte. ROSSMANN verweist auf
Filialen mit erweitertem Schreibwarenangebot, dm auf ein erweitertes Bio-Regal
in Marktheidenfeld. Online-Produktseiten anderer Varianten liefern nur Indizien.
WMF belegt die Serienbindung eines Ventils. Beim Wokdeckel ist der maßabhängige
Ersatzteilzweck entscheidend. Es wurden weder Bestellungen noch Reservierungen
ausgelöst.

**Zwei Entscheidungen bleiben zurückgestellt.** Keiner der beiden Artikel
wird automatisch aufgenommen.

* Supermarkt, `shopify:fb-2-10-8-26-5` (Wegwarte). REWE unterscheidet den
  verkauften Spross von der Pflanze. Prüfen, ob der Katalog Chicorée meint.
  Beide Modelle waren hier unsicher. Ihr zweiter gemeinsamer Zweifelsfall
  „Desserttheken“ entfällt als Sammelknoten für Brownies und Blondies.
* Baumarkt, `shopify:hg-10-6-11-14-2` (Pflegeöl). Die Quelle meint Edelstahl.
  Vor Aufnahme ein regulär geführtes Edelstahlpflegeöl oder die Gleichwertigkeit
  mit dem nachgewiesenen Spray klären. Der konkrete Öltreffer ist ein
  nicht reservierbares Drittangebot mit widersprüchlichen Artikeldetails.

## Unabhängige menschliche Prüfung

Die ursprünglichen 380 Fälle bleiben eingefroren. Für die Vollständigkeit
kommen alle Konflikte, kritischen Fälle, Unsicherheiten und nachträglich
geänderten Konsensfälle hinzu. Von 524 Zusatzfällen liegen 77 schon in der
Stichprobe. Die gemeinsame Vorlage umfasst damit 827 Konzepte.

1. Aus dem Repository heraus die leere TSV-Datei erzeugen. Der unabhängigen
   Person nur diese Vorlage und die Kriterien aus #36 geben. Die Vorlage
   enthält Quellkontext zur Bedeutungsprüfung und keine Urteile oder
   Markierungen. Eine Aufteilung auf mehrere unabhängige Personen ist möglich.
2. Pro Zeile die drei Statusfelder mit KEEP, EXCLUDE oder UNCLEAR ausfüllen.
   Gründe und Zweifelsfälle im Feld `note` dokumentieren. Vor dem Vergleich
   die unabhängige Version sichern.
3. Die ausgefüllte UTF-8-TSV vergleichen. Das Werkzeug prüft die Identitäten,
   trennt die 380 Stichprobenfälle von den 447 zusätzlichen Fällen und nennt
   jede Abweichung. Keine automatische Übernahme.

```sh
python3 -B tools/review_relevance.py > /tmp/keks-36.tsv
python3 -B tools/review_relevance.py /tmp/keks-36-geprueft.tsv
python3 -B -m unittest discover -s tools
```

Der Blindvergleich A/B auf den 380 Konzepten ergab 357/380 (93,95 %),
342/380 (90,00 %) und 374/380 (98,42 %). Er unterschreitet in zwei Profilen
die Schwelle und ist keine menschliche Abnahme. Für diese müssen je Profil
mindestens 361/380 übereinstimmen. Alle Abweichungen einschließlich der
Zusatzfälle klären. Bei Unterschreitung im unabhängigen Abnahmetest Regeln
überarbeiten und eine neue unabhängige Stichprobe verwenden. Frühere Ergebnisse
bewahren. Der Maintainer bestätigt Kriterien, Schwelle, Zurückstellungen und
Gesamtaudit vor #37. Kein automatischer Merge.
