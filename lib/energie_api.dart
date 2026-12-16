// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:rosenweg_basis/rosenweg_basis.dart';

import 'daten.dart';

/// Alle Aufrufe der App an die Haupt-API (Website docs/energie-api.md).
/// Lesen: `/api/energy/*` (nur sichtbare Zaehler), Schreiben:
/// `/api/energie-admin/*` (Recht `energie-config` schreiben), Status:
/// `/api/zaehler-technik`.
class EnergieApi {
  EnergieApi(this.api);
  final RosenwegApi api;

  String _e(String s) => Uri.encodeComponent(s);
  String _iso(DateTime t) => t.toUtc().toIso8601String();

  /// `?mit=regelung`: auch die Meldungen der Heizstab-Regelung (Website
  /// docs/energie-api.md 8.3); die App trennt sie von den Warnungen.
  Future<Uebersicht> uebersicht() async => Uebersicht.json(await api.objekt('/api/energy/uebersicht?mit=regelung'));

  /// Offen: auch ohne Anmeldung.
  Future<List<Anlage>> anlagen() async => [
    for (final a in await api.liste('/api/energy/anlagen'))
      if (a is Map<String, dynamic>) Anlage.json(a),
  ];

  /// Offen: Live-Werte der Anlage (HTTP; Rueckfall fuer MQTT).
  Future<SolarLage> solar(Anlage a) async =>
      SolarLage.json(await api.objekt(a.live ?? '/api/energy/solar-live?anlage=${_e(a.id)}'));

  Future<Tarif> tarif(String haus) async => Tarif.json(await api.objekt('/api/energy/tarif?haus=${_e(haus)}'));

  /// Warnungen (offline, hoch) und Meldungen der Heizstab-Regelung.
  Future<List<Warnung>> warnungen() async => [
    for (final w in await api.liste('/api/energy/warnungen?mit=regelung'))
      if (w is Map<String, dynamic>) Warnung.json(w),
  ];

  Future<Messreihe> reihe(
    Zaehler z, {
    required DateTime von,
    required DateTime bis,
    String raster = 'auto',
    String wert = 'leistung',
  }) async {
    final j = await api.get(
      '/api/energy/reihe/${_e(z.id)}?von=${_e(_iso(von))}&bis=${_e(_iso(bis))}&raster=$raster&wert=$wert',
    );
    return reiheLesen(j, titel: wert == 'verbrauch' ? 'Verbrauch' : 'Leistung');
  }

  Future<Prognose> prognose(Zaehler z) async => Prognose.json(await api.objekt('/api/energy/projection/${_e(z.id)}'));

  /// Alle Felder des Zaehlers jetzt (Phasen, Spannung, Zaehlerstaende).
  Future<Map<String, dynamic>> messwerte(Zaehler z) => api.objekt('/api/energy/live/${_e(z.id)}');

  /// Tagesverbrauch mehrerer Zaehler (hoechstens 10).
  Future<Map<String, double>> vergleich(List<String> ids, int tage) async {
    final summe = <String, double>{};
    for (final r in await api.liste('/api/energy/compare?meters=${ids.map(_e).join(',')}&days=$tage')) {
      if (r is! Map) continue;
      final v = r['consumption_kwh'];
      final kwh = v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
      summe.update('${r['meter_id']}', (s) => s + kwh, ifAbsent: () => kwh);
    }
    return summe;
  }

  // ─── Zaehler-Technik (Status aller Zaehler) ───

  Future<Map<String, dynamic>> technik() => api.objekt('/api/zaehler-technik');

  // ─── Zaehlerverwaltung ───

  Future<List<Map<String, dynamic>>> alleZaehler() async => [
    for (final m in await api.liste('/api/energy/meters'))
      if (m is Map<String, dynamic>) m,
  ];

  Future<void> zaehlerSpeichern(Map<String, dynamic> daten, {String? alteId}) => alteId == null
      ? api.post('/api/energie-admin/meters', daten)
      : api.put('/api/energie-admin/meters/${_e(alteId)}', daten);

  Future<void> zaehlerAktiv(String id, bool aktiv) => api.put('/api/energie-admin/meters/${_e(id)}', {'active': aktiv});

  Future<void> zaehlerLoeschen(String id) => api.delete('/api/energie-admin/meters/${_e(id)}');

  /// Verbindung testen; Antwort des Collectors (z. B. `success`, `error`, Werte).
  Future<Object?> zaehlerTesten(String id) => api.post('/api/energie-admin/meters/${_e(id)}/test');

  Future<List<Map<String, dynamic>>> tarife() async => [
    for (final t in await api.liste('/api/energy/tariffs'))
      if (t is Map<String, dynamic>) t,
  ];

  Future<void> tarifSpeichern(Map<String, dynamic> daten, {Object? id}) => id == null
      ? api.post('/api/energie-admin/tariffs', daten)
      : api.put('/api/energie-admin/tariffs/${_e('$id')}', daten);

  Future<void> tarifLoeschen(Object id) => api.delete('/api/energie-admin/tariffs/${_e('$id')}');

  /// Personen eines Zaehlers (E-Mail, Name).
  Future<List<Map<String, dynamic>>> personen(String id) async => [
    for (final p in await api.liste('/api/energie-admin/meters/${_e(id)}/users'))
      if (p is Map<String, dynamic>) p,
  ];

  /// Authentik-Gruppen eines Zaehlers.
  Future<List<String>> gruppen(String id) async => [
    for (final g in await api.liste('/api/energy/meters/${_e(id)}/groups'))
      if (g is Map) '${g['group_name'] ?? g['name']}' else '$g',
  ];

  Future<void> personZuordnen(String id, String email, String name) =>
      api.post('/api/energie-admin/meters/${_e(id)}/users', {'user_email': email, 'user_name': name, 'role': 'viewer'});

  Future<void> personEntfernen(String id, String email) =>
      api.delete('/api/energie-admin/meters/${_e(id)}/users/${_e(email)}');

  Future<void> gruppeZuordnen(String id, String gruppe) =>
      api.post('/api/energie-admin/meters/${_e(id)}/groups', {'group_name': gruppe});

  Future<void> gruppeEntfernen(String id, String gruppe) =>
      api.delete('/api/energie-admin/meters/${_e(id)}/groups/${_e(gruppe)}');
}
