# Geteilte Testliste im Firebase-Emulator

Der erste Schritt in #21 verbindet FlutterFire mit einem lokalen Demo-Projekt.
Private Listen verwenden weiterhin SQLite. Das Emulator-Experiment startet
über `integration_test/shared_list_emulator_test.dart` und verwendet den
gleichen Firestore-Adapter in `lib/` wie die konfigurierbare Cloud-App.
Die Emulator-Konfiguration steht separat in
`integration_test/emulator_config.dart`. Der reguläre Einstieg bleibt ohne
explizite Cloud-Konfiguration lokal. Der Emulator liest keine Daten aus
der normalen `keks.db` und verwendet kein Cloud-Projekt.

Das Experiment speichert eine Testliste mit Eigentümer-ID und getrennten
Mitgliedschaftsdokumenten. Der Eintrag verwendet die vorhandenen Statusnamen
sowie eine positive oder fehlende Menge. Ein Client ändert gezielt ein Feld,
damit eine gleichzeitige Änderung an einem anderen Feld erhalten bleibt.
Die Regeln beschränken Lesen und Ändern auf den Eigentümer und bestehende
Mitglieder. Nur der Eigentümer vergibt und entzieht Mitgliedschaften.
Direkte Feld-Updates, Sichtbarkeit und Mitgliedschaft werden auf dem Server
geprüft. Ein bereits lokal gespeicherter Snapshot kann offline sichtbar bleiben,
bis der Client wieder Verbindung hat.

## Ausführen

Voraussetzungen sind die Flutter-Version aus der bestehenden CI, Java 21,
Node.js und für den Flutter-Test ein Android-Emulator. Die folgenden Befehle
laufen im Repository-Stamm. Das Projekt `demo-keks` und die loopback-Ports sind
für die Testumgebung fest vorgegeben.

```sh
npx --yes firebase-tools@15.38.1 emulators:exec \
  --project demo-keks --config firebase/firebase.json --only auth,firestore \
  'python3 -B tools/check_shared_list_rules.py'
```

Der Python-Test verwendet anonyme Auth-Identitäten für Eigentümer,
Mitbearbeiter und Außenstehende. Er prüft die Sicherheitsregeln auch bei
direktem Zugriff und kontrolliert den Eintrag nach Entzug des Zugriffs.

```sh
flutter pub get --enforce-lockfile
npx --yes firebase-tools@15.38.1 emulators:exec \
  --project demo-keks --config firebase/firebase.json --only auth,firestore \
  'flutter test --no-pub -d emulator-5554 integration_test/shared_list_emulator_test.dart'
```

Der Android-Test initialisiert die Standard-App für FlutterFire und verwendet
zwei benannte Firebase-Apps mit getrennten Authentifizierungen im Testprozess.
Die benannten Apps bleiben bis zum Ende der Testsuite gültig und werden
anschließend gelöscht. Der Test prüft Live-Updates, eine
ausstehende Änderung ohne Netzwerk, zusammengeführte Felder nach
Wiederverbindung und die Ablehnung eines während der Trennung erfassten
Schreibversuchs nach Entzug des Zugriffs. Der Test ersetzt keinen Durchlauf
mit Prozessneustart oder zwei physischen Geräten.

Mit einem per ADB verbundenen Android-Gerät kann der Test über
`adb reverse tcp:9099 tcp:9099` und `adb reverse tcp:8080 tcp:8080`
auf die lokalen Emulatoren zugreifen. Dann die Geräte-ID anpassen und
`--dart-define=KEKS_FIREBASE_HOST=127.0.0.1` zum Flutter-Befehl hinzufügen.

Die Regeln und der gemeinsame Adapter verwenden die bisherigen Pfade
`testLists` und `testInvites`. Die Trennung von Test- und Live-Daten
erfolgt durch unterschiedliche Projekte, nicht durch duplizierte
Sammlungen oder Regeln. Der Debug-Einstieg verwendet ausschließlich
das lokale Demo-Projekt; die Cloud-Einrichtung ist separat beschrieben
in [firestore-live-test.md](firestore-live-test.md).

## Teilen und Beitreten im Debug-Build

Die Entscheidung für K.E.K.S. ist eine zufällige Einmal-Einladung. Wer den
Link kennt, kann ihn mit einer anonymen Firebase-Testidentität einlösen.
Einladung und Mitgliedschaft werden in einer Transaktion verknüpft. Fremde
Konten können Einladungen nicht auflisten oder sich direkt als Mitglieder
eintragen. Der Eigentümer kann eine Einladung serverseitig löschen. Eine
verbrauchte Einladung gewährt nach dem Entfernen der Mitgliedschaft keinen
erneuten Zugriff.

Das Demo verwendet eine eigene SQLite-Datei. Beim ersten Teilen werden die
sichtbaren und abgehakten Artikel der ausgewählten Liste einschließlich
Menge, Einheit, Bemerkung und Warengruppe exportiert. Die lokale Kaufhistorie
bleibt lokal. Weitere Einladungen verwenden die bereits geteilte Liste.
Der Beitritt registriert einen Listenheader und wählt die Liste in der
üblichen Einkaufslistenansicht aus. Eigentümer und Mitbearbeiter verwenden
dort dieselben Artikel-, Mengen-, Notiz- und Warengruppen-Editoren.
Der Cloud-Einstieg verwendet dieselbe Oberfläche. Automatisches Öffnen
von Einladungslinks im Release-Manifest sowie verifizierte HTTPS-App-Links
sind noch nicht Teil dieses Schritts.

```sh
npx --yes firebase-tools@15.38.1 emulators:start \
  --project demo-keks --config firebase/firebase.json --only auth,firestore
flutter run --debug -d emulator-5554 -t integration_test/shared_list_demo.dart
```

Über das Teilen-Symbol im Kopf der App lässt sich die ausgewählte Liste im
Debug-Demo freigeben. Der QR-Code und der kopierbare Link enthalten dieselbe
Einladung. Auf dem zweiten Testgerät kann man sie einfügen oder über „Code
scannen“ öffnen. Zum Scannen ist der Kamerazugriff erforderlich. Der Scanner
`mobile_scanner` (BSD-3-Clause) und der QR-Renderer `pretty_qr_code` (MIT)
sind Laufzeitabhängigkeiten mit unveränderten Versionspins. Die Kamera
wird erst in der Scanner-Ansicht gestartet.

## Gemeinsame Artikeloperationen

`SharedListItems` verwendet dieselbe Artikelidentität wie der Einladungs-Export:
getrimmter, groß-/kleinschreibungssensitiver Name und deterministische
Base64-URL-Dokument-ID. Ein neuer Name wird mit Status visible zusammengeführt;
fehlende Mengen und Details werden als null bzw. leer gelesen. Wiederholtes
Hinzufügen reaktiviert den Eintrag, überschreibt jedoch keine Detailfelder.
Änderungen werden als Differenz des ursprünglichen und bearbeiteten Artikels
übertragen. Der Snapshot-Stream liefert auch Cache- und Pending-Write-Metadaten.

Die Konfliktregel für diesen Slice ist die zuletzt serverseitig angenommene
Änderung desselben Feldes. Unterschiedliche Felder bleiben unabhängig.
Entfernen entspricht dem vorhandenen Status hidden, nicht einem physischen
Löschen. Eine parallele Detailänderung allein macht einen ausgeblendeten
Artikel nicht erneut sichtbar. Nur Eigentümer und vorhandene Mitglieder
dürfen Artikel anlegen und bearbeiten; der Name bleibt unveränderlich.
Die vorhandene serverseitige Prüfung auf Zugriffsentzug gilt auch für neue
Artikel. Der Android-Integrationstest verwendet die echte Einladungs- und
Artikelimplementierung. Die REST-Regeltests versuchen direkten Fremdzugriff,
ungültige Artikel und unerlaubte Namensänderungen.

Die gemeinsame Ansicht benutzt ausschließlich diesen Snapshot-Stream.
Ein gewöhnliches Wiederhinzufügen auf Speicherebene ändert nur den
Status. Im Planer öffnet jede Eingabe den Detaildialog; erst Speichern
überträgt Status und bestätigte Details mit einem Dokument-Merge.
Beim Wiederhinzufügen eines bekannten Artikels werden nur vom Nutzer
veränderte Details übertragen. Abbrechen erzeugt keinen Write. `hidden`-Artikel können wie bisher aus
der Artikelhistorie reaktiviert werden.

## Dauerhafte lokale Listenreferenzen (Schema v7)

Die lokale Datenbank erhält eine separate Tabelle `shopping_shared_lists`
mit eindeutiger lokaler Listen-ID, eindeutiger Firestore-Listen-ID und der
Firebase-Identität, unter der die Freigabe bestätigt wurde. Die bestehenden
Listen-, Artikel-, Auswahl- und Einkaufshistorientabellen bleiben unverändert.
Eine Eigentümerliste behält ihre UUID und die ursprünglichen lokalen Daten;
ein Beitritt legt genau einen Listenheader ohne Artikelkopie an. Wiederholte
Registrierung liefert dieselbe lokale ID, eine andere Identität wird
abgewiesen. Die Auswahl lässt sich ohne Laden archivierter Artikel speichern.
Ein aktiver lokaler Einkauf verhindert die Registrierung als Eigentümerliste.

## Normale Listenansicht im Debug-Einstieg

`FirestoreSharedListAccess` verbindet die Metadaten in SQLite mit dem bestehenden
Firestore-Adapter. Bei der Auswahl einer registrierten Liste prüft der
Adapter die gespeicherte Firebase-Identität und öffnet genau einen
Snapshot-Stream. Die Listenansicht zeigt pendingWrites bzw. fromCache an;
ein fehlender Server-ACK blockiert weder weitere Bearbeitung noch die
Auswahl privater Listen. Ablehnungen werden angezeigt, abgelehnte
Artikel-Eingabe kann erneut versucht werden. Entfernen abgehakter
Artikel verwendet einzelne Statusänderungen; bei einer Teilablehnung
bleibt der tatsächlich bestätigte Snapshot maßgeblich. Ein Fehler des Streams
zeigt keine lokalen archivierten Artikel, sondern eine Fehlermeldung
mit Retry und verfügbarer Listenauswahl. Die SQLite-Methoden für aktive
Artikel und neue Einkäufe weisen verknüpfte IDs transaktional ab.
Die lokale abgeschlossene Einkaufshistorie bleibt lesbar. Ein neuer
Einkauf im separaten Einkaufsmodus ist für geteilte Listen noch nicht
implementiert; Abhaken und Entfernen funktionieren im normalen Planer.

Beim ersten Teilen prüft der Eigentümer-Client auf einen offenen lokalen
Einkauf, erstellt die entfernte Liste und liest sie zur Bestätigung
zurück. Ist die entfernte Liste bereits vorhanden, müssen Titel und
exportierte Artikel übereinstimmen, andernfalls wird die Übernahme
abgelehnt. Erst nach erfolgreicher lokaler Zuordnung und Auswahl wird
eine Einmal-Einladung erzeugt. Wenn die lokale Registrierung scheitert,
wird kein neuer Link ausgegeben; ein erneuter Versuch mit unverändertem
Export ist möglich. Unterschiedliche Snapshots werden nicht still
überschrieben; die manuelle Wiederherstellung eines abweichenden,
unterbrochenen Imports bleibt offen. Bei fehlgeschlagener Link-Erzeugung
nach erfolgreicher Zuordnung bleibt die Liste geteilt, erneutes Teilen
erzeugt eine weitere Einladung ohne Artikel-Export.

Die Widget-Tests verwenden einen steuerbaren Snapshot-Stream und
prüfen Listenwechsel, ausstehende Schreibbestätigung, veraltete
Detail-Snapshots, Zugriffsfehler und Wiederholung der Eingabe. Die
Android-Integration verbindet die echte SQLite-Registrierung mit
den beiden Firebase-Identitäten und den vorhandenen Konflikttests.
Sie prüft zusätzlich echte Artikelzeilen der normalen Listenansicht
nach einem Live-Update der zweiten Identität.
Die Demo verwendet beim Start eine vorhandene anonyme Firebase-Identität,
sofern das SDK sie wiederhergestellt hat. Ein tatsächlicher
Prozessneustart mit offline ausstehenden Writes muss noch geprüft werden.
Zugriffsentzug und Linkverwaltung benötigen noch eine Benutzeroberfläche.

Der reguläre Einstieg aktiviert Firestore nur bei expliziter
Android-Clientkonfiguration. Ohne Konfiguration bleibt der bisherige
lokale Betrieb erhalten. Keine echte Projektkonfiguration, kein
Regeldeployment und keine Veröffentlichung sind erfolgt.
