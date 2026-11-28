// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import 'daten.dart';
import 'energie_api.dart';
import 'live.dart';

/// Was die angemeldete App braucht: die Uebersicht (eine Abfrage) und die
/// Live-Werte dazu. Eine MQTT-Verbindung fuer alle Seiten.
///
/// Abmelden widerruft den MQTT-Zugang (Website L6), solange die Anmeldung
/// noch gilt ([RosenwegSitzung.vorAbmelden]). Geteilte Telefone: niemand
/// angemeldet → nur die Solaranlage (Entscheid E7).
class EnergieZustand extends ChangeNotifier {
  EnergieZustand(this.sitzung, {EchtzeitQuelle? echtzeit, MqttZugang? zugang}) : api = EnergieApi(sitzung.api) {
    final z = zugang ?? (echtzeit == null ? MqttZugang.ueberApi(sitzung.api) : null);
    _zugang = z;
    final e = echtzeit ?? RosenwegMqtt(z!, kennungVorsilbe: 'rwenergie');
    live = EnergieLive(api: api, echtzeit: e, zaehlerNeu: () async => (await api.uebersicht()).zaehler);
    _austragen = sitzung.vorAbmelden(() async {
      await e.schliessen();
      await _zugang?.widerrufen();
    });
  }

  final RosenwegSitzung sitzung;
  final EnergieApi api;
  late final EnergieLive live;
  MqttZugang? _zugang;
  late final void Function() _austragen;

  Uebersicht? uebersicht;
  Object? fehler;

  /// Geteiltes Telefon ohne Person: nur die offenen Daten.
  bool niemand = false;

  /// Offene Anlagen, wenn niemand angemeldet ist.
  List<Anlage> offeneAnlagen = const [];
  bool laedt = false;

  bool get geladen => uebersicht != null || niemand;

  Future<void> laden() async {
    if (laedt) return;
    laedt = true;
    notifyListeners();
    try {
      final u = await api.uebersicht();
      uebersicht = u;
      fehler = null;
      niemand = false;
      live.zaehlerSetzen(u.zaehler);
      live.anlagenSetzen(u.anlagen);
    } on NichtAngemeldet catch (e) {
      if (sitzung.geteiltesTelefon) {
        niemand = true;
        fehler = null;
        await _offenLaden();
      } else {
        fehler = e;
      }
    } catch (e) {
      fehler = e;
    } finally {
      laedt = false;
      notifyListeners();
    }
  }

  Future<void> _offenLaden() async {
    try {
      offeneAnlagen = await api.anlagen();
      live.anlagenSetzen(offeneAnlagen);
    } catch (e) {
      Protokoll.schreiben('Energie: Anlagen', e);
    }
  }

  /// Neu laden und Live-Werte anstossen (BeimOeffnen, Ziehen).
  Future<void> auffrischen() async {
    await laden();
    await live.auffrischen();
  }

  @override
  void dispose() {
    _austragen();
    live.echtzeit?.schliessen();
    live.dispose();
    super.dispose();
  }
}
