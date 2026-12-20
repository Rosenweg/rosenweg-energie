# Google Play: Store-Eintrag und Ausfüllhilfe für die Konsole

Stand 16.12.2026 (App 1.1.1 bzw. 1.2.0 mit den Heizstab-Meldungen, rosenweg_basis 0.19.0).
Paket `ch.rosenweg4303.energie`, Entwicklerkonto «Stefan Müller» (persönlich).

Was hier steht, trägt der Betreiber von Hand in die Play-Konsole ein. Berechtigungen,
Vordergrund-Dienst und der Text für «App-Zugriff» stehen in
[play-richtlinien.md](play-richtlinien.md); hier nur der Verweis darauf. Google ändert Formulare
und Regeln laufend: Fragen in der Konsole können anders heissen oder anders sortiert sein.

## Ablauf (einmal)

1. App in der Play-Konsole anlegen: Name «Rosenweg Energie», Standardsprache **Deutsch (Schweiz) –
   de-CH**, App (nicht Spiel), kostenlos.
2. Erstes AAB von Hand hochladen: Artefakt `rosenweg-energie-play` des Release-Laufs (entsteht nur
   beim Release einer **neuen** Version, also z. B. 1.2.0 nach dem Merge von #23). Bei «Play App
   Signing» den **Rosenweg-Schlüssel** als App-Signaturschlüssel hochladen (rosenweg-basis README,
   «Google Play»), nicht von Google erzeugen lassen.
3. Store-Eintrag, App-Inhalte und Datensicherheit nach den Abschnitten unten ausfüllen.
4. Geschlossener Test (siehe unten), danach Antrag auf Produktionszugriff.
5. Für spätere Releases lädt die CI mit `PLAY_DIENSTKONTO_JSON` selbst in die Spur `internal`
   (Dienstkonto in der Konsole für diese App freigeben).

## Store-Eintrag (Hauptinformationen)

| Feld | Datei / Wert |
|---|---|
| App-Name (≤ 30) | `fastlane/metadata/android/de-CH/title.txt` – «Rosenweg Energie» |
| Kurzbeschreibung (≤ 80) | `fastlane/metadata/android/de-CH/short_description.txt` |
| Vollständige Beschreibung (≤ 4000) | `fastlane/metadata/android/de-CH/full_description.txt` |
| App-Symbol 512×512 | `fastlane/metadata/android/de-CH/images/icon.png` |
| Feature-Grafik 1024×500 | `fastlane/metadata/android/de-CH/images/featureGraphic.png` |
| Telefon-Screenshots (5, 1080×1920) | `fastlane/metadata/android/de-CH/images/phoneScreenshots/` |
| Tablet 7" (2, 1200×1920) | `fastlane/metadata/android/de-CH/images/sevenInchScreenshots/` |
| Tablet 10" (2, 2560×1600) | `fastlane/metadata/android/de-CH/images/tenInchScreenshots/` |
| Video | keins |

Die Ordnerstruktur ist die von fastlane `supply`; ein späteres `fastlane supply --metadata_path
fastlane/metadata/android` (oder der Upload über die CI) kann sie unverändert übernehmen. Heute
wird von Hand kopiert.

Neu erzeugen:

```sh
RW_PLAY=1 flutter test test/bildschirmfoto_test.dart   # Bildschirmfotos (Attrappe, Roboto aus dem SDK)
sh fastlane/bilder.sh                                  # icon.png und featureGraphic.png
```

Die Bildschirmfotos zeigen die Vorführdaten aus `lib/attrappe.dart` (erfundene Zähler wie
«Wohnung EG links», keine echten Personen). Reihenfolge: 1 Strom, 2 eigener Zähler mit Verlauf,
3 Solaranlage, 4 Zähler vergleichen, 5 Start ohne Anmeldung. Nach dem Merge von #23 neu erzeugen,
damit die Heizstab-Anzeige auf der Zählerkarte zu sehen ist (die Texte nennen die Heizstab-Meldungen
schon).

## Store-Einstellungen

| Feld | Wert |
|---|---|
| App oder Spiel | App |
| Kategorie | **Haus & Wohnen** (House & Home); Ausweichkandidat «Tools» |
| Tags | z. B. Energie, Smart Home – nach Angebot in der Konsole |
| E-Mail-Adresse (Pflicht, öffentlich) | `<KONTAKT-E-MAIL – Betreiber ergänzt>` |
| Telefon (optional, öffentlich) | leer lassen oder `<TELEFON – Betreiber ergänzt>` |
| Website | https://www.rosenweg4303.ch/apps |
| Länder | Schweiz (die App nützt nur Bewohnern der Überbauung) |
| Preis | kostenlos, keine In-App-Käufe |

## App-Inhalte

### Datenschutzerklärung

URL: **https://www.rosenweg4303.ch/datenschutz.html** (Repo Rosenweg/Website, `datenschutz.html`,
Stand 10.12.2026). Sie gilt ausdrücklich für die Rosenweg-Apps (Konto, Geräte-Kennung, Push-Token,
FCM, Löschung per E-Mail), nennt aber nur den Messenger beim Namen.

**Offen:** einen Abschnitt zu Rosenweg Energie ergänzen – Messwerte der Stromzähler (Leistung,
Verbrauch je Tag, Zuordnung Zähler ↔ Person/Wohnung), wer sie sieht (eigene Zähler; Ausschuss und
Verwaltung die Zähler ihrer STWEG; Technik alle), Aufbewahrung, und dass die Solaranlage ohne
Anmeldung öffentlich ist.

### App-Zugriff

«Alle oder einige Funktionen sind eingeschränkt» → Anleitung: kein Prüfkonto, sondern die
Vorführung. Text (englisch) in [play-richtlinien.md](play-richtlinien.md), Abschnitt «Zugang für
die Prüfung». Kurz: Startseite ohne Anmeldung zeigt zuoberst die Karte «Ohne Konto ausprobieren»
mit «Vorführung ansehen»; die Vorführung zeigt alle Seiten mit erfundenen Daten, ohne Server.
Den Knopf gibt es nur im Play-Build (`ROSENWEG_PLAY`) – also im AAB, das die Prüfer bekommen.

### Anzeigen

**Nein**, die App enthält keine Werbung.

### Werbe-ID

**Nein** (kein Werbe-SDK, kein Firebase Analytics; nur Firebase Messaging). Vor dem Absenden im
AAB prüfen, dass `com.google.android.gms.permission.AD_ID` fehlt, z. B.
`bundletool dump manifest --bundle rosenweg-energie-…-play.aab | grep AD_ID` (leer = gut).

### Altersfreigabe (IARC-Fragebogen)

- Kategorie: **Alle anderen App-Typen** (keine Spiele, kein soziales Netzwerk, kein Browser).
- Gewalt, Angst, Sexualität, Nacktheit, Vulgärsprache, Drogen/Alkohol/Tabak, Glücksspiel,
  simuliertes Glücksspiel: jeweils **Nein**.
- Können Nutzer miteinander kommunizieren oder Inhalte teilen? **Nein** (nur Anzeige eigener
  Messwerte, kein Chat, keine Uploads).
- Teilt die App den Standort mit anderen Nutzern? **Nein** (die App nutzt keinen Standort).
- Digitale Käufe? **Nein**.
- Uneingeschränkter Internetzugang (Browser)? **Nein** (Links öffnen nur den Systembrowser für
  Rosenweg ZEV bzw. die Anmeldung).
- Erwartetes Ergebnis: niedrigste Stufe (PEGI 3 / USK 0 / IARC 3+).

### Zielgruppe und Inhalte

- Altersgruppe: **18 und älter** (Konten nur für Bewohner, Eigentümer, Verwaltung; keine
  Familien-Richtlinie nötig).
- Ist die App für Kinder ansprechend? **Nein**.

### Weitere Erklärungen

| Frage | Antwort |
|---|---|
| Nachrichten-App | Nein |
| Gesundheits-App | Nein |
| Finanzfunktionen | Keine (Kosten sind nur geschätzt, keine Zahlungen) |
| Behörden-App | Nein |
| COVID-19 | Nein |
| Vordergrund-Dienste | `specialUse` (eigene Verbindung, aus der Basis) – Text und Video siehe [play-richtlinien.md](play-richtlinien.md) |
| Berechtigungen | siehe Tabelle in [play-richtlinien.md](play-richtlinien.md); kein SMS, keine Anrufliste, kein Standort, kein `REQUEST_INSTALL_PACKAGES` im Play-Build |

## Datensicherheit (Formular «Data safety»)

Abgeleitet aus dem Code (App `lib/`, rosenweg_basis 0.19.0 `lib/src/push.dart`,
`lib/src/anmeldung/karten_sitzung.dart`, `lib/src/aktualisierung.dart`). «Erhoben» heisst bei
Google: verlässt das Gerät. Übermittlung an einen Auftragsverarbeiter (Google FCM) gilt nicht als
«Weitergabe».

### Allgemeine Fragen

| Frage | Antwort |
|---|---|
| Erhebt oder teilt die App erforderliche Nutzerdatentypen? | **Ja** |
| Werden alle erhobenen Daten bei der Übertragung verschlüsselt? | **Ja** – HTTPS zu `www.rosenweg4303.ch` und `pbx.rosenweg4303.ch`, MQTT über WebSocket mit TLS, FCM über TLS |
| Können Nutzer die Löschung ihrer Daten beantragen? | **Ja** – per E-Mail, siehe Datenschutzerklärung, Abschnitt «Konto und Daten löschen» |
| Konto in der App erstellen? | **Nein** – Konten vergibt die Siedlung; Anmeldung mit Rosenweg-Konto (authentik), Rosenweg-Karte oder QR-Code. Darum ist keine Löschanfrage-URL für App-Konten Pflicht; trotzdem die Datenschutz-URL angeben, falls die Konsole danach fragt |
| Unabhängige Sicherheitsprüfung (MASA) | Nein |

### Datentypen

| Kategorie → Typ | Erhoben | Geteilt | Optional | Zweck | Woher im Code |
|---|---|---|---|---|---|
| Personenbezogene Daten → **Name** | Ja | Nein | Nein (nur angemeldet) | App-Funktionen, Kontoverwaltung | Anmeldung; `/api/auth/me` – Name und Rechte der Person bestimmen, welche Zähler sie sieht |
| Personenbezogene Daten → **E-Mail-Adresse** | Ja | Nein | Nein (nur angemeldet) | Kontoverwaltung | Rosenweg-Konto (authentik) |
| Personenbezogene Daten → **Nutzer-IDs** | Ja | Nein | Nein (nur angemeldet) | App-Funktionen, Kontoverwaltung, Sicherheit | Benutzername, Sitzungs-ID, Kartennummer (UID) bzw. QR-Code bei der Anmeldung |
| Geräte- oder andere IDs | Ja | Nein | Nein | App-Funktionen, Analysen | zufällige Geräte-Kennung und Gerätename bei der Anmeldung (`karten_sitzung.dart`), FCM-Token (`POST /api/me/push-geraete`), gehashte Installations-Kennung mit App-Version an `pbx.rosenweg4303.ch/api/apps/stand` (Versionsstand fürs NOC, `aktualisierung.dart`) |

Nicht erhoben (alles **Nein**): Standort, Finanzdaten, Gesundheit, Nachrichten, Fotos/Videos
(die Kamera liest nur den QR-Code auf dem Gerät), Audio, Dateien, Kalender, Kontakte,
App-Aktivität, Web-Browsing, Absturzprotokolle und Diagnose (das Protokoll bleibt als Datei auf dem
Gerät), Werbe-ID.

**Verbrauchsdaten:** Die Messwerte der Stromzähler (Leistung, kWh, Kosten) misst der Zähler, nicht
das Handy; die App liest sie nur vom Server der Siedlung und speichert sie nicht dauerhaft. Nach
Googles Definition sind das keine vom Gerät erhobenen Daten, ein passender Typ fehlt ohnehin.
Darum nicht im Formular, aber in der Datenschutzerklärung (siehe «Offen» oben).

**Vorführung:** sendet nichts, meldet nichts beim System an (keine Push-Anmeldung, keine
Hintergrundabfrage).

## Geschlossener Test

Neue persönliche Entwicklerkonten brauchen vor dem Produktionszugriff einen geschlossenen Test mit
**mindestens 12 Testern**, die **14 Tage ununterbrochen** dabei sind (gilt je App; Stand der Regel
in der Konsole prüfen).

- Spur «Geschlossener Test», Tester über die Google-Gruppe **«Rosenweg-Tester»** (Gruppe als
  Testerliste eintragen, nicht einzelne Adressen).
- Den Opt-in-Link an die Gruppe senden; jede Person muss beitreten **und** die App aus Play
  installieren.
- Danach in der Konsole «Produktionszugriff beantragen» mit den Fragen zum Test (wer testete, was
  geändert wurde).

## Offen für den Betreiber

- [ ] App in der Konsole anlegen, Rosenweg-Schlüssel als App-Signaturschlüssel, erstes AAB von Hand
- [ ] Kontakt-E-Mail (und ggf. Telefon) eintragen
- [ ] Datenschutzerklärung um Rosenweg Energie (Zählerwerte) ergänzen (Repo Rosenweg/Website)
- [ ] AAB auf `AD_ID` prüfen (siehe «Werbe-ID»)
- [ ] Geschlossener Test mit «Rosenweg-Tester», 12 Personen, 14 Tage
- [ ] Nach Merge von #23 die Bildschirmfotos neu erzeugen (Heizstab sichtbar)
- [ ] `PLAY_DIENSTKONTO_JSON` für diese App freigeben (Uploads der CI ab dem zweiten Release)
