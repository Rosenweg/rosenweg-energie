// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

/// Angaben der App fuer rosenweg_basis.
///
/// kennung = applicationId (Android) = Bundle-ID (iOS/macOS) = GTK-ID (Linux)
/// = Schema des Ruecksprungs (ch.rosenweg4303.energie:/anmeldung, in Authentik
/// bei rosenweg-apps eintragen) = Paket im App-Katalog (/apps, Updater).
const appAngaben = RosenwegApp(
  kennung: 'ch.rosenweg4303.energie',
  name: 'Rosenweg Energie',
  ordner: 'rosenweg-energie',
  beschreibung: 'Strom live, Verbrauch, Kosten und die Solaranlage – für dein Haus am Rosenweg.',
  quelle: 'https://github.com/Rosenweg/rosenweg-energie',
  logo: AssetImage('assets/logo/rosenweg-energie-512.png'),
  // Farbe des Anmeldeschirms wie der Logo-Grund (assets/logo/erzeugen.sh GRUPPE);
  // neue-app.sh setzt sie aus werkzeug/logo/flutter-apps.txt
  gruppe: RosenwegGruppe.bewohner,
  // Farbe nach freigeschalteter Funktion (docs/gruppenfarbe.md der Basis,
  // Entscheid E9): blau mit STWEG-Sicht (Ausschuss/Verwaltung mit
  // energie-monitor; Schluessel energie-stweg der API, nicht das automatische
  // energie-monitor jeder Person mit Zaehler), gruen schon mit energie-config
  // lesen (Technikfelder) sowie Technik/Praesident. Eigentuemer Haus 9 mit
  // Zaehler-Technik bleiben rot.
  farbGruppen: {RosenwegGruppe.verwaltung, RosenwegGruppe.technik},
  farbRechte: {'energie-stweg'},
  farbRechteTechnik: {'energie-config'},
);

/// Zaehlt Meldungen (FCM oder eigene Verbindung), solange die App offen ist:
/// die Ansicht laedt dann neu (main.dart `RosenwegPush(beiNachricht: ...)`).
/// Die Vorfuehrung (`--dart-define=RW_ATTRAPPE=1` oder „Vorführung ansehen“
/// im Play-Build) steht in main.dart (`RosenwegVorfuehrung`).
final neueDaten = ValueNotifier<int>(0);

/// Laeuft gerade die Vorfuehrung (Play-Build „Vorführung ansehen“ oder
/// RW_ATTRAPPE=1)? Dann nichts Echtes: nichts beim System an- oder abmelden,
/// keine Erinnerungen planen, Einstellungen nur im Speicher.
bool get vorfuehrungLaeuft => rosenwegAttrappeSchalter || RosenwegVorfuehrung.laeuft.value;
