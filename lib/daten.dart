// SPDX-License-Identifier: GPL-3.0-or-later
/// Daten der Energie-API (Website docs/energie-api.md, Abschnitt 8) und die
/// Texte dazu. Reine Klassen ohne Netz, damit sie leicht zu pruefen sind.
library;

import 'package:rosenweg_basis/rosenweg_basis.dart';

double? _zahl(Object? v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);
DateTime? _zeit(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
String _text(Object? v, [String sonst = '']) => v == null ? sonst : '$v';

/// Kategorie eines Zaehlers (Spalte `category` im Collector).
enum Kategorie {
  verbraucher('consumer', 'Wohnung'),
  netz('grid', 'Netzübergabe'),
  erzeugung('production', 'Solaranlage'),
  allgemein('general', 'Allgemein');

  const Kategorie(this.wert, this.text);
  final String wert;
  final String text;

  static Kategorie aus(Object? v) => values.firstWhere((k) => k.wert == v, orElse: () => verbraucher);
}

/// Warum die Person einen Zaehler sieht.
enum Rolle {
  eigen('eigen', 'Mein Zähler'),
  gemeinschaft('gemeinschaft', 'Gemeinschaft'),
  stweg('stweg', 'STWEG'),
  alle('alle', 'Alle Zähler');

  const Rolle(this.wert, this.text);
  final String wert;
  final String text;

  static Rolle aus(Object? v) => values.firstWhere((r) => r.wert == v, orElse: () => eigen);
}

/// Verbrauch heute (seit Mitternacht).
class Heute {
  const Heute({this.kwh, this.solarKwh, this.netzKwh, this.kostenChf});
  final double? kwh;
  final double? solarKwh;
  final double? netzKwh;
  final double? kostenChf;

  factory Heute.json(Object? j) {
    if (j is! Map) return const Heute();
    return Heute(
      kwh: _zahl(j['kwh']),
      solarKwh: _zahl(j['solar_kwh']),
      netzKwh: _zahl(j['netz_kwh']),
      kostenChf: _zahl(j['kosten_chf']),
    );
  }

  /// Solaranteil 0..1, wenn der Server ihn rechnen konnte.
  double? get solarAnteil {
    final s = solarKwh, n = netzKwh;
    if (s == null || n == null || s + n <= 0) return null;
    return s / (s + n);
  }
}

/// Ein Zaehler aus `/api/energy/uebersicht`.
class Zaehler {
  const Zaehler({
    required this.id,
    required this.name,
    this.kategorie = Kategorie.verbraucher,
    this.haus,
    this.stweg,
    this.rolle = Rolle.eigen,
    this.online = false,
    this.leistungW,
    this.stand,
    this.heute = const Heute(),
    this.mqtt,
  });

  final String id;
  final String name;
  final Kategorie kategorie;
  final String? haus;
  final int? stweg;
  final Rolle rolle;
  final bool online;

  /// Leistung jetzt (Watt, nach Abzug der Unterzaehler); null ohne Wert.
  final double? leistungW;
  final DateTime? stand;
  final Heute heute;

  /// Thema, unter dem der Collector den Zaehler live publiziert.
  final String? mqtt;

  factory Zaehler.json(Map<String, dynamic> j) {
    final live = j['live'];
    return Zaehler(
      id: _text(j['id']),
      name: _text(j['name'], _text(j['id'])),
      kategorie: Kategorie.aus(j['kategorie']),
      haus: j['haus'] as String?,
      stweg: (j['stweg'] as num?)?.toInt(),
      rolle: Rolle.aus(j['rolle']),
      online: j['online'] == true,
      leistungW: live is Map ? _zahl(live['power_w']) : null,
      stand: live is Map ? _zeit(live['ts']) : null,
      heute: Heute.json(j['heute']),
      mqtt: j['mqtt'] as String?,
    );
  }

  Zaehler mitLive(double? w, DateTime zeit) => Zaehler(
    id: id,
    name: name,
    kategorie: kategorie,
    haus: haus,
    stweg: stweg,
    rolle: rolle,
    online: true,
    leistungW: w,
    stand: zeit,
    heute: heute,
    mqtt: mqtt,
  );

  bool get persoenlich => rolle == Rolle.eigen || rolle == Rolle.gemeinschaft;
}

/// Eine Solaranlage aus `/api/energy/anlagen` (heute nur Haus 9; die App
/// baut nichts fest ein).
class Anlage {
  const Anlage({
    required this.id,
    required this.name,
    this.haus,
    this.stweg,
    this.hatBoiler = false,
    this.hatUeberschuss = false,
    this.hatWohnungen = false,
    this.eigen = false,
    this.mqtt,
    this.live,
  });

  final String id;
  final String name;
  final String? haus;
  final int? stweg;
  final bool hatBoiler;
  final bool hatUeberschuss;
  final bool hatWohnungen;

  /// Die Person hat in diesem Haus einen Zaehler.
  final bool eigen;

  /// MQTT-Grundthema, z. B. `energy/r9/solar`; null = nur HTTP.
  final String? mqtt;

  /// Pfad der Live-Abfrage, z. B. `/api/energy/solar-live?anlage=r9`.
  final String? live;

  factory Anlage.json(Map<String, dynamic> j) => Anlage(
    id: _text(j['id']),
    name: _text(j['name'], 'Solaranlage'),
    haus: j['haus'] as String?,
    stweg: (j['stweg'] as num?)?.toInt(),
    hatBoiler: j['hat_boiler'] == true,
    hatUeberschuss: j['hat_ueberschuss'] == true,
    hatWohnungen: j['hat_wohnungen'] == true,
    eigen: j['eigen'] == true,
    mqtt: j['mqtt'] as String?,
    live: j['live'] as String?,
  );
}

/// Preise eines Hauses (`/api/energy/tarif`).
class Tarif {
  const Tarif({this.haus, this.quelle, this.bezug, this.solar, this.ruecklieferung, this.hinweis});
  final String? haus;

  /// `zev`, `elcom` oder null (kein Preis: keine Kosten zeigen).
  final String? quelle;
  final double? bezug;
  final double? solar;
  final double? ruecklieferung;
  final String? hinweis;

  factory Tarif.json(Object? j) {
    if (j is! Map) return const Tarif();
    final p = j['chf_kwh'] is Map ? j['chf_kwh'] as Map : const {};
    return Tarif(
      haus: j['haus'] as String?,
      quelle: j['quelle'] as String?,
      bezug: _zahl(p['bezug']),
      solar: _zahl(p['solar']),
      ruecklieferung: _zahl(p['ruecklieferung']),
      hinweis: j['hinweis'] as String?,
    );
  }

  bool get hatPreis => bezug != null;

  /// Woher der Preis kommt, fuer die Person.
  String get quelleText => switch (quelle) {
    'zev' => 'ZEV-Tarif deines Hauses',
    'elcom' => 'Strompreis der Gemeinde (ElCom)',
    _ => 'kein Tarif hinterlegt',
  };

  /// Geschaetzte Kosten fuer [kwh], aufgeteilt nach Solaranteil (0..1).
  double? kosten(double? kwh, {double? solarAnteil}) {
    final b = bezug;
    if (kwh == null || b == null) return null;
    final a = (solarAnteil ?? 0).clamp(0, 1);
    return kwh * (1 - a) * b + kwh * a * (solar ?? b);
  }
}

/// Feste Warnung (Warndienst im Collector) oder Meldung der
/// Heizstab-Regelung (`art: regelung`, nur mit `?mit=regelung`, Website
/// docs/energie-api.md 8.3/8.6).
class Warnung {
  const Warnung({
    required this.zaehler,
    required this.name,
    required this.art,
    this.seit,
    this.seitRoh,
    required this.text,
    this.eigen = true,
    this.aktiv,
    this.ereignis,
    this.stufe,
    this.prozent,
    this.wertW,
  });
  final String zaehler;
  final String name;

  /// `offline`, `hoch` oder `regelung`.
  final String art;
  final DateTime? seit;

  /// `seit` so, wie die API es liefert (Vergleichswert der Regelung).
  final String? seitRoh;
  final String text;
  final bool eigen;

  /// Regelung: Heizstab an?
  final bool? aktiv;

  /// Regelung: `ein`, `aus`, `stufe`; null = erster Stand nach dem Einrichten.
  final String? ereignis;

  /// Regelung: Stufe in 5-%-Schritten und Prozent genau.
  final int? stufe;
  final int? prozent;

  /// Leistung in W (Regelung: eingestellte Leistung des Heizstabs).
  final double? wertW;

  factory Warnung.json(Map<String, dynamic> j) => Warnung(
    zaehler: _text(j['zaehler']),
    name: _text(j['name'], _text(j['zaehler'])),
    art: _text(j['art']),
    seit: _zeit(j['seit']),
    seitRoh: j['seit'] == null ? null : '${j['seit']}',
    text: _text(j['text']),
    eigen: j['eigen'] != false,
    aktiv: j['aktiv'] is bool ? j['aktiv'] as bool : null,
    ereignis: j['ereignis'] is String ? j['ereignis'] as String : null,
    stufe: j['stufe'] is num ? (j['stufe'] as num).toInt() : null,
    prozent: j['prozent'] is num ? (j['prozent'] as num).toInt() : null,
    wertW: j['wert_w'] is num ? (j['wert_w'] as num).toDouble() : null,
  );

  bool get offline => art == 'offline';

  /// Meldung der Heizstab-Regelung: keine Warnung (nicht in der Warnleiste),
  /// sondern eine Benachrichtigung je neuer Meldung.
  bool get regelung => art == 'regelung';
  String get schluessel => '$zaehler:$art';

  /// Woran die Abfrage Neues erkennt: offline/hoch je Zaehler und Art
  /// einmal (bis sie endet), die Regelung an jedem neuen `seit`.
  String get vergleichswert => regelung ? (seitRoh ?? text) : 'aktiv';

  /// Titel der Benachrichtigung.
  String get titel =>
      regelung ? 'Heizstab' : (offline ? (eigen ? 'Dein Zähler ist offline' : 'Zähler offline') : 'Hoher Verbrauch');

  /// Text der Benachrichtigung.
  String get meldung => regelung ? text : (offline ? '$name: seit einer Weile keine Messwerte.' : '$name: $text');

  /// Regelung: Stand jetzt, z. B. „35 % · 1.1 kW“ oder „aus“.
  String? get stand {
    if (!regelung) return null;
    final s = stufe ?? prozent;
    if (aktiv == false || s == 0) return 'aus';
    if (s == null) return null;
    final w = wertW;
    return w == null ? '$s %' : '$s % · ${_ch(w / 1000, 1)} kW';
  }
}

/// Was die App fuer die Person freischaltet (`rechte` der Uebersicht bzw.
/// `user.energie` aus /api/auth/me).
class EnergieRechte {
  const EnergieRechte({this.stwegSicht = const [], this.technik, this.verwalten, this.anlagenEigen = const []});
  final List<int> stwegSicht;

  /// `voll`, `eingeschraenkt` oder null (Zaehler-Technik).
  final String? technik;

  /// `read`, `write` oder null (Zaehlerverwaltung).
  final String? verwalten;
  final List<String> anlagenEigen;

  factory EnergieRechte.json(Object? j) {
    if (j is! Map) return const EnergieRechte();
    return EnergieRechte(
      stwegSicht: [
        for (final s in (j['stweg_sicht'] as List? ?? const []))
          if (s is num) s.toInt(),
      ],
      technik: j['technik'] as String?,
      verwalten: j['verwalten'] as String?,
      anlagenEigen: [for (final s in (j['anlagen_eigen'] as List? ?? const [])) '$s'],
    );
  }

  bool get zaehlerTechnik => technik != null;
  bool get verwaltenLesen => verwalten != null;
  bool get verwaltenSchreiben => verwalten == 'write';
}

/// Antwort von `/api/energy/uebersicht`.
class Uebersicht {
  const Uebersicht({
    this.zaehler = const [],
    this.anlagen = const [],
    this.warnungen = const [],
    this.regelungen = const [],
    this.tarife = const {},
    this.rechte = const EnergieRechte(),
  });

  final List<Zaehler> zaehler;
  final List<Anlage> anlagen;

  /// Feste Warnungen (offline, hoch) fuer die Warnleiste.
  final List<Warnung> warnungen;

  /// Letzter Stand der Heizstab-Regelung je Zaehler (keine Warnung).
  final List<Warnung> regelungen;
  final Map<String, Tarif> tarife;
  final EnergieRechte rechte;

  factory Uebersicht.json(Map<String, dynamic> j) {
    final t = j['tarife'];
    final alle = [
      for (final w in (j['warnungen'] as List? ?? const []))
        if (w is Map<String, dynamic>) Warnung.json(w),
    ];
    return Uebersicht(
      zaehler: [
        for (final z in (j['zaehler'] as List? ?? const []))
          if (z is Map<String, dynamic>) Zaehler.json(z),
      ],
      anlagen: [
        for (final a in (j['anlagen'] as List? ?? const []))
          if (a is Map<String, dynamic>) Anlage.json(a),
      ],
      warnungen: [
        for (final w in alle)
          if (!w.regelung) w,
      ],
      regelungen: [
        for (final w in alle)
          if (w.regelung) w,
      ],
      tarife: t is Map ? {for (final e in t.entries) '${e.key}': Tarif.json(e.value)} : const {},
      rechte: EnergieRechte.json(j['rechte']),
    );
  }

  Iterable<Zaehler> get persoenliche => zaehler.where((z) => z.persoenlich);

  /// Haus-9-Teile (Solaranlage, Boiler, Ueberschuss) nur bei Personen mit
  /// Zaehler in diesem Haus (Entscheid E6).
  List<Anlage> get eigeneAnlagen => [
    for (final a in anlagen)
      if (a.eigen || rechte.anlagenEigen.contains(a.id)) a,
  ];

  Tarif tarifFuer(String? haus) => tarife[haus] ?? const Tarif();

  /// Letzter Stand der Heizstab-Regelung des Zaehlers [id], sonst null.
  Warnung? regelungFuer(String id) {
    for (final r in regelungen) {
      if (r.zaehler == id) return r;
    }
    return null;
  }
}

/// Live-Werte einer Solaranlage (`solar-live` bzw. MQTT `…/solar/*`).
class SolarLage {
  const SolarLage({
    this.produktionW = 0,
    this.netzW = 0,
    this.verbrauchW = 0,
    this.eigenProzent = 0,
    this.wohnungenW,
    this.allgemeinW,
    this.boilerW,
    this.boilerProzent,
    this.ueberschussW,
    this.heuteProduktionKwh,
    this.heuteEinspeisungKwh,
    this.quelle,
    this.stand,
  });

  final double produktionW;

  /// > 0 Bezug aus dem Netz, < 0 Einspeisung.
  final double netzW;
  final double verbrauchW;
  final int eigenProzent;
  final double? wohnungenW;
  final double? allgemeinW;
  final double? boilerW;
  final double? boilerProzent;
  final double? ueberschussW;
  final double? heuteProduktionKwh;
  final double? heuteEinspeisungKwh;

  /// `geeicht`, `smartfox` oder `none`.
  final String? quelle;
  final DateTime? stand;

  double get einspeisungW => netzW < 0 ? -netzW : 0;
  double get bezugW => netzW > 0 ? netzW : 0;
  double? get eigenverbrauchHeuteKwh {
    final p = heuteProduktionKwh, e = heuteEinspeisungKwh;
    return p == null || e == null ? null : (p - e).clamp(0, double.infinity).toDouble();
  }

  factory SolarLage.json(Map<String, dynamic> j) {
    final b = j['boiler'] is Map ? j['boiler'] as Map : const {};
    final a = j['allgemein'] is Map ? j['allgemein'] as Map : const {};
    final w = j['wohnungen'] is Map ? j['wohnungen'] as Map : const {};
    final u = j['ueberschuss'] is Map ? j['ueberschuss'] as Map : const {};
    final h = j['today'] is Map ? j['today'] as Map : const {};
    double? wh(Object? v) => _zahl(v) == null ? null : _zahl(v)! / 1000;
    return SolarLage(
      produktionW: _zahl(j['production_w']) ?? 0,
      netzW: _zahl(j['grid_w']) ?? 0,
      verbrauchW: _zahl(j['consumption_w']) ?? 0,
      eigenProzent: (_zahl(j['self_pct']) ?? 0).round(),
      wohnungenW: w.isEmpty ? null : _zahl(w['power_w']),
      allgemeinW: a.isEmpty ? null : _zahl(a['power_w']),
      boilerW: b.isEmpty ? null : _zahl(b['power_w']),
      boilerProzent: b.isEmpty ? null : _zahl(b['percent']),
      ueberschussW: u.isEmpty ? null : _zahl(u['power_w']),
      heuteProduktionKwh: wh(h['production_wh']),
      heuteEinspeisungKwh: wh(h['feed_in_wh']),
      quelle: (j['production_source'] ?? j['grid_source']) as String?,
      stand: _zeit(j['ts']),
    );
  }

  /// Neue Werte aus MQTT (`energy/<anlage>/solar/<feld>`); die Aufteilung
  /// (Wohnungen, Boiler …) bleibt aus der letzten HTTP-Abfrage.
  SolarLage mitMqtt({double? produktionW, double? netzW, String? quelle, DateTime? stand}) {
    final p = produktionW ?? this.produktionW, n = netzW ?? this.netzW;
    final v = (p + n).clamp(0, double.infinity).toDouble();
    return SolarLage(
      produktionW: p,
      netzW: n,
      verbrauchW: v,
      eigenProzent: p > 0 ? ((p - (n < 0 ? -n : 0)) / p * 100).round().clamp(0, 100) : 0,
      wohnungenW: wohnungenW,
      allgemeinW: allgemeinW,
      boilerW: boilerW,
      boilerProzent: boilerProzent,
      ueberschussW: ueberschussW,
      heuteProduktionKwh: heuteProduktionKwh,
      heuteEinspeisungKwh: heuteEinspeisungKwh,
      quelle: quelle ?? this.quelle,
      stand: stand ?? this.stand,
    );
  }
}

/// Zeitreihe (`/api/energy/reihe/:id`) als Messreihe der Basis.
Messreihe reiheLesen(Object? j, {required String titel}) {
  if (j is! Map) return Messreihe(titel: titel, punkte: const []);
  final einheit = _text(j['einheit'], 'W');
  return Messreihe(
    titel: titel,
    einheit: einheit,
    nachkommastellen: einheit == 'kWh' ? 2 : 0,
    punkte: [
      for (final p in (j['punkte'] as List? ?? const []))
        if (p is Map && _zeit(p['t']) != null) Messpunkt(_zeit(p['t'])!, _zahl(p['v'])),
    ],
  );
}

/// Zeitraeume fuer den Verlauf (wie „Mein Zähler“: Tag, Woche, Monat, Jahr).
class Spanne {
  const Spanne(this.titel, this.dauer, this.raster, this.wert, this.lang);
  final String titel;
  final Duration dauer;

  /// Raster der Reihe: `5m` (Leistung), `1h`/`1d` (Verbrauch je Stunde/Tag).
  final String raster;
  final String wert;
  final String lang;

  bool get balken => wert == 'verbrauch';

  static const tag = Spanne('Tag', Duration(hours: 24), '5m', 'leistung', 'Leistung der letzten 24 Stunden');
  static const woche = Spanne('Woche', Duration(days: 7), '1d', 'verbrauch', 'Verbrauch je Tag, letzte 7 Tage');
  static const monat = Spanne('Monat', Duration(days: 30), '1d', 'verbrauch', 'Verbrauch je Tag, letzte 30 Tage');
  static const jahr = Spanne('Jahr', Duration(days: 365), '1d', 'verbrauch', 'Verbrauch je Tag, letztes Jahr');
  static const alle = [tag, woche, monat, jahr];
}

/// Prognose aus 30 Tagen (`/api/energy/projection/:id`).
class Prognose {
  const Prognose({this.tage = 0, this.schnittTagKwh, this.monatKwh, this.jahrKwh, this.monatChf, this.jahrChf});
  final int tage;
  final double? schnittTagKwh;
  final double? monatKwh;
  final double? jahrKwh;
  final double? monatChf;
  final double? jahrChf;

  factory Prognose.json(Map<String, dynamic> j) => Prognose(
    tage: (_zahl(j['days_analyzed']) ?? 0).round(),
    schnittTagKwh: _zahl(j['avg_daily_kwh']),
    monatKwh: _zahl(j['projected_monthly_kwh']),
    jahrKwh: _zahl(j['projected_yearly_kwh']),
    monatChf: _zahl(j['projected_monthly_cost']),
    jahrChf: _zahl(j['projected_yearly_cost']),
  );
}

// ─── Texte ──────────────────────────────────────────────────────────

String _ch(double v, int stellen) {
  final s = v.toStringAsFixed(stellen);
  final teile = s.split('.');
  final ganz = teile[0].replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}’');
  return teile.length > 1 ? '$ganz.${teile[1]}' : ganz;
}

/// 812 W, 1.25 kW.
String leistungText(double? w) {
  if (w == null || !w.isFinite) return '–';
  final a = w.abs();
  if (a >= 10000) return '${_ch(w / 1000, 1)} kW';
  if (a >= 1000) return '${_ch(w / 1000, 2)} kW';
  return '${_ch(w, 0)} W';
}

/// 10.4 kWh (unter 10 mit zwei Stellen).
String kwhText(double? kwh) {
  if (kwh == null || !kwh.isFinite) return '–';
  return '${_ch(kwh, kwh.abs() >= 100 ? 0 : (kwh.abs() >= 10 ? 1 : 2))} kWh';
}

/// CHF 2.40
String chfText(double? chf) => chf == null || !chf.isFinite ? '–' : 'CHF ${_ch(chf, 2)}';

/// 42 %
String prozentText(double? anteil) => anteil == null ? '–' : '${(anteil * 100).round()} %';

/// „Haus 9“ aus `r9` (MEG/STWEG-Gruppen bleiben, wie sie sind).
String hausText(String? haus) {
  if (haus == null || haus.isEmpty) return 'Ohne Haus';
  final m = RegExp(r'^r(\d+)$').firstMatch(haus);
  if (m != null) return 'Rosenweg ${m[1]}';
  final s = RegExp(r'^stweg(\d+)$').firstMatch(haus);
  if (s != null) return 'STWEG ${s[1]}';
  return haus.toUpperCase();
}

/// Zeilen der CSV-Datei (Semikolon wie die Web-Seite, fuer Excel CH).
String csvAus(String zaehlerName, Messreihe verbrauch, Tarif tarif) {
  final b = StringBuffer('Datum;Verbrauch (kWh);geschätzte Kosten (CHF)\r\n');
  for (final p in verbrauch.punkte) {
    final d = p.zeit;
    final tag = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final v = p.wert;
    final k = tarif.kosten(v);
    b.write('$tag;${v == null ? '' : v.toStringAsFixed(3)};${k == null ? '' : k.toStringAsFixed(2)}\r\n');
  }
  return b.toString();
}

/// Dateiname fuer den Export, ohne Sonderzeichen.
String csvName(String zaehlerId, DateTime von, DateTime bis) {
  String d(DateTime x) => '${x.year}${x.month.toString().padLeft(2, '0')}${x.day.toString().padLeft(2, '0')}';
  final id = zaehlerId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
  return 'energie-$id-${d(von)}-${d(bis)}.csv';
}
