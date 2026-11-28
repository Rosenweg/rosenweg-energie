// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import 'daten.dart';
import 'energie_api.dart';

/// Live-Werte fuer die Seiten: per MQTT aus der Basis ([RosenwegMqtt]),
/// mit HTTP als Rueckfall (Entscheid E1 c).
///
/// * Zaehler: `energy/<haus>/<bereich>` (JSON mit `power_w`). Allgemein-
///   Zaehler kommen nur per HTTP: auf MQTT stehen sie roh, ohne Abzug der
///   Unterzaehler (z. B. Heizstab).
/// * Solaranlage: `<anlage.mqtt>/{production_w, grid_w, source, ts}`; die
///   Aufteilung (Wohnungen, Boiler, Ueberschuss) und „heute“ kommen jede
///   Minute per HTTP.
/// * Ohne MQTT (ohne Anmeldung, Broker lehnt ab, getrennt): alle 10 s per
///   HTTP – wie die Web-Seiten.
class EnergieLive extends ChangeNotifier {
  EnergieLive({required this.api, this.echtzeit, this.zaehlerNeu, this.abfrageAlle = const Duration(seconds: 10)}) {
    final e = echtzeit;
    if (e != null) {
      _zustand = () => _zustandGeaendert(e.zustand.value);
      e.zustand.addListener(_zustand!);
    }
    _uhr = Timer.periodic(abfrageAlle, (_) => _abfragen());
  }

  final EnergieApi api;

  /// null = ohne Anmeldung, nur HTTP.
  final EchtzeitQuelle? echtzeit;

  /// Liefert die Zaehler neu (HTTP-Rueckfall, Allgemein-Zaehler); null = keine.
  final Future<List<Zaehler>> Function()? zaehlerNeu;
  final Duration abfrageAlle;

  Timer? _uhr;
  VoidCallback? _zustand;
  final _abos = <String, StreamSubscription<MqttNachricht>>{};
  final _zaehler = <String, Zaehler>{};
  final _anlagen = <String, Anlage>{};
  final _solar = <String, SolarLage>{};
  final _solarFehler = <String, Object>{};
  DateTime? _solarHttp;
  bool _zu = false;

  /// Kommen die Werte gerade per MQTT?
  bool get perMqtt => echtzeit?.zustand.value.stand == EchtzeitStand.live;

  Zaehler? zaehler(String id) => _zaehler[id];
  SolarLage? solar(String anlage) => _solar[anlage];
  Object? solarFehler(String anlage) => _solarFehler[anlage];

  /// Diese Zaehler live halten (aus der Uebersicht).
  void zaehlerSetzen(List<Zaehler> liste) {
    final neu = {for (final z in liste) z.id: z};
    for (final id in _zaehler.keys.toList()) {
      if (!neu.containsKey(id)) {
        _zaehler.remove(id);
        _abbestellen('z:$id');
      }
    }
    for (final z in liste) {
      final alt = _zaehler[z.id];
      // juengerer Live-Wert gewinnt (MQTT kann schneller sein als die Uebersicht)
      _zaehler[z.id] = alt?.stand != null && z.stand != null && alt!.stand!.isAfter(z.stand!) ? alt.mitHeute(z) : z;
      final t = z.mqtt;
      if (t != null && z.kategorie != Kategorie.allgemein) _bestellen('z:${z.id}', t, (n) => _zaehlerWert(z.id, n));
    }
    notifyListeners();
  }

  /// Diese Solaranlagen live halten.
  void anlagenSetzen(List<Anlage> liste) {
    for (final a in liste) {
      _anlagen[a.id] = a;
      final t = a.mqtt;
      if (t != null) _bestellen('a:${a.id}', '$t/#', (n) => _solarWert(a.id, n));
    }
    _solarHttp = null;
    unawaited(_solarAbfragen());
  }

  void _bestellen(String schluessel, String thema, void Function(MqttNachricht) wert) {
    final e = echtzeit;
    if (e == null || _abos.containsKey(schluessel)) return;
    _abos[schluessel] = e.abonnieren(thema).listen(wert);
  }

  void _abbestellen(String schluessel) => _abos.remove(schluessel)?.cancel();

  void _zaehlerWert(String id, MqttNachricht n) {
    final z = _zaehler[id];
    if (z == null) return;
    final j = n.json;
    final w = j is Map ? j['power_w'] : null;
    if (w is! num) return;
    final ts = j is Map && j['ts'] is String ? DateTime.tryParse(j['ts'] as String)?.toLocal() : null;
    _zaehler[id] = z.mitLive(w.toDouble(), ts ?? n.zeit);
    notifyListeners();
  }

  void _solarWert(String anlage, MqttNachricht n) {
    final feld = n.thema.split('/').last;
    final alt = _solar[anlage] ?? const SolarLage();
    final zahl = double.tryParse(n.text.trim());
    final neu = switch (feld) {
      'production_w' when zahl != null => alt.mitMqtt(produktionW: zahl, stand: n.zeit),
      'grid_w' when zahl != null => alt.mitMqtt(netzW: zahl, stand: n.zeit),
      'source' => alt.mitMqtt(quelle: n.text.trim()),
      _ => null,
    };
    if (neu == null) return;
    _solar[anlage] = neu;
    notifyListeners();
  }

  void _zustandGeaendert(EchtzeitZustand z) {
    // Getrennt oder kein Zugriff: gleich per HTTP nachfragen statt zu warten
    if (z.stand == EchtzeitStand.keinZugriff || z.stand == EchtzeitStand.getrennt) unawaited(_abfragen());
    notifyListeners();
  }

  Future<void> _abfragen() async {
    if (_zu) return;
    await _solarAbfragen();
    final neu = zaehlerNeu;
    if (neu == null || _zaehler.isEmpty) return;
    // per MQTT kommen nur die Allgemein-Zaehler nicht: dann seltener
    final mitAllgemein = _zaehler.values.any((z) => z.kategorie == Kategorie.allgemein || z.mqtt == null);
    if (perMqtt && !mitAllgemein) return;
    try {
      final liste = await neu();
      if (_zu) return;
      for (final z in liste) {
        final alt = _zaehler[z.id];
        if (alt == null) continue;
        final mqttFrisch = perMqtt && z.kategorie != Kategorie.allgemein && z.mqtt != null;
        _zaehler[z.id] = mqttFrisch ? alt.mitHeute(z) : z;
      }
      notifyListeners();
    } catch (e) {
      Protokoll.schreiben('Energie: Zaehler nachfragen', e);
    }
  }

  Future<void> _solarAbfragen() async {
    if (_anlagen.isEmpty || _zu) return;
    final jetzt = DateTime.now();
    final letzte = _solarHttp;
    // per MQTT live: die Aufteilung jede Minute, sonst bei jedem Takt
    if (perMqtt && letzte != null && jetzt.difference(letzte) < const Duration(minutes: 1)) return;
    _solarHttp = jetzt;
    for (final a in _anlagen.values) {
      if (a.live == null && a.mqtt == null) continue;
      try {
        final s = await api.solar(a);
        if (_zu) return;
        final mqtt = _solar[a.id];
        // MQTT-Werte sind juenger: nur die Aufteilung uebernehmen
        _solar[a.id] = perMqtt && mqtt != null && mqtt.stand != null && s.stand != null && mqtt.stand!.isAfter(s.stand!)
            ? s.mitMqtt(produktionW: mqtt.produktionW, netzW: mqtt.netzW, quelle: mqtt.quelle, stand: mqtt.stand)
            : s;
        _solarFehler.remove(a.id);
      } catch (e) {
        _solarFehler[a.id] = e;
      }
    }
    notifyListeners();
  }

  /// Sofort neu (Ziehen zum Aktualisieren, zurueck in den Vordergrund).
  Future<void> auffrischen() async {
    echtzeit?.nochmals();
    _solarHttp = null;
    await _abfragen();
  }

  @override
  void dispose() {
    _zu = true;
    _uhr?.cancel();
    for (final a in _abos.values) {
      a.cancel();
    }
    final z = _zustand;
    if (z != null) echtzeit?.zustand.removeListener(z);
    super.dispose();
  }
}

extension on Zaehler {
  /// Live-Wert behalten, „heute“ aus [neu].
  Zaehler mitHeute(Zaehler neu) => Zaehler(
    id: id,
    name: neu.name,
    kategorie: neu.kategorie,
    haus: neu.haus,
    stweg: neu.stweg,
    rolle: neu.rolle,
    online: online,
    leistungW: leistungW,
    stand: stand,
    heute: neu.heute,
    mqtt: neu.mqtt,
  );
}
