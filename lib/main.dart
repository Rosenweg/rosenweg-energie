// SPDX-License-Identifier: GPL-3.0-or-later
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
void main() {
  final a = attrappe ? Attrappe(rolle: attrappeRolle) : null;
  rosenwegStarten(
    appAngaben,
    (sitzung) => Haupt(
      sitzung: sitzung,
      echtzeit: a?.echtzeit(),
      hintergrund: a != null ? null : () => HintergrundAbfrage.anmelden(appAngaben, hintergrund),
    ),
    ohneAnmeldung: (sitzung) => OhneAnmeldung(sitzung: sitzung),
    sitzung: a != null ? RosenwegSitzung(appAngaben, transport: a) : null,
  );
}
