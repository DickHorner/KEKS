# Cloud Firestore: Vorbereitung und Live-Test (#21)

Stand: vorbereitete Anbindung, kein echtes Projekt eingerichtet.
Die Abnahme erfolgt in [#21](https://github.com/DickHorner/KEKS/issues/21).
Diese Anleitung gilt für den **kontrollierten Test** mit zwei Geräten,
nicht als Freigabe für eine öffentliche Sync-Alpha.

## 1. Projekt durch den Maintainer einrichten

1. [Firebase Console](https://console.firebase.google.com/) mit dem
   eigenen Google-Konto öffnen und ein neues Projekt ausschließlich
   für KEKS erstellen. Google Analytics ist nicht erforderlich.
   Für den Test zunächst den kostenlosen Spark-Tarif verwenden; kein
   Billing-Konto und keine zusätzlichen Dienste aktivieren.
2. Databases & Storage > Firestore: **Standard Edition**,
   Datenbank `(default)`, Produktionsmodus (anfangs alles verweigern).
   Einen EU-Standort auswählen, z. B. `europe-west10` (Berlin) sofern
   verfügbar, andernfalls `europe-west3` (Frankfurt). Die Standortwahl
   vor dem Erstellen prüfen: sie lässt sich für eine bestehende Datenbank
   nicht nachträglich ändern.
3. Security > Authentication > Sign-in method: nur **Anonymous**
   aktivieren. Kein E-Mail-/Passwort-Login, Google-Login oder
   automatisches Löschen anonymer Konten einrichten.
4. In den Projekteinstellungen eine Android-App registrieren.
   Paketname exakt **com.github.dickhorner.keks**. Die Datei
   `google-services.json` herunterladen. Sie enthält die öffentliche
   Android-Clientkonfiguration. Keine Service-Account-Schlüssel,
   OAuth-Client-Secrets, Google-Passwörter oder Signierschlüssel teilen.
   In Google Cloud prüfen, dass der zugehörige API-Key nur die
   benötigten Firebase-APIs zulässt, keine fremden kostenpflichtigen APIs.
5. Die geprüfte `firebase/firestore.rules` aus dem gemergten
   Repository im Rules-Tab der richtigen Datenbank veröffentlichen.
   Niemals offene Testregeln verwenden. Die Test- und Cloud-Pfade
   heißen aus historischen Gründen beide `testLists` und
   `testInvites`; die Trennung erfolgt durch die Projekt-ID.
   Keine Sammlungen oder Beispieldokumente manuell anlegen.

Offizielle Grundlagen:
[Firestore Standard](https://firebase.google.com/docs/firestore/quickstart),
[Standorte](https://firebase.google.com/docs/firestore/locations),
[anonyme Anmeldung](https://firebase.google.com/docs/auth/flutter/anonymous-auth),
[API-Schlüssel](https://firebase.google.com/docs/projects/api-keys),
[Sicherheitsregeln](https://firebase.google.com/docs/firestore/security/get-started),
[Kontingente](https://firebase.google.com/docs/firestore/pricing).

Alternativ zum Rules-Tab kann der Maintainer mit einem authentifizierten
Firebase CLI aus dem Repository die vorhandenen Regeln gezielt ausrollen.
Projekt-ID vor dem Deploy prüfen; niemals implizit das Standardprojekt
verwenden oder `firebase init` über die bestehenden Regeln laufen lassen.

```sh
npx --yes firebase-tools@15.38.1 login
npx --yes firebase-tools@15.38.1 deploy --only firestore:rules \
  --project <EXAKTE-PROJEKT-ID> --config firebase/firebase.json
```

## 2. Android-Build

Die Cloud-App nutzt dieselben Firestore-Adapter und dieselbe
QR-/Einladungsoberfläche wie der Emulator. Sie initialisiert Firebase
mit expliziten `FirebaseOptions` aus der Android-Clientkonfiguration.
Kein Google-Services-Gradle-Plugin, keine zweite Datenbank, kein eigener
Sync-Server. Die bestehenden App- und SQLite-IDs bleiben unverändert.

Der Build-Parameter `KEKS_FIREBASE_CONFIG` enthält den vollständigen
Inhalt von `google-services.json`. Ohne Parameter bleibt KEKS lokal;
eine nichtleere ungültige Konfiguration wird zurückgewiesen.
Nur der passende Android-Client wird übernommen. Das Demo-Projekt
wird abgelehnt. Keine Emulator-Adresse im Cloud-Einstieg.

Lokaler Build mit dem gepinnten SDK (Bash, Datei außerhalb des Repos):

```sh
flutter pub get --enforce-lockfile
flutter build apk --release --target-platform=android-arm64 \
  --dart-define="KEKS_FIREBASE_CONFIG=$(cat /pfad/google-services.json)"
```

Der resultierende lokale Release-Testbuild besitzt noch nicht die
dauerhafte Alpha-Signatur. Nicht als Update über eine bestehende
signierte Alpha installieren; Deinstallation würde lokale Daten
gefährden.

Für ein Update der vorhandenen Alpha in GitHub **Settings > Secrets and
variables > Actions** das Repository-Secret `KEKS_FIREBASE_CONFIG` mit dem
vollständigen Inhalt der heruntergeladenen JSON-Datei anlegen. Unter
**Actions > Flutter > Run workflow** den Branch `main` wählen,
`cloud_test` aktivieren und `release_notes` leer lassen. Der Workflow
prüft die Konfiguration mit dem vorhandenen Dart-Parser, baut ARM64,
signiert mit dem bestehenden Alpha-Schlüssel und legt die APK im
Artifact `keks-cloud-test-signed` ab. Dort herunterladen, entpacken und
`keks-arm64.apk` als Update auf beiden Geräten installieren. Kein
GitHub-Release und kein Obtainium-Update durch diesen Testlauf.
Das Artifact ist sieben Tage verfügbar; bei einem öffentlichen Repository
ist es keine Zugangsbeschränkung. Nur die öffentliche Android-Clientdatei
verwenden. Andere manuelle Builds und normale Alpha-Releases bleiben lokal-only.

## 3. Abnahme vor öffentlicher Sync-Alpha

Nur nicht-sensitive Testlisten verwenden. Die Geräte behalten ihre
jeweils eigene anonyme Identität; App-Daten nicht löschen und
Projektkonfiguration nach dem ersten Teilen nicht wechseln.
Ein unkonfigurierter Build darf nicht über eine Cloud-Testinstallation
mit gebundenen Listen installiert werden.

- [ ] Eigentümer hat eine private Liste mit Menge, Einheit, Notiz,
  manueller Warengruppe und leerer Menge; weitere private Liste bleibt lokal.
- [ ] Teilen und Beitreten per QR/Einladungseinfügung; dieselben sichtbaren
  Artikel und Details erscheinen auf beiden Geräten, keine Duplikate.
- [ ] Gegenseitig hinzufügen, bearbeiten, abhaken, wieder öffnen, entfernen.
- [ ] Flugmodus, App-Prozess beenden und erneut öffnen: ausstehende Änderung
  bleibt; zweite Person ändert ein anderes Feld; nach Wiederverbindung
  bleiben beide Änderungen erhalten.
- [ ] Entfernen gegen Detailbearbeitung und gleiches Feld: dokumentierte
  Konfliktregel prüfen. Offline-Writes nach Zugriffsentzug müssen bei
  Wiederverbindung abgelehnt werden; Fehler sichtbar, kein Archiv-Fallback.
- [ ] Einladungen deaktivieren, verbrauchte Einladung nicht erneut einlösen,
  Mitglied entfernen; Fremdzugriff verweigert. Owner-UI und automatisierte
  Restart-Abnahme sind noch separate Implementierungsschritte.
- [ ] Persistente Listenreferenzen und private Daten nach Neustart/Update
  prüfen. Profile und manuelle Einkaufsbereiche bleiben gerätelokal.

Die erste echte Freigabe braucht weiterhin Zugriffskontroll-UI,
Neustart-/Offline-Nachweis und den Zwei-Geräte-Test mit dem signierten
konfigurierten Build. Die normale Einkaufsansicht unterstützt geteilte
Listen; der separate lokale Einkaufsmodus noch nicht. QR und Einfügen
sind vorbereitet, automatische Android-Linköffnung im Release und
verifizierte HTTPS-App-Links stehen aus. Keine Kontowiederherstellung
oder geräteübergreifende Privatlisten-Backups im v1-Scope.
