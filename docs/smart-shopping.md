# Smart grocery defaults and store order — proposal

Status: original proposal dated 6 December 2026; parts have since been implemented. The Shopping-first quality contract below records the proposed next milestone as of 12 December 2026.
This complements [the Agrama reference](agrama-reference.md); it does not
replace the observed Agrama semantics or the quantity slice in PR #11.

## Shopping-first quality contract — 12 December 2026

Status: proposed acceptance contract, not implemented or empirically validated. This section supersedes earlier catalog relevance, department placement and implementation-order proposals where they conflict. The older unit-profile table remains a historical unit reference, not an authoritative placement table (notably eggs, UHT milk, fresh yeast and chilled pasta). Issues #35–#40 track execution and approval; this document records their decision rules and acceptance contract. Keep both aligned when an approved criterion changes.

### [#35 — Meilenstein: Shopping-first – relevanter Katalog und Einkaufsbereiche](https://github.com/DickHorner/KEKS/issues/35)

#### Ziel
KEKS erleichtert den stationären Einkauf. Alltagsrelevanz und räumliche Zusammengehörigkeit haben Vorrang vor Vollständigkeit einer Onlinehandelstaxonomie.

#### Reihenfolge / Freigabegates
1. Relevanzaudit des vollständigen Runtime-Katalogs.
2. Familienbasierte Bereinigung bei unveränderten gepinnten Quellen.
3. Einkaufsbereiche nach realer räumlicher Zusammengehörigkeit, nicht Produktontologie.
4. Fehlende Alltagsprodukte systematisch ergänzen.
5. Unabhängige Einkaufslistenvalidierung und erst danach produktive Integration.

#### Bestandsschutz
Freie Eingabe, persönliche Historie, manuelle Zuordnungen, Mengen, Einheiten, Listenidentität und Synchronisierung erhalten. Keine neue Runtime-KI, keine neue Abhängigkeit, keine Filialortung oder TSP-Optimierung (#13). Keine fremden Daten ohne Lizenzprüfung. #32/#34 und #33 vor Integration mit diesem Meilenstein abgleichen; keine parallele Weiterentwicklung widersprüchlicher Katalogregeln. #31 und #21 sind unabhängige Arbeitsstränge.

#### Definition of Done
Alle verlinkten Arbeitspakete mit überprüfbaren Ergebnissen abgeschlossen; menschliche Freigabe der Einkaufslogik, grüner CI-Nachweis und Bestandsschutz. Alte Benchmarks unverändert als historische Regression erhalten; neue UX-Validierung separat. Keine Freigabe allein aufgrund hoher Kataloggröße oder alter Klassifikationsquote.

#### Arbeitspakete
- [ ] #36
- [ ] #37
- [ ] #38
- [ ] #39
- [ ] #40

#### Verbindlicher Qualitätsvertrag (Entwurf zur Maintainer-Freigabe)
Drei getrennte Entscheidungen: (1) Aufnahme in den Standardkatalog, (2) physischer Einkaufsbereich je Geschäftsart, (3) plausible Reihenfolge. Keine Ableitung von (1) oder (2) allein aus Shopify, semantischer Ähnlichkeit oder Online-Shop-Navigation. Ein Produkt kann relevant für Baumarkt, aber nicht für Supermarkt sein. Freie Eingabe bleibt immer möglich.
Belege: gewöhnliches stationäres Sortiment, offizielle Sortiments-/Regalhinweise oder unabhängige dokumentierte Einkaufslisten; Onlineangebote nur Indiz, Marketplace und Versand-only kein Nachweis. Keine Vollständigkeitsbehauptung aus Stichproben. Familienbelege nur bei tatsächlich homogener Familie. Unklarheit explizit, keine erfundenen Daten.
Die konkreten Entscheidungsregeln und messbaren Gates stehen in #36–#40. Numerische Schwellen dort sind vorgeschlagene Engineering-Abnahmegrenzen, keine empirisch ermittelten Marktwerte; Maintainer bestätigt sie vor Audit/Benchmark. Änderungen daran vor Testauswertung begründen und freigeben. Kein produktiver Merge ohne alle Gates.

### [#36 — Shopping-first 1/5: Vollständiger Sortimentsrelevanzaudit](https://github.com/DickHorner/KEKS/issues/36)

Teil von #35. Erstes Arbeitspaket.

#### Auftrag und Abnahme
Baseline 2e12a97: 2058 Konzepte; aktuellen Stand vor Beginn neu erfassen. Jede Familie und jedes Konzept nachvollziehbar als relevant je Geschäftsart, Spezialbedarf oder unklar erfassen. Kriterien: übliche Einkaufszettel und stationäres Sortiment; keine pauschale Löschung aufgrund persönlicher Erfahrung. Spezialersatzteile (z.B. Schnellkochtopfventile) ausdrücklich prüfen. Ergebnis: reproduzierbare vollständige Auditliste, Summen, Quellen/Begründungen, offene Fälle und menschliche Freigabe. Noch keine Runtime-Änderung.

Stop nach dokumentiertem Ergebnis; nächster Slice erst nach Freigabe.

#### Entscheidungsregeln
Bewertung getrennt für Supermarkt, Drogerie, Baumarkt; gemischt ist die Vereinigung relevanter Sortimente, kein Auffangbecken für Spezialteile.
- KEEP: generischer, eigenständig kaufbarer Artikel des üblichen stationären Sortiments (auch selten benötigte normale Artikel wie Glühbirnen oder Backpulver); nicht bloß eine Oberkategorie, Marke, SKU oder Verpackungsgröße.
- EXCLUDE: Spezialersatzteile, modellgebundenes Zubehör, Industrie-/Gewerbebedarf, Versand-/Marketplace-only, nicht kaufbare Taxonomieknoten oder redundante Varianten ohne Einkaufsnutzen. Beispiel Schnellkochtopfventil, Wokdeckel als Ersatzteil; ein gewöhnlicher Kochtopf kann dagegen im passenden Sortiment relevant sein. Keine pauschale Entfernung langlebiger Waren.
- UNCLEAR: widersprüchliche Belege, Aktionsware ohne reguläres Sortiment, nicht trennbare Produktformen. Nicht automatisch KEEP oder EXCLUDE.
Belegregel: für KEEP reguläres stationäres Sortiment bei mindestens zwei unabhängigen Handelsketten der Geschäftsart oder ein direkter stationärer Sortimentsbeleg plus unabhängiger dokumentierter Alltagsbedarf. Online-Shop ohne stationären Bezug genügt nicht. Für EXCLUDE strukturelle Eigenschaft (z.B. modellgebundenes Ersatzteil) oder dokumentierte fehlende Relevanz nach Prüfung; bloßes Nichtfinden ist UNCLEAR. Familienregel darf Belege vererben, wenn alle Kinder die entscheidende Eigenschaft teilen; Ausnahmen explizit.
#### Prüfverfahren
Audit gegen gepinnten Commit; jede Zeile mit stabiler Quellreferenz, Name, Geschäftsart, Status, Regel-ID, Beleg/Begründung und ggf. Ausnahme. Quellen mit URL/Datum/konkretem Befund; keine SKU-Massensammlung. Vor Audit unabhängige Prüfstichprobe festlegen: mindestens 20 Konzepte pro bisheriger Gruppe (oder alle wenn kleiner), zufällig reproduzierbar, zusätzlich alle strittigen und Spezialteil-Familien. Zweite Prüfung durch Maintainer oder unabhängigen Reviewer ohne Übernahme der Erstentscheidung.
#### Abnahme
- [ ] 100% der Baseline-Konzepte erfasst, keine doppelte Entscheidung je Konzept/Geschäftsart; Summen stimmen.
- [ ] Jede Entscheidung nachvollziehbar belegt; alle UNCLEAR separat mit Auflösungsentscheidung oder begründeter Zurückstellung.
- [ ] Mindestens 95% Übereinstimmung der unabhängigen Stichprobe je Geschäftsart; alle Abweichungen geklärt, keine bekannten Spezialteile fälschlich KEEP. Bei Nichterreichen Regeln überarbeiten und neue unabhängige Stichprobe.
- [ ] Maintainer bestätigt Regeln und Audit; keine Runtime-Änderung.

### [#37 — Shopping-first 2/5: Standardkatalog familienbasiert bereinigen](https://github.com/DickHorner/KEKS/issues/37)

Teil von #35. Vorgänger: #36.

#### Auftrag und Abnahme
Blockiert bis Audit freigegeben. Bestehende Compiler/Refinements verwenden; irrelevante Familien ausschließen, begründete Ausnahmen dokumentieren. Gepinnte Quellen, Lizenzen und Identitäten behalten; freie Eingabe und persönliche Historie nicht beschränken. Vorher-nachher-Diff, vollständige Abdeckung der Auditentscheidungen, keine neuen Namenskollisionen, reproduzierbarer Build und Regressionstests. Keine willkürliche Zielgröße.

Stop nach dokumentiertem Ergebnis; nächster Slice erst nach Freigabe.

#### Korrektur aus der Nutzung
Der Planer öffnet „Katalog korrigieren“ aus dem Suchfeld oder dem Listenmenü.
Die Suche umfasst auch die bekannten ausgeschlossenen Konzepte. Explizite
KEEP-/EXCLUDE-Entscheidungen je Profil bleiben lokal unter der stabilen
Konzept-ID gespeichert; „Standard übernehmen“ entfernt die lokale Entscheidung.
Ein KEEP in mindestens einem Profil macht das Konzept zum Standardvorschlag.
Lokales Ausblenden lässt die bisherige Metadatenauflösung für freie Eingabe
und vorhandene Artikel bestehen; gespeicherte Listen-/Historienwerte und
Sync bleiben unverändert. Die Zwischenablage enthält ausschließlich
Konzept-IDs, Profile und Entscheidungen. Freigegebene Korrekturen werden
in `catalog/relevance-overrides.json` übernommen und vom Compiler vor der
Standardprojektion angewendet. Der eingefrorene Audit bleibt unverändert.
Sortierbereich-/Namenskorrekturen und echte Neukonzepte sind separate Slices
(#38/#39); die vollständige Profilwahl pro Liste bleibt #33.

#### Entscheidungsregeln
Nur freigegebene KEEP-Konzepte in den jeweiligen Standardumfang; EXCLUDE nicht ausliefern, UNCLEAR nicht automatisch aufnehmen. Ein KEEP in irgendeiner Geschäftsart bleibt im gemeinsamen Katalog; kein Löschen persönlicher Einträge. Familienfilter vor Einzel-Ausnahmen; spezifischere freigegebene Regel gewinnt, Konflikt ohne eindeutige Regel blockiert Generierung/Freigabe. Synonyme nur zusammenführen, wenn dieselbe kaufbare Produktform und Einheitensemantik erhalten bleiben.
#### Prüfverfahren und Abnahme
- [ ] Maschinenlesbarer Diff mit Quellreferenz, alter/neuer Entscheidung, Regel-ID; 100% der freigegebenen Auditentscheidungen umgesetzt, null unbegründete Abweichungen.
- [ ] Null EXCLUDE-only-Konzepte und null ungeklärte UNCLEAR im neuen Standardkatalog; alle KEEP-Konzepte erhalten oder dokumentiert äquivalent zusammengeführt.
- [ ] Zwei Generierungen aus identischen Inputs bytegleich; keine neuen normalisierten Namenskollisionen, keine Änderung gepinnter Quelldaten.
- [ ] Regression: Spezialteil frei eingeben, speichern, erneut aus Historie auswählen; bestehende Artikel/Einheiten/Notizen/manuelle Kategorien und geteilte Listen unverändert.
- [ ] Größen-/Anzahl-Diff berichten, keine Zielgröße; Compiler-/Testnachweis und Maintainer-Freigabe.

### [#38 — Shopping-first 3/5: Einkaufsbereiche statt Produkttaxonomie](https://github.com/DickHorner/KEKS/issues/38)

Teil von #35. Vorgänger: #37.

#### Auftrag und Abnahme
Blockiert bis Bereinigung freigegeben. Familien/Varianten systematisch auf räumlich zusammengehörige Bereiche abbilden. Eier getrennt von Kühlmilch; H-Milch, Backbedarf, gekühlte Convenience, Trockenware und TK differenzieren. Mehrdeutigkeit explizit dokumentieren; plausible Standardreihenfolge genügt, keine Grundrissstudie. #32/#34 und #33 berücksichtigen. Vollständiges Mapping mit Konfliktliste, stabilen IDs, DE/EN-Bezeichnungen und menschlicher Freigabe; keine neue Runtime-Architektur.

Stop nach dokumentiertem Ergebnis; nächster Slice erst nach Freigabe.

#### Sortiervertrag
Primär: Ort, an dem die konkret bezeichnete Produktform im typischen stationären Einkauf gefunden wird. Nicht botanische Herkunft, Zutaten, Ernährungsform oder Shopify-Elternkategorie. Eine sichtbare Gruppe entspricht einem zusammenhängenden typischen Einkaufsbereich; Untergruppen nur wenn ein separater Gang/Regalbereich plausibel belegt ist. Reihenfolge sekundär, kein Anspruch auf universelle Filialroute.
Priorität: gespeicherte Nutzerzuordnung > explizite Produktform/Lagerzustand > spezifische homogene Quellfamilie > übergeordnete homogene Familie > belegter Standard für unqualifizierten Namen > Sonstiges/Prüffall. Konflikte zwischen Quellen nicht still auflösen. Kühlzustand nicht aus bloßer Produktart erfinden. Mehrdeutige Produkte mit begründetem Default und Korrekturmöglichkeit; keine Mehrfachanzeige desselben Listeneintrags.
#### Zielbereiche Supermarkt (verbindliche Ausgangsregeln, Zusammenlegung/Split nur begründet)
- Obst/Gemüse: frische unverarbeitete Ware; Konserven/TK getrennt.
- Brot/Backwaren: kaufbares fertiges Brot/Brötchen; Backzutaten: Mehl, Backpulver, Trockenhefe, Backmischung, Backdekor; frische Hefe zum belegten Kühlbereich.
- Trockenware: trockene Nudeln, Reis, Hülsenfrüchte; Konserven/Gläser: haltbar eingelegte Ware, Dosentomaten; haltbare Fertiggerichte: Instantgerichte und verzehrfertige ungekühlte Mahlzeiten, sofern separater Bereich belegt.
- Würzen/Öle: Gewürze, Speiseöle, Essig, Würzsaucen; Frühstück: Müsli, Marmelade, Brotaufstrich; Kaffee/Tee/Kakao; Süßwaren/Knabberartikel.
- Eier: Schaleneier separat von Kühlmilch; haltbare Milch/Pflanzendrinks separat von gekühlter Milch. Kühlmilchprodukte: Frischmilch, Joghurt, Quark, Butter; Käse und Aufschnitt nur separat, wenn räumlich sinnvoll. Fleisch/Fisch: frische Ware; geräucherte/konservierte Formen nach tatsächlichem Regal.
- Gekühlte Convenience: frische Ravioli/Tortellini, Fertigteige, gekühlte Fertiggerichte; gekühlte Feinkost: z.B. fertige Salate/Dips, falls eigener Bereich; To-go: Sandwiches/ready-to-eat nur bei belegtem separatem Bereich, sonst passende Kühlgruppe.
- TK: alle ausdrücklich tiefgekühlten Formen, auch Pizza, Gemüse und Eis; Getränke: übliche ungekühlte Getränke, Alkohol separat sofern eigener Bereich.
- Haushaltspapier/Folien/Beutel, Waschen/Reinigen, Körperpflege, Baby, Tier, allgemeine Haushaltswaren: getrennt soweit übliche Regalbereiche; Backpapier nach belegtem Default, keine Doppelanzeige.
Drogerie: Haarpflege, Körperpflege, Zahnpflege, Gesicht/Kosmetik, Haushalt/Reinigung, Baby, Tier als Ausgangsbereiche. Baumarkt: Befestigung, Werkzeuge, Elektro, Farbe, Garten als Ausgangsbereiche. #33 implementiert Profile später; hier nur fachliche Zuordnung, keine neue UI/DB.
#### Prüfverfahren und Abnahme
- [ ] Vollständige Tabelle aller KEEP-Konzepte mit Zielbereich je relevantem Sortiment, Regel-ID, Beleg, Konflikt/Default; genau eine wirksame Standardgruppe je Konzept/Profil.
- [ ] Für jede Gruppe mindestens zwei unabhängige stationäre Sortiments-/Regalbelege oder dokumentierte direkte Beobachtungen; keine umfassende Grundrissstudie nötig. Belege für Zusammengehörigkeit und Abgrenzung, nicht nur Online-Taxonomie.
- [ ] Vor Mapping unabhängige Paar-/Kontrasttests festlegen: Mehl+Backpulver zusammen; Eier≠Frischmilch; H-Milch≠Frischmilch; trockene/frische/TK-Pasta getrennt; frische/Dosen/TK-Tomaten getrennt; Waschmittel≠Kochgeschirr. Mindestens 10 weitere Paare je Geschäftsart aus tatsächlichen Sortimenten, erwartete Beziehung unabhängig begründen.
- [ ] 100% der genannten Kernkontraste korrekt; mindestens 95% der unabhängig belegten Paarbeziehungen je Geschäftsart korrekt; alle Fehler dokumentiert und kritische Fehlgruppierungen behoben. Keine erzwungene Trennung, wenn stationäre Belege gerade Zusammengehörigkeit zeigen; solche Konflikte vor Testfreigabe klären.
- [ ] Keine unaufgelösten Konflikte als sichere Zuordnung; Defaults und Sonstiges ausdrücklich freigegeben. Maintainer bestätigt Granularität und plausible Reihenfolge.

### [#39 — Shopping-first 4/5: Alltagslücken im Katalog schließen](https://github.com/DickHorner/KEKS/issues/39)

Teil von #35. Vorgänger: #38.

#### Auftrag und Abnahme
Blockiert bis Einkaufsbereiche freigegeben. Unabhängig vom bisherigen Katalog realistische Sortimente und Einkaufszettel prüfen; fehlende gebräuchliche Produktformen, DE/EN-Namen und Einheiten ergänzen. Quellen/Lizenzen prüfen, Familienregeln bevorzugen. Abdeckung und verbleibende Lücken dokumentieren; keine Benchmark-Aliase als Trainingsquelle, keine Vollständigkeit des Onlinehandels anstreben.

Stop nach dokumentiertem Ergebnis; nächster Slice erst nach Freigabe.

#### Aufnahmeregeln
Neue Konzepte müssen KEEP nach #36 erfüllen, eine tatsächlich kaufbare generische Produktform darstellen und eine Lücke schließen. Kein neuer Eintrag allein für Marke, Geschmack, Größe oder Synonym, sofern Einkaufsbereich und Einheit unverändert bleiben. Unterschiedliche Lager-/Produktformen separat, wenn sie Einkaufsort oder Kaufentscheidung verändern. DE/EN gebräuchliche Namen und belegte Alias-/Einheitenwahl; keine erfundenen Übersetzungen oder Standardmengen.
#### Prüfverfahren und Abnahme
- [ ] Unabhängige Entwicklungslisten vor Katalogabgleich erstellen: mindestens 10 vollständige Listen je Geschäftsart mit je mindestens 10 unterschiedlichen relevanten Artikeln, verschiedene Einkaufsanlässe; Herkunft dokumentieren, keine Kopie des vorhandenen Katalogs. Nicht mit finalem Holdout #40 vermischen.
- [ ] Jede fehlende/mehrdeutige Eingabe als Lücke, Aliasproblem, bewusst freie Eingabe oder unklar dokumentieren; alle bestätigten KEEP-Lücken schließen oder mit Maintainer begründet zurückstellen.
- [ ] Mindestens 95% der relevanten Entwicklungslisteneingaben je Geschäftsart und Sprache korrekt als generisches Konzept erkannt; keine bekannten kritischen Lücken (Grundnahrungsmittel, Hygiene, grundlegender DIY-Bedarf) offen.
- [ ] Jede Ergänzung mit Quelle/Lizenz, Regel, Zielbereich und Einheit; keine neuen Namenskollisionen, reproduzierbarer Build; unbekannte Namen weiterhin frei eingebbar. Kein Zugriff auf Holdout-Aliase zur Optimierung.

### [#40 — Shopping-first 5/5: Einkaufslistenvalidierung und Integration](https://github.com/DickHorner/KEKS/issues/40)

Teil von #35. Vorgänger: #39.

#### Auftrag und Abnahme
Blockiert bis Schritte 1–4 freigegeben. Unabhängige vollständige Einkaufslisten vor Auswertung einfrieren; Abdeckung, irrelevante Vorschläge, räumliche Gruppierung und vermeidbare Bereichsrückkehr getrennt messen. Abnahmekriterien vor Test festlegen, keine nachträgliche Schönung alter Benchmarks. Planer/Einkaufsmodus, freie Eingabe, Historie, manuelle Kategorien, Migration, geteilte Listen, DE/EN und Offline prüfen. Reproduzierbarer Katalog, CI grün, menschliche UX-Freigabe; PR statt direktem Merge. Sortimentsprofile #33 separat koordinieren.

Stop nach dokumentiertem Ergebnis; nächster Slice erst nach Freigabe.

#### Unabhängiges Abnahmeverfahren
Vor Test: Maintainer bestätigt Schwellen, Testlisten, erwartete generische Konzepte, Einkaufsbereiche und Paarbeziehungen anhand unabhängiger stationärer Belege. Mindestens 10 vollständige neue Listen je Geschäftsart mit mindestens 10 unterschiedlichen Artikeln je Liste, DE/EN äquivalente Eingaben getrennt auswerten; zusätzlich mindestens 30 Spezialteil-/unbekannte Eingaben und 30 Lagerform-/Mehrdeutigkeitsfälle insgesamt. Holdout nicht aus Runtime-Katalog oder #39 ableiten; versioniert einfrieren, Reviewer unabhängig von Mapping. Keine Testdaten als Aliasquelle. Bei Fehlschlag nach Korrektur neuer unabhängiger Holdout; alten Ergebnisstand erhalten.
#### Messgrößen und Gates
- [ ] Erkennung: korrekt erkanntes generisches Konzept / relevante Eingaben >=95% je Geschäftsart und Sprache; unbekannte Eingaben nicht als falsches bekanntes Konzept erzwingen.
- [ ] Vorschlagsrelevanz: relevante generische Treffer / angezeigte Standardkatalogtreffer in vorab definierten typischen Suchanfragen >=95% je Geschäftsart; Suchpräfixe und Anzahl betrachteter Treffer vorab festlegen (bis zu 5); persönliche Historie separat. Null bekannte ausgeschlossene Spezialteile als Standardvorschlag.
- [ ] Einkaufszuordnung: korrekter belegter Bereich / eindeutig bewertbare erkannte relevante Eingaben >=95% je Geschäftsart; zusätzlich End-to-End korrekte Erkennung UND Bereich / alle eindeutig bewertbaren relevanten Eingaben >=90%. Unklare Fälle separat zählen, nicht still aus Nenner entfernen; erwartete zulässige Alternativen vorab festlegen.
- [ ] Räumliche Zusammengehörigkeit: korrekt gemeinsam bzw. getrennt dargestellte belegte Paare / alle bewertbaren Paare >=95% je Geschäftsart, 100% Kernkontraste #38. Je Liste physische Bereichsblöcke zählen: vermeidbare Rückkehr = Summe über belegte Bereiche max(0, Anzahl getrennter Blöcke minus 1). Neuer Stand insgesamt besser als Baseline, sofern Baseline Rückkehrfehler hat, sonst gleich null; keine Verschlechterung einzelner Listen ohne begründete Freigabe. Keine Behauptung über reale Gehstrecke ohne Filialdaten.
- [ ] Keine doppelten oder verlorenen Listeneinträge, freie Eingabe/History/Einheiten/manuelle Zuordnung/Offline/Sync und Migration regressionsgeprüft; CI grün, tatsächlicher Android-Einkaufsablauf menschlich geprüft.
- [ ] Rohdaten, Nenner, Fehler, Baselinevergleich und Einschränkungen veröffentlichen; keine Hochrechnung auf Gesamtpopulation. Alte Benchmarks unverändert, absichtliche Semantikänderungen separat dokumentiert. Maintainer entscheidet Freigabe; kein automatischer Merge.

### Metric definitions and denominators

For each store type and, where specified in #40, each language, let \(N\) be
the number of relevant test inputs, \(C\) the correctly recognized concepts,
\(E\) the number of relevant inputs with independently assessable placement,
\(A\) the correctly recognized inputs among those \(E\), and \(G\) the inputs
with both correct recognition and acceptable placement among those \(E\).
Let \(S\) be the number of displayed standard-catalog suggestions in the
predefined queries, \(S_r\) the relevant suggestions, \(P\) the assessable
pair relations, and \(P_c\) the correct relations.

$
q_{\mathrm{recognition}}=\frac{C}{N},\qquad
q_{\mathrm{suggestion}}=\frac{S_r}{S}
$

$
q_{\mathrm{placement}}=\frac{G}{A},\qquad
q_{\mathrm{end-to-end}}=\frac{G}{E},\qquad
q_{\mathrm{pair}}=\frac{P_c}{P}
$

The proposed gates are respectively 95%, 95%, 95%, 90% and 95%.
For audit agreement use independently matching decisions divided by all
reviewed decisions, with a proposed 95% gate per store type. For audit
coverage use audited baseline concepts divided by all baseline concepts
(100%); for implementation fidelity use correctly implemented approved
decisions divided by all approved decisions (100%). Report integer
numerators and denominators; zero denominators are not a pass. Report
ambiguous/unassessable cases and empty suggestion results separately;
do not silently discard misses. Compare the same frozen inputs at baseline
and candidate.

For each list, label the displayed item sequence with independently
established physical shopping zones (not the application's predicted
group labels). Let \(Z\) be the set of assessable zones and \(B_z\) the
number of maximal contiguous runs of zone \(z\) in that sequence.

$
R=\sum_{z\in Z}\max(0,B_z-1)
$

For example, baking → pasta → baking → chilled gives \(R=1\);
baking → baking → pasta → chilled gives \(R=0\). Evaluate each list
separately and sum across lists. Unknown placement must be reported;
do not claim a complete route score for an unassessable list. This is a
proxy for avoidable zone revisits, not distance, elapsed time or a
universal store route. The #40 baseline comparison gate applies.

All thresholds and sample sizes are proposed engineering gates, not
empirical population estimates. Maintainer approval is required before
audit or benchmark execution. Historical frozen fixtures remain unchanged.

## Goal

An item can be entered by name alone, immediately appears in a plausible
department, and has a useful suggested unit. Shopping remains offline and
registration-free. The same list can be arranged for different stores.
The user can correct any suggestion and shop without configuration.
The bundled catalog must be broadly populated before the first release.
K.E.K.S. is a general shopping list, not a food or recipe app. Food, household,
personal care, baby, pet, office/school supplies, basic DIY/garden supplies
and everyday non-food purchases are first-class catalog coverage. A grocery,
drugstore, hardware-store or mixed list uses the same item-entry workflow.
Store profiles can select relevant departments without requiring a second
catalog or blocking items from other departments.
The user never has to create a catalog record, select a category or choose
an initial unit in order to add an item. No catalog administration UI or
initial setup wizard is part of the ordinary shopping flow.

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

## Proposed data and UX

Maintain one comprehensive, compact bundled catalog of generic grocery
concepts with stable IDs, localized names/aliases, default department ID
and ordered unit hints. Aim for thousands of relevant concepts and
aliases covering everyday food, household, personal care, baby, pet and
non-food purchases rather than thousands of brand SKUs. The exact count
is secondary to independently measured useful coverage. Use one canonical
record per concept and reusable department/unit-profile IDs; keep the
read-only catalog separate from the user's mutable SQLite shopping lists.
Group related products by department, not by nutritional classification.
Do not enumerate brands or package SKUs. Author German and English labels;
allow independent aliases (e.g. Paprika/bell pepper, Paprikapulver/paprika
powder, Quark, Topfen). Preserve the literal user-entered name and existing
(list_uuid, name) identity. A catalog match is metadata, not a rename or
merge of rows.

Lookup: exact normalized name/alias first (trim, case normalization,
whitespace normalization); known specific variants before generic matching.
Avoid arbitrary substring matching. Support tested common inflections,
spelling variants and exact aliases without forcing autocomplete selection.
Unrecognized or ambiguous entries are immediately added as plain text in
Other, with no fabricated unit and no mandatory catalog creation or
correction dialogue. Correcting a unit or department, if desired, uses
the ordinary item edit and remembers the preference automatically. A correction takes priority over the
catalog; save explicit category overrides and last user-chosen unit locally,
scoped to the actual product/name and list where appropriate. Current history
already preserves quantity and unit (PR #11); reuse it rather than add a
second copy of the user's unit. Keep free-text units.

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

## Store order: start simple, then learn

Keep product category independent of store layout and of shopping-list
identity. A store profile is a named ordered sequence of department IDs,
not a duplicate shopping list. Start with one configurable generic profile,
for example produce → bakery → dry grains → baking → breakfast → preserved
→ seasoning → coffee/tea → snacks → household → hygiene → baby → pet
→ meat/fish → deli → dairy → frozen → drinks → non-food → other.
This is a convenience default, not an asserted store layout. Put unknowns
at the end without hiding them. Keep checkout separate from product
departments. Provide reorder by drag; preserve the relative order of
products within a group initially. Hide empty groups and keep purchased
items out of the remaining route. Do not reorder mid-trip.

A user can select a different profile for the same shopping list when
changing stores. Later allow copying/editing a profile by branch name;
a chain template is a starting point, not verified coordinates. No GPS,
indoor map, retailer API, paid service or traveling-salesman solver needed.
Do not claim an optimal physical path from category order alone.

### Learning from actual shopping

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

Completed on main (12 December 2026):
- [PR #11](https://github.com/DickHorner/KEKS/pull/11): quantity/unit editing and migration.
- [PR #18](https://github.com/DickHorner/KEKS/pull/18), [milestone #17](https://github.com/DickHorner/KEKS/issues/17): offline bilingual catalog, history-first suggestions, unit hints, automatic merchandise grouping and persistent corrections. Historical benchmark and CI evidence remain in the milestone; independent semantic review is still outstanding.
- [PR #24](https://github.com/DickHorner/KEKS/pull/24): local shopping sessions, outcomes and undo.

Active catalog work is now #35–#40, in the order and with the gates specified above. The previous catalog's benchmark success does not establish shopping relevance or physical placement quality. Retain the frozen fixtures and report intentional semantic changes separately. Continue measuring catalog bytes and ARM64 APK delta; the original provisional catalog budget was 1 MiB UTF-8. Preserve manual corrections, free entry, explicit amounts and history.

Remaining proposals, not implemented:
- Store/assortment profiles (#33), coordinated with Shopping-first; configurable ordering and profile persistence require their own acceptance tests.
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
