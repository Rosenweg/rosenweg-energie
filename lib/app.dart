// SPDX-License-Identifier: GPL-3.0-or-later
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

/// --dart-define=RW_ATTRAPPE=1: ohne Anmeldung und ohne Server, mit
/// erfundenen Vorfuehrdaten (Entwicklung, Bildschirmfotos, Tests).
const attrappe = bool.fromEnvironment('RW_ATTRAPPE');
