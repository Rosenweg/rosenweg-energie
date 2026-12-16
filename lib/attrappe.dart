// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:math';

import 'package:rosenweg_basis/rosenweg_basis.dart';

/// Wer in der Attrappe angemeldet ist (Farbe und Bereiche der App).
enum AttrappeRolle { bewohner, verwaltung, technik }

/// Antwortet wie die Haupt-API, mit erfundenen Daten (keine echten Personen,
/// keine echten Messwerte). Fuer Tests, Bildschirmfotos und Entwicklung ohne
/// Server (--dart-define=RW_ATTRAPPE=1, dazu RW_ROLLE=verwaltung|technik).
class Attrappe implements Transport {
  Attrappe({this.rolle = AttrappeRolle.bewohner, DateTime? jetzt, this.mitWarnung = true, this.mitHeizstab = false})
    : jetzt = jetzt ?? DateTime.now();

  final AttrappeRolle rolle;
  final DateTime jetzt;
  final bool mitWarnung;

  /// Zaehler „Heizstab“ (Gemeinschaft) mit Meldung der Regelung (Tests).
  final bool mitHeizstab;

  /// Letzte Meldung der Heizstab-Regelung (Tests koennen sie ersetzen).
  Map<String, dynamic>? regelung;

  /// Alle Anfragen in der Reihenfolge (fuer Tests).
  final anfragen = <({String methode, String pfad, Object? koerper})>[];

  /// Naechste Antwort fuer einen Pfad erzwingen (Tests), z. B. einen Fehler.
  final erzwungen = <String, ApiAntwort>{};

  bool get _technik => rolle == AttrappeRolle.technik;
  bool get _verwaltung => rolle == AttrappeRolle.verwaltung;
  String get _jetzt => jetzt.toUtc().toIso8601String();

  Map<String, dynamic> get _ich => {
    'id': 7,
    'username': 'erika.muster',
    'name': 'Erika Muster',
    'email': 'erika.muster@example.org',
    'role': 'user',
    'groups': ['stweg3-eigentuemer', 'r9-bewohner', if (_verwaltung) 'stweg3-verwaltung', if (_technik) 'technik'],
    'permissions': {
      'energie-monitor': 'read',
      if (_verwaltung) 'energie-stweg': 'read',
      if (_verwaltung || _technik) 'zaehler-technik': 'read',
    },
    'energie': rechte,
  };

  Map<String, dynamic> get rechte => {
    'stweg_sicht': _verwaltung ? [3] : <int>[],
    'technik': _technik ? 'voll' : (_verwaltung ? 'eingeschraenkt' : null),
    'verwalten': _technik ? 'write' : null,
    'anlagen_eigen': ['r9'],
  };

  /// Zaehler, die die Person sieht.
  List<Map<String, dynamic>> get zaehler {
    Map<String, dynamic> z(
      String id,
      String name,
      String kat,
      String rolle,
      double w,
      double kwh, {
      bool online = true,
    }) {
      final verbraucher = kat == 'consumer' || kat == 'general';
      return {
        'id': id,
        'name': name,
        'kategorie': kat,
        'haus': 'r9',
        'stweg': 3,
        'rolle': rolle,
        'online': online,
        'live': online ? {'power_w': w, 'ts': _jetzt} : null,
        'heute': {
          'kwh': kwh,
          'solar_kwh': verbraucher ? double.parse((kwh * 0.38).toStringAsFixed(2)) : null,
          'netz_kwh': verbraucher ? double.parse((kwh * 0.62).toStringAsFixed(2)) : null,
          'kosten_chf': verbraucher ? double.parse((kwh * 0.62 * 0.27 + kwh * 0.38 * 0.2).toStringAsFixed(2)) : null,
        },
        'mqtt': 'energy/r9/${id.substring(3)}',
      };
    }

    final weitere = _technik ? 'alle' : 'stweg';
    return [
      z('r9-eg1', 'Wohnung EG links', 'consumer', 'eigen', 812, 6.4),
      z('r9-allgemein', 'Allgemein Haus 9', 'general', 'gemeinschaft', 240, 3.1),
      if (mitHeizstab) z('r9-heizstab', 'Heizstab', 'general', 'gemeinschaft', 1300, 2.4),
      if (_verwaltung || _technik) ...[
        z('r9-eg2', 'Wohnung EG rechts', 'consumer', weitere, 1260, 8.9),
        z('r9-1og1', 'Wohnung 1. OG links', 'consumer', weitere, 0, 0.8, online: !mitWarnung),
        z('r9-1og2', 'Wohnung 1. OG rechts', 'consumer', weitere, 430, 4.2),
      ],
      if (_technik) ...[
        z('r9-haupt', 'Netzübergabe Haus 9', 'grid', 'alle', -1840, 2.2),
        z('r9-produktion', 'Solaranlage Haus 9', 'production', 'alle', 3920, 14.6),
      ],
    ];
  }

  List<Map<String, dynamic>> get anlagen => [
    {
      'id': 'r9',
      'name': 'Solaranlage Rosenweg 9',
      'haus': 'r9',
      'stweg': 3,
      'hat_boiler': true,
      'hat_ueberschuss': true,
      'hat_wohnungen': true,
      'eigen': true,
      'mqtt': 'energy/r9/solar',
      'live': '/api/energy/solar-live?anlage=r9',
    },
  ];

  Map<String, dynamic> get tarif => {
    'haus': 'r9',
    'quelle': 'zev',
    'chf_kwh': {'bezug': 0.27, 'solar': 0.20, 'ruecklieferung': 0.082},
    'gueltig_ab': '2026-01-01',
    'hinweis': 'Geschätzte Kosten, verbindlich ist die ZEV-Rechnung',
    'elcom': null,
  };

  /// `?mit=regelung` wie die API: nur dann die Heizstab-Regelung.
  List<Map<String, dynamic>> warnungenMit(Map<String, String> q) => [
    ...warnungen,
    if (mitHeizstab && (q['mit'] ?? '').split(',').contains('regelung'))
      regelung ??
          {
            'zaehler': 'r9-heizstab',
            'name': 'Heizstab',
            'art': 'regelung',
            'seit': jetzt.subtract(const Duration(minutes: 3)).toUtc().toIso8601String(),
            'text': 'Heizstab 35 % → 40 % · 1.3 kW',
            'eigen': true,
            'wert_w': 1300,
            'schnitt_w': null,
            'aktiv': true,
            'ereignis': 'stufe',
            'stufe': 40,
            'prozent': 41,
            'vorher_stufe': 35,
            'vorher_prozent': 36,
          },
  ];

  List<Map<String, dynamic>> get warnungen => [
    if (mitWarnung && (_verwaltung || _technik))
      {
        'zaehler': 'r9-1og1',
        'name': 'Wohnung 1. OG links',
        'art': 'offline',
        'seit': jetzt.subtract(const Duration(minutes: 42)).toUtc().toIso8601String(),
        'text': 'Zähler „Wohnung 1. OG links“ ist offline',
        'eigen': false,
      },
  ];

  Map<String, dynamic> get solarLive => {
    'ts': _jetzt,
    'production_w': 3920,
    'production_source': 'geeicht',
    'grid_w': -1840,
    'grid_source': 'geeicht',
    'feed_in_w': 1840,
    'draw_w': 0,
    'consumption_w': 2080,
    'self_pct': 53,
    'boiler': {'power_w': 600, 'percent': 35, 'label': 'Boiler', 'online': true},
    'allgemein': {'power_w': 240, 'power_raw_w': 840, 'online': true},
    'wohnungen': {'power_w': 1140, 'power_raw_w': 1240, 'online_count': 9, 'total_count': 10},
    'ueberschuss': {'power_w': 100, 'online': true, 'count': 1, 'total_count': 10},
    'today': {'production_wh': 14600, 'feed_in_wh': 6100, 'source': 'geeicht'},
    'smartfox_online': true,
  };

  @override
  Future<ApiAntwort> senden(String methode, String pfad, {Object? koerper}) async {
    anfragen.add((methode: methode, pfad: pfad, koerper: koerper));
    final uri = Uri.parse(pfad);
    final p = uri.path;
    final z = erzwungen.remove('$methode $pfad') ?? erzwungen.remove('$methode $p');
    if (z != null) return z;
    final q = uri.queryParameters;
    if (methode != 'GET') {
      if (p == '/api/mqtt/token' && methode == 'POST') {
        return (status: 200, json: {'username': 'erika_muster', 'password': 'rwmqtt_attrappe', 'expires_in': 43200});
      }
      if (p.endsWith('/test')) {
        return (
          status: 200,
          json: {
            'success': true,
            'data': {'power_w': 812.0, 'voltage_l1_v': 231.2},
          },
        );
      }
      return (status: 200, json: {'ok': true});
    }
    switch (p) {
      case '/api/auth/me':
        return (status: 200, json: {'user': _ich});
      case '/api/energy/uebersicht':
        return (
          status: 200,
          json: {
            'zaehler': zaehler,
            'anlagen': anlagen,
            'warnungen': warnungenMit(q),
            'tarife': {'r9': tarif},
            'rechte': rechte,
          },
        );
      case '/api/energy/anlagen':
        return (status: 200, json: anlagen);
      case '/api/energy/solar-live':
        return (status: 200, json: solarLive);
      case '/api/energy/tarif':
        return (status: 200, json: tarif);
      case '/api/energy/warnungen':
        return (status: 200, json: warnungenMit(q));
      case '/api/energy/compare':
        final ids = (q['meters'] ?? '').split(',');
        final tage = int.tryParse(q['days'] ?? '') ?? 7;
        return (
          status: 200,
          json: [
            for (var i = 0; i < ids.length; i++)
              for (var d = 0; d < tage; d++)
                {'meter_id': ids[i], 'day': '2026-11-${(d % 28) + 1}', 'consumption_kwh': 4.0 + i * 1.7 + (d % 3)},
          ],
        );
      case '/api/zaehler-technik':
        return (status: 200, json: _technikAntwort);
      case '/api/energy/meters':
        return (status: 200, json: _alleZaehler);
      case '/api/energy/tariffs':
        return (
          status: 200,
          json: [
            {
              'id': 1,
              'name': 'Netztarif',
              'price_per_kwh': '0.2700',
              'description': 'Bezug aus dem Netz',
              'valid_from': '2026-01-01',
              'valid_to': null,
              'art': 'bezug',
              'group_id': null,
              'active': true,
            },
            {
              'id': 2,
              'name': 'Solartarif',
              'price_per_kwh': '0.2000',
              'description': 'Eigener Solarstrom',
              'valid_from': '2026-01-01',
              'valid_to': null,
              'art': 'solar',
              'group_id': 'r9',
              'active': true,
            },
          ],
        );
    }
    final reihe = RegExp(r'^/api/energy/reihe/([^/]+)$').firstMatch(p);
    if (reihe != null) return (status: 200, json: _reihe(reihe[1]!, q));
    if (RegExp(r'^/api/energy/projection/[^/]+$').hasMatch(p)) {
      return (
        status: 200,
        json: {
          'days_analyzed': 30,
          'avg_daily_kwh': 7.1,
          'solar_share_percent': 38,
          'projected_monthly_kwh': 216.1,
          'projected_yearly_kwh': 2591.5,
          'projected_monthly_cost': 52.6,
          'projected_yearly_cost': 631.2,
        },
      );
    }
    final live = RegExp(r'^/api/energy/live/([^/]+)$').firstMatch(p);
    if (live != null) return (status: 200, json: _messwerte(live[1]!));
    if (RegExp(r'^/api/energie-admin/meters/[^/]+/users$').hasMatch(p)) {
      return (
        status: 200,
        json: [
          {'user_email': 'erika.muster@example.org', 'user_name': 'Erika Muster', 'role': 'viewer'},
        ],
      );
    }
    if (RegExp(r'^/api/energy/meters/[^/]+/groups$').hasMatch(p)) {
      return (
        status: 200,
        json: [
          {'group_name': 'r9-bewohner'},
        ],
      );
    }
    return (status: 404, json: {'error': 'Nicht gefunden: $methode $pfad'});
  }

  Map<String, dynamic> _reihe(String id, Map<String, String> q) {
    final bis = DateTime.tryParse(q['bis'] ?? '') ?? jetzt;
    final von = DateTime.tryParse(q['von'] ?? '') ?? bis.subtract(const Duration(hours: 24));
    final verbrauch = q['wert'] == 'verbrauch';
    final schritt = verbrauch ? const Duration(days: 1) : const Duration(minutes: 5);
    final r = Random(id.hashCode);
    final punkte = <Map<String, dynamic>>[];
    for (var t = von; !t.isAfter(bis); t = t.add(schritt)) {
      final l = t.toLocal();
      final h = l.hour + l.minute / 60;
      // Morgen- und Abendspitze, Grundlast um 180 W; im Winter mehr kWh
      final w = 180 + 900 * exp(-pow(h - 7.5, 2) / 1.5) + 1400 * exp(-pow(h - 19, 2) / 3) + r.nextDouble() * 120;
      final kwh = 5.5 + 2.5 * cos((l.month - 1) / 12 * 2 * pi) + r.nextDouble() * 2;
      punkte.add({
        't': t.toUtc().toIso8601String(),
        'v': double.parse((verbrauch ? kwh : w).toStringAsFixed(verbrauch ? 3 : 1)),
      });
    }
    return {
      'zaehler': id,
      'raster': verbrauch ? '1d' : '5m',
      'wert': verbrauch ? 'verbrauch' : 'leistung',
      'einheit': verbrauch ? 'kWh' : 'W',
      'von': von.toUtc().toIso8601String(),
      'bis': bis.toUtc().toIso8601String(),
      'punkte': punkte,
    };
  }

  Map<String, dynamic> _messwerte(String id) => {
    'meter_id': id,
    'ts': _jetzt,
    'power_w': 812.4,
    'power_l1_w': 402.1,
    'power_l2_w': 290.0,
    'power_l3_w': 120.3,
    'voltage_l1_v': 231.2,
    'voltage_l2_v': 229.8,
    'voltage_l3_v': 230.6,
    'current_l1_a': 1.9,
    'current_l2_a': 1.4,
    'current_l3_a': 0.6,
    'pf_l1': 0.97,
    'pf_l2': 0.95,
    'pf_l3': 0.91,
    'tariff': 1,
    'energy_import_kwh': 18234.52,
    'energy_export_kwh': 0.0,
    'energy_import_t1_kwh': 11010.21,
    'energy_import_t2_kwh': 7224.31,
  };

  List<Map<String, dynamic>> get _alleZaehler {
    final liste = zaehler;
    return [
      for (var i = 0; i < liste.length; i++)
        {
          'id': liste[i]['id'],
          'name': liste[i]['name'],
          'type': liste[i]['id'] == 'r9-allgemein' ? 'shelly' : 'modbus',
          'host': _technik ? '10.9.0.${21 + i}' : null,
          'port': 502,
          'unit_id': 1,
          'shelly_type': liste[i]['id'] == 'r9-allgemein' ? 'pro3em' : null,
          'location': 'Keller Haus 9',
          'category': liste[i]['kategorie'],
          'group_id': 'r9',
          'active': true,
        },
    ];
  }

  Map<String, dynamic> get _technikAntwort {
    final liste = _alleZaehler;
    return {
      'voll': _technik,
      'server_time': _jetzt,
      'meters': [
        for (var i = 0; i < liste.length; i++)
          {
            ...liste[i],
            'serial': _technik ? 'SM-${1000 + i}' : null,
            'online': !(mitWarnung && liste[i]['id'] == 'r9-1og1'),
            'last_seen':
                (mitWarnung && liste[i]['id'] == 'r9-1og1' ? jetzt.subtract(const Duration(minutes: 42)) : jetzt)
                    .toUtc()
                    .toIso8601String(),
            'device_time': _jetzt,
            'live_verborgen': !_technik && i > 1,
            'live': !_technik && i > 1
                ? null
                : {'power_w': 812.4, 'voltage_l1_v': 231.2, 'energy_import_kwh': 18234.52},
          },
      ],
    };
  }

  /// Was der Broker gespeichert haette (retained).
  Map<String, String> gespeichert() => {
    for (final z in zaehler)
      if (z['live'] != null) z['mqtt'] as String: jsonEncode({'power_w': (z['live'] as Map)['power_w'], 'ts': _jetzt}),
    'energy/r9/solar/production_w': '3920',
    'energy/r9/solar/grid_w': '-1840',
    'energy/r9/solar/surplus_w': '1840',
    'energy/r9/solar/source': 'geeicht',
  };

  /// Echtzeit ohne Broker mit diesen Werten.
  EchtzeitAttrappe echtzeit() => EchtzeitAttrappe(gespeichert());
}

/// --dart-define=RW_ROLLE=verwaltung|technik
AttrappeRolle get attrappeRolle => switch (const String.fromEnvironment('RW_ROLLE')) {
  'verwaltung' => AttrappeRolle.verwaltung,
  'technik' => AttrappeRolle.technik,
  _ => AttrappeRolle.bewohner,
};
