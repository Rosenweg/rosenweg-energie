// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter_test/flutter_test.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';
import 'package:rosenweg_energie/app.dart';
import 'package:rosenweg_energie/attrappe.dart';
import 'package:rosenweg_energie/daten.dart';
import 'package:rosenweg_energie/energie_api.dart';

void main() {
  setUpAll(() => Protokoll.nurKonsole = true);

  test('Uebersicht lesen: Zaehler, Anlagen, Tarife, Rechte', () async {
    final api = EnergieApi(RosenwegApi(Attrappe(rolle: AttrappeRolle.verwaltung)));
    final u = await api.uebersicht();
    expect(u.zaehler.map((z) => z.id), containsAll(['r9-eg1', 'r9-allgemein', 'r9-eg2']));
    expect(u.persoenliche.map((z) => z.id), ['r9-eg1', 'r9-allgemein']);
    final eg1 = u.zaehler.first;
    expect(eg1.rolle, Rolle.eigen);
    expect(eg1.leistungW, 812);
    expect(eg1.mqtt, 'energy/r9/eg1');
    expect(eg1.heute.solarAnteil, closeTo(0.38, 0.01));
    expect(u.zaehler.firstWhere((z) => z.id == 'r9-1og1').online, isFalse);
    expect(u.eigeneAnlagen.single.id, 'r9');
    expect(u.tarifFuer('r9').quelle, 'zev');
    expect(u.tarifFuer('r13').hatPreis, isFalse, reason: 'ohne Tarif keine Kosten');
    expect(u.rechte.stwegSicht, [3]);
    expect(u.rechte.zaehlerTechnik, isTrue);
    expect(u.rechte.verwaltenLesen, isFalse);
    expect(u.warnungen.single.offline, isTrue);
  });

  test('Anlagen nur bei Zaehler im Haus (E6), nicht fest r9', () {
    final u = Uebersicht.json({
      'anlagen': [
        {'id': 'r9', 'name': 'Solaranlage Rosenweg 9', 'eigen': false},
        {'id': 'r13', 'name': 'Solaranlage Rosenweg 13', 'eigen': true},
      ],
      'rechte': {'anlagen_eigen': <String>[]},
    });
    expect(u.eigeneAnlagen.map((a) => a.id), ['r13']);
  });

  test('Kosten: Solaranteil zum Solartarif, ohne Solartarif zum Bezugspreis', () {
    const zev = Tarif(quelle: 'zev', bezug: 0.30, solar: 0.20);
    expect(zev.kosten(10, solarAnteil: 0.5), closeTo(2.5, 1e-9));
    const elcom = Tarif(quelle: 'elcom', bezug: 0.279);
    expect(elcom.kosten(10, solarAnteil: 0.5), closeTo(2.79, 1e-9));
    expect(const Tarif().kosten(10), isNull);
    expect(elcom.quelleText, contains('ElCom'));
  });

  test('Solar: HTTP-Aufteilung, MQTT-Werte darueber', () {
    final s = SolarLage.json(Attrappe().solarLive);
    expect(s.produktionW, 3920);
    expect(s.einspeisungW, 1840);
    expect(s.boilerProzent, 35);
    expect(s.eigenverbrauchHeuteKwh, closeTo(8.5, 1e-9));
    final m = s.mitMqtt(produktionW: 1000, netzW: 200);
    expect(m.verbrauchW, 1200);
    expect(m.bezugW, 200);
    expect(m.eigenProzent, 100);
    expect(m.boilerW, 600, reason: 'Aufteilung bleibt aus HTTP');
  });

  test('Texte', () {
    expect(leistungText(812), '812 W');
    expect(leistungText(1250), '1.25 kW');
    expect(leistungText(12345), '12.3 kW');
    expect(kwhText(6.4), '6.40 kWh');
    expect(kwhText(2591.5), '2’592 kWh');
    expect(chfText(631.2), 'CHF 631.20');
    expect(hausText('r9'), 'Rosenweg 9');
    expect(hausText('stweg3'), 'STWEG 3');
  });

  test('CSV: Semikolon, ein Tag je Zeile, Kosten nur mit Preis', () {
    final r = Messreihe(
      titel: 'Verbrauch',
      einheit: 'kWh',
      punkte: [Messpunkt(DateTime(2026, 11, 1), 5), Messpunkt(DateTime(2026, 11, 2), null)],
    );
    final csv = csvAus('EG', r, const Tarif(bezug: 0.3));
    expect(csv.split('\r\n'), [
      'Datum;Verbrauch (kWh);geschätzte Kosten (CHF)',
      '2026-11-01;5.000;1.50',
      '2026-11-02;;',
      '',
    ]);
    expect(csvName('r9-eg1', DateTime(2026, 11, 1), DateTime(2026, 11, 28)), 'energie-r9-eg1-20261101-20261128.csv');
  });

  test('Gruppenfarbe: Bewohner rot, STWEG-Sicht blau, energie-config gruen, Haus-9-Eigentuemer rot', () {
    Rechte r(List<String> g, Map<String, String> p) => Rechte.ausAuthMe({
      'user': {'groups': g, 'permissions': p},
    });
    expect(gruppeAusRechten(appAngaben, r(['r9-bewohner'], {'energie-monitor': 'read'})), RosenwegGruppe.bewohner);
    expect(
      gruppeAusRechten(appAngaben, r(['r9-eigentuemer'], {'energie-monitor': 'read', 'zaehler-technik': 'read'})),
      RosenwegGruppe.bewohner,
    );
    expect(
      gruppeAusRechten(appAngaben, r(['stweg3-ausschuss'], {})),
      RosenwegGruppe.bewohner,
      reason: 'ohne STWEG-Sicht',
    );
    expect(gruppeAusRechten(appAngaben, r(['stweg3-ausschuss'], {'energie-stweg': 'read'})), RosenwegGruppe.verwaltung);
    expect(gruppeAusRechten(appAngaben, r(['x'], {'energie-config': 'read'})), RosenwegGruppe.technik);
    expect(gruppeAusRechten(appAngaben, r(['Präsident'], {})), RosenwegGruppe.technik);
  });

  test('Heizstab-Regelung: mit ?mit=regelung, nicht in der Warnleiste', () async {
    final a = Attrappe(rolle: AttrappeRolle.verwaltung, mitHeizstab: true);
    final u = await EnergieApi(RosenwegApi(a)).uebersicht();
    expect(a.anfragen.last.pfad, '/api/energy/uebersicht?mit=regelung');
    expect(u.warnungen.single.offline, isTrue, reason: 'Regelung ist keine Warnung');
    final r = u.regelungen.single;
    expect(u.regelungFuer('r9-heizstab'), same(r));
    expect(u.regelungFuer('r9-eg1'), isNull);
    expect(r.regelung, isTrue);
    expect(r.stand, '40 % · 1.3 kW');
    expect(r.titel, 'Heizstab');
    expect(r.meldung, 'Heizstab 35 % → 40 % · 1.3 kW');
    expect(r.vergleichswert, r.seitRoh);
    final w = await EnergieApi(RosenwegApi(a)).warnungen();
    expect(a.anfragen.last.pfad, '/api/energy/warnungen?mit=regelung');
    expect(w.map((x) => x.art), ['offline', 'regelung']);
  });

  test('Warnung: Vergleichswert und Titel je Art', () {
    Warnung w(Map<String, dynamic> j) => Warnung.json({'zaehler': 'z', 'name': 'EG links', ...j});
    final hoch = w({'art': 'hoch', 'seit': '2026-12-16T10:00:00.000Z', 'text': 'Hoher Verbrauch: 4200 W'});
    expect(hoch.vergleichswert, 'aktiv', reason: 'offline/hoch unveraendert je Zaehler+Art');
    expect(hoch.titel, 'Hoher Verbrauch');
    expect(hoch.meldung, 'EG links: Hoher Verbrauch: 4200 W');
    expect(hoch.stand, isNull);
    final off = w({'art': 'offline', 'eigen': false});
    expect(off.vergleichswert, 'aktiv');
    expect(off.titel, 'Zähler offline');
    expect(w({'art': 'offline'}).titel, 'Dein Zähler ist offline');
    final ein = w({
      'art': 'regelung',
      'seit': '2026-12-16T10:05:00.000Z',
      'text': 'Heizstab ein: 35 % · 1.1 kW',
      'aktiv': true,
      'ereignis': 'ein',
      'stufe': 35,
      'prozent': 37,
      'wert_w': 1100,
    });
    expect(ein.vergleichswert, '2026-12-16T10:05:00.000Z');
    expect(ein.stand, '35 % · 1.1 kW');
    final aus = w({
      'art': 'regelung',
      'seit': '2026-12-16T11:00:00.000Z',
      'text': 'Heizstab aus',
      'aktiv': false,
      'ereignis': 'aus',
      'stufe': 0,
      'wert_w': 0,
    });
    expect(aus.vergleichswert, isNot(ein.vergleichswert), reason: 'jede neue Meldung ist neu');
    expect(aus.stand, 'aus');
    expect(aus.meldung, 'Heizstab aus');
  });
}
