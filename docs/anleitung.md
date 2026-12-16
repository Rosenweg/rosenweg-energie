# Rosenweg Energie – Anleitung

Strom live, Verbrauch, Kosten und die Solaranlage – für dein Haus am Rosenweg.

## Installieren

Auf [www.rosenweg4303.ch/apps](https://www.rosenweg4303.ch/apps) die Datei für das
eigene Gerät laden. An den Rosenweg-Stationen ist die App schon da (Startmenü,
Bereich „Rosenweg“).

## Ohne Anmeldung

Die App zeigt sofort die **Solaranlage Rosenweg 9**: was sie gerade produziert,
was das Haus verbraucht und was ins Netz geht, dazu die Zahlen von heute. Oben
rechts „Anmelden“ für den eigenen Zähler.

## Anmelden

„Anmelden“, dann „Mit Rosenweg-Konto anmelden“, die Rosenweg-Karte an den Leser
halten oder den QR-Code mit dem Handy bestätigen. An den Stationen geht es ohne
Eingabe (Domänenanmeldung). Auf den geteilten Telefonen meldet die Karte am
Telefon an – in der App gibt es dann kein „Abmelden“.

## Bedienung

Drei Bereiche, am Handy unten, an der Station links:

- **Strom** – dein Zähler gross: Leistung jetzt, Verbrauch heute in kWh und
  geschätzten Franken, wie viel davon vom eigenen Dach kam. Darunter der
  Zähler der Gemeinschaft (z. B. Allgemeinstrom). Antippen öffnet den Zähler:
  Verlauf (Tag, Woche, Monat, Jahr), Prognose für Monat und Jahr, unter
  „Mehr“ die Phasen, alle Messwerte und der Export als CSV.
- **Solar** – die Solaranlage deines Hauses live (nur wenn du dort einen
  Zähler hast; sonst unter „Mehr“). Den Boiler regelt die SmartFox selbst, die
  App zeigt ihn nur.
- **Mehr** – Zähler vergleichen, CSV, Rechnungen (öffnet Rosenweg ZEV) und je
  nach Recht Zähler-Technik und Zähler verwalten.

**Kosten:** In Häusern mit ZEV rechnet die App mit dem ZEV-Tarif, sonst mit dem
Strompreis der Gemeinde (ElCom). Es sind Schätzungen – verbindlich ist die
Rechnung in Rosenweg ZEV.

**Warnungen:** „Dein Zähler ist offline“ und „Hoher Verbrauch“ stehen oben in
„Strom“ und kommen als Benachrichtigung (Handy etwa alle 15 Minuten, Computer
solange die App läuft). Die Technik bekommt ihre Meldungen weiterhin auch über
Telegram.

**Heizstab:** Gehört dir (oder deiner Gemeinschaft) der Heizstab-Zähler, zeigt
seine Karte den Stand jetzt („35 % · 1.1 kW“ oder „aus“). Schaltet die Regelung
ihn ein oder aus oder auf eine andere 5-%-Stufe, kommt eine Benachrichtigung
„Heizstab“ (keine Warnung; die neue ersetzt die vorige).

**Live:** „live“ heisst, die Werte kommen direkt (MQTT). Klappt das nicht,
fragt die App alle 10 Sekunden nach („alle 10 Sekunden abgefragt“). Nach unten
ziehen lädt sofort neu.

**Widget „Solar jetzt“** (Android, iOS): auf dem Startbildschirm lange
drücken → Widgets → Rosenweg Energie. Zeigt Produktion, Einspeisung bzw.
Bezug und Eigenverbrauch, ohne Anmeldung. Android lädt höchstens alle 30
Minuten neu, „↻“ sofort.

### Wer was sieht

| Wer | sieht | Farbe |
|---|---|---|
| ohne Anmeldung | die Solaranlage | rot |
| Bewohner, Eigentümer | eigene Zähler und die der Gemeinschaft | rot |
| Eigentümer Haus 9 | dazu Zähler-Technik (Status aller Zähler) | rot |
| Ausschuss, Verwaltung mit Energie-Monitor | alle Zähler der eigenen STWEG | blau |
| Technik, Präsident, Recht Energie-Konfiguration | alles, Zähler verwalten | grün |

**Geteilte Telefone:** Ohne Karte nur die Solaranlage; mit Karte deine Zähler.
Zähler verwalten und Zähler-Technik gibt es dort nicht, Benachrichtigungen auch
nicht.

## Aktualisieren

Die App meldet neue Fassungen selbst („Neue Fassung verfügbar“). Auf den
Stationen und mit Rosenweg Gerät aktualisiert die Technik, dort kommt kein
Hinweis.
