// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/widgets.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import 'abfrage.dart';
import 'app.dart';
import 'attrappe.dart';
import 'seiten/haupt.dart';
import 'seiten/ohne_anmeldung.dart';

/// Abfrage im Hintergrund (Android WorkManager, iOS BGAppRefreshTask): eigener
/// Isolate, meldet still mit der bestehenden Anmeldung an, nie auf geteilten
/// Telefonen.
@pragma('vm:entry-point')
void hintergrund() => HintergrundAbfrage.ausfuehren(appAngaben, energieAbfrage);

/// rosenwegStarten (rosenweg_basis): Logdatei, Fehlerfang, Anmeldung
/// (Anmeldeschirm mit Karte, QR, Konto; an Stationen still per Kerberos;
/// auf geteilten Telefonen ueber Rosenweg Geraet) und der Updater.
///
/// Ohne Anmeldung zeigt die App die Solaranlage ([OhneAnmeldung], Entscheid
/// E3); angemeldet [Haupt].
///
/// push: Meldungen ueber FCM, sonst eigene Verbindung (rosenweg_basis
/// docs/push.md). Jede Meldung stoesst die Abfrage sofort an (Zaehler offline,
/// hoher Verbrauch); bei offener App laedt die Ansicht neu ([neueDaten]).
///
/// vorfuehrung: im Play-Build zeigt [OhneAnmeldung] unter „Anmelden“ auch
/// „Vorführung ansehen“ (eigener Teil ohne Anmeldung, darum baut die App den
/// Knopf selbst ein): die Attrappe mit erfundenen Zaehlern und Live-Werten,
/// kein Server. RW_ATTRAPPE=1 (RW_ROLLE fuer die Rolle) startet gleich die
/// Vorfuehrung.
void main() {
  Attrappe? attrappe; // die der laufenden Vorfuehrung (Live-Werte)
  Widget haupt(RosenwegSitzung sitzung) => Haupt(
    sitzung: sitzung,
    echtzeit: vorfuehrungLaeuft ? attrappe?.echtzeit() : null,
    // Vorfuehrung: nichts beim System anmelden, keine Benachrichtigungen
    hintergrund: vorfuehrungLaeuft ? null : () => HintergrundAbfrage.anmelden(appAngaben, hintergrund),
  );
  final vorfuehrung = RosenwegVorfuehrung(
    transport: () => attrappe = Attrappe(rolle: attrappeRolle),
    text: 'erfundene Zähler und Verbräuche',
  );
  rosenwegStarten(
    appAngaben,
    haupt,
    ohneAnmeldung: (sitzung) => OhneAnmeldung(sitzung: sitzung, vorfuehrung: vorfuehrung.zeigen ? vorfuehrung : null, inhalt: haupt),
    push: RosenwegPush(beiNachricht: (_) => neueDaten.value++),
    vorfuehrung: vorfuehrung,
  );
}
