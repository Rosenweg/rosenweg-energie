<p align="center"><img src="assets/logo/rosenweg-energie-512.png" width="96" alt="Logo"></p>
<h1 align="center">Rosenweg Energie</h1>
<p align="center">Strom live, Verbrauch, Kosten und die Solaranlage – für dein Haus am Rosenweg.</p>
<p align="center"><a href="docs/anleitung.md">Anleitung</a> · <a href="https://www.rosenweg4303.ch/apps">Herunterladen</a></p>

Angelegt mit `werkzeug/neue-app.sh` aus der App-Vorlage von
[rosenweg-basis](https://github.com/Rosenweg/rosenweg-basis). Anmeldung, API,
Gerüst, Updater und Logo kommen aus der Basis; hier steht nur, was diese App
eigen macht.

## Läuft auf

| Plattform | Datei | Grenzen |
|---|---|---|
| Linux (Debian 13, Stationen und eigene Rechner) | `rosenweg-energie_<version>_amd64.deb` | Stationen bekommen das Paket vom PXE-Server (os-stationen), dort ist der Updater aus |
| Android 8 und neuer | `rosenweg-energie-<version>.apk` (Rosenweg-Schlüssel) | auf geteilten Telefonen meldet Rosenweg Gerät an und ab |
| Windows 10/11 | `Rosenweg-Energie-<version>-Setup.exe` | unsigniert, solange kein Code-Signing-Zertifikat da ist (SmartScreen fragt einmal) |
| macOS 11 und neuer | `Rosenweg-Energie-<version>.dmg` | ohne Apple Developer ID ad hoc signiert (Gatekeeper fragt beim ersten Start) |
| iOS/iPadOS | – | baut in CI ohne Signatur, verteilt wird erst mit dem Apple Developer Program |

Herunterladen: [www.rosenweg4303.ch/apps](https://www.rosenweg4303.ch/apps).

## Bedienung

Siehe [docs/anleitung.md](docs/anleitung.md). Kurz: „Strom“ (eigene Zähler wie
„Mein Zähler“), „Solar“ (Anlage des eigenen Hauses), „Mehr“ (Vergleich, CSV,
Zähler-Technik, Zähler verwalten). Ohne Anmeldung die Solaranlage. Widget
„Solar jetzt“ für Android und iOS.

## Daten

Website `docs/energie-api.md`, Abschnitt 8 (Rosenweg/Website#202):

| Was | Woher |
|---|---|
| Startschirm | `GET /api/energy/uebersicht?mit=regelung` (Zähler mit Live-Wert, heute, Anlagen, Warnungen, Heizstab-Regelung, Tarife, Rechte) |
| Live | MQTT `energy/<haus>/<bereich>` und `energy/<anlage>/solar/*` über `RosenwegMqtt` der Basis (Zugang `POST /api/mqtt/token`, beim Abmelden `DELETE`); Rückfall HTTP alle 10 s. Allgemein-Zähler nur per HTTP (auf MQTT ohne Abzug der Unterzähler) |
| Verlauf, CSV | `GET /api/energy/reihe/:id` (Tag: Leistung 5 min, sonst kWh je Tag) |
| Prognose, Messwerte, Vergleich | `/projection/:id`, `/live/:id`, `/compare` |
| Solaranlage | `GET /api/energy/anlagen` (offen), deren `live`-Pfad (`solar-live`) |
| Kosten | `GET /api/energy/tarif?haus=` – ZEV-Tarif oder ElCom |
| Warnungen | `GET /api/energy/warnungen?mit=regelung` (Abfrage im Hintergrund, `lib/abfrage.dart`; `art: regelung` = Heizstab-Meldung, Neues an `seit`, nicht in der Warnleiste) |
| Zähler-Technik | `GET /api/zaehler-technik` |
| Zähler verwalten | `/api/energy/meters`, `/tariffs` lesen; `/api/energie-admin/*` schreiben |

Rechte: `user.permissions` aus `/api/auth/me` mit den abgeleiteten Schlüsseln
`energie-stweg` (blau) und `zaehler-technik`; Grün über `energie-config`
(`farbRechteTechnik`, Basis #40). Nicht übernommen: `zaehler.html`, Recht
`zähler`, `/api/zähler/daten`.

## Entwickeln

```sh
# rosenweg-basis daneben auschecken, dann lokal gegen sie bauen:
printf 'dependency_overrides:\n  rosenweg_basis:\n    path: ../rosenweg-basis\n' > pubspec_overrides.yaml
flutter pub get
flutter run -d macos                       # oder linux, windows, ein Handy
flutter run -d macos --dart-define=RW_ATTRAPPE=1   # ohne Server, mit Vorführdaten (lib/attrappe.dart)
flutter analyze && flutter test
RW_FOTO=$HOME/Downloads flutter test test/bildschirmfoto_test.dart   # Bildschirmfotos
RW_PLAY=1 flutter test test/bildschirmfoto_test.dart && sh fastlane/bilder.sh   # Bilder für Google Play
```

Vor dem Commit `pubspec_overrides.yaml` entfernen und `flutter pub get` laufen lassen –
`pubspec.lock` darf nicht auf `../rosenweg-basis` zeigen (die CI bricht sonst ab).

| Ordner | Inhalt |
|---|---|
| `lib/app.dart` | `RosenwegApp`: Kennung `ch.rosenweg4303.energie`, Name, Logo |
| `lib/seiten/` | die Seiten der App (`RosenwegGeruest`: Handy unten, Desktop links) |
| `lib/attrappe.dart` | Vorführdaten statt der API (Tests, Bildschirmfotos); `--dart-define=RW_ROLLE=verwaltung` bzw. `technik` |
| `lib/live.dart`, `lib/zustand.dart` | Live-Werte (MQTT, HTTP-Rückfall), Übersicht |
| `android/…/SolarWidget.kt`, `ios/SolarWidget/` | Widget „Solar jetzt“ (fragt die offene API selbst ab) |
| `assets/logo/` | Logo aus dem Baukasten der Basis: `sh assets/logo/erzeugen.sh ../rosenweg-basis` |
| `linux/paket/` | Debian-Paket (`bauen.sh`, im Bau-Container `im-container.sh`), `paket.conf` = Vorlage für os-stationen |
| `macos/installer/` | DMG (`bauen.sh`) |
| `windows/installer/` | Inno-Setup-Installer |
| `fastlane/metadata/android/de-CH/` | Google-Play-Eintrag (Texte, Symbol, Feature-Grafik, Bildschirmfotos); Ausfüllhilfe `docs/play-store.md` |
| `.github/workflows/` | `app.yml` (Bau, Release) und `apps.yml` (an /apps) – die Arbeit macht rosenweg-basis |

## Veröffentlichen

1. Version in `pubspec.yaml` erhöhen (`version: x.y.z+n`, Baunummer immer mit).
2. Pull Request, CI grün (Linux und Android), Merge auf main.
3. Die CI baut alle fünf Plattformen, legt das Release `vx.y.z` an und schickt
   APK, `.deb`, DMG und Installer an `/apps`. Ohne neue Version passiert nach dem
   Merge nur die CI.
4. Stationen: `linux/paket/paket.conf` in os-stationen (`pakete/rosenweg-energie/`)
   mit Version und Prüfsumme nachführen.

## Lizenz

GPL-3.0-or-later, siehe [LICENSE](LICENSE). Logo-Zeichen: siehe rosenweg-basis
`werkzeug/logo/zeichen/LIZENZEN.md`.
