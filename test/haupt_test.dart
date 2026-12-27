// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';
import 'package:rosenweg_energie/abfrage.dart';
import 'package:rosenweg_energie/app.dart';
import 'package:rosenweg_energie/attrappe.dart';
import 'package:rosenweg_energie/seiten/haupt.dart';
import 'package:rosenweg_energie/seiten/ohne_anmeldung.dart';
import 'package:rosenweg_energie/zustand.dart';

void main() {
  setUpAll(() {
    Protokoll.nurKonsole = true;
    // Desktop-Weg (wie die Tests der Basis): Abmelden ohne Kanal zu Android
    RosenwegPlattform.plattformFuerTests = TargetPlatform.linux;
  });
  tearDownAll(() => RosenwegPlattform.plattformFuerTests = null);
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    Benachrichtigung.attrappe = [];
  });

  Future<(RosenwegSitzung, Attrappe)> zeigen(
    WidgetTester t, {
    AttrappeRolle rolle = AttrappeRolle.bewohner,
    bool geteilt = false,
  }) async {
    t.view.physicalSize = const Size(412, 900) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final a = Attrappe(rolle: rolle);
    final s = RosenwegSitzung(appAngaben, transport: a);
    await s.starten();
    s.geteiltesTelefon = geteilt;
    await t.pumpWidget(
      RosenwegRahmen(
        sitzung: s,
        inhalt: (_) => Haupt(sitzung: s, echtzeit: a.echtzeit()),
      ),
    );
    await t.pumpAndSettle();
    return (s, a);
  }

  Future<void> ende(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('Bewohner: eigener Zaehler gross, Solar, Mehr ohne Technik', (t) async {
    final (s, _) = await zeigen(t);
    expect(find.text('Wohnung EG links'), findsOneWidget);
    expect(find.text('812 W'), findsOneWidget);
    expect(find.text('CHF 1.56'), findsOneWidget);
    expect(find.textContaining('Zähler der STWEG'), findsNothing);
    expect(find.text('Solar'), findsOneWidget);
    expect(s.farbe.value, RosenwegGruppe.bewohner);

    await t.tap(find.text('Mehr'));
    await t.pumpAndSettle();
    expect(find.text('Zähler vergleichen'), findsOneWidget);
    expect(find.text('Verbrauch als CSV'), findsOneWidget);
    expect(find.text('Zähler-Technik'), findsNothing);
    expect(find.text('Zähler verwalten'), findsNothing);

    await t.tap(find.text('Solar'));
    await t.pumpAndSettle();
    expect(find.text('Solaranlage Rosenweg 9'), findsOneWidget);
    expect(find.text('3.92 kW'), findsOneWidget);
    expect(find.text('Boiler (Heizstab)'), findsOneWidget);
    await ende(t);
  });

  testWidgets('Zaehler oeffnen: Verlauf, Prognose, Mehr mit Messwerten', (t) async {
    await zeigen(t);
    await t.tap(find.text('Wohnung EG links'));
    await t.pumpAndSettle();
    expect(find.text('Leistung jetzt'), findsOneWidget);
    expect(find.text('Verlauf'), findsOneWidget);
    await t.tap(find.text('Woche'));
    await t.pumpAndSettle();
    expect(find.text('Verbrauch je Tag, letzte 7 Tage'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Mehr'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('Prognose'), findsOneWidget);
    await t.tap(find.text('Mehr'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Phasen und Messwerte'));
    await t.pumpAndSettle();
    await t.tap(find.text('Phasen und Messwerte'));
    await t.pumpAndSettle();
    expect(find.text('Phasenverteilung'), findsOneWidget);
    expect(find.text('18234.52 kWh'), findsOneWidget);
    await ende(t);
  });

  testWidgets('Verwaltung: STWEG-Zaehler, Warnung, Zaehler-Technik, blau', (t) async {
    final (s, _) = await zeigen(t, rolle: AttrappeRolle.verwaltung);
    expect(find.text('Zähler „Wohnung 1. OG links“ ist offline'), findsOneWidget);
    expect(find.textContaining('Rosenweg 9 · Zähler der STWEG'), findsOneWidget);
    await t.pumpAndSettle();
    expect(s.farbe.value, RosenwegGruppe.verwaltung);
    await t.tap(find.text('Mehr'));
    await t.pumpAndSettle();
    expect(find.text('Zähler-Technik'), findsOneWidget);
    expect(find.text('Zähler verwalten'), findsNothing);
    await t.tap(find.text('Zähler-Technik'));
    await t.pumpAndSettle();
    expect(find.textContaining('1 offline'), findsOneWidget);
    expect(find.textContaining('Live-Werte fremder Wohnungen sind verborgen'), findsOneWidget);
    await ende(t);
  });

  testWidgets('Technik: Zaehler verwalten, gruen; geteiltes Telefon mit denselben Rechten', (t) async {
    final (s, _) = await zeigen(t, rolle: AttrappeRolle.technik);
    expect(s.farbe.value, RosenwegGruppe.technik);
    await t.tap(find.text('Mehr'));
    await t.pumpAndSettle();
    await t.tap(find.text('Zähler verwalten'));
    await t.pumpAndSettle();
    expect(find.text('Neuer Zähler'), findsOneWidget);
    await t.tap(find.text('Wohnung EG links'));
    await t.pumpAndSettle();
    expect(find.text('Verbindung testen'), findsOneWidget);
    expect(find.text('Wer diesen Zähler sieht'), findsOneWidget);
    await ende(t);

    await zeigen(t, rolle: AttrappeRolle.technik, geteilt: true);
    await t.tap(find.text('Mehr'));
    await t.pumpAndSettle();
    expect(find.text('Zähler verwalten'), findsOneWidget);
    expect(find.text('Zähler-Technik'), findsOneWidget);
    expect(find.textContaining('keine Zählerverwaltung'), findsNothing);
    await ende(t);
  });

  testWidgets('geteiltes Telefon ohne Person: nur die Solaranlage', (t) async {
    t.view.physicalSize = const Size(412, 900) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final a = Attrappe()..erzwungen['GET /api/energy/uebersicht'] = (status: 401, json: {'error': 'Nicht angemeldet'});
    final s = RosenwegSitzung(appAngaben, transport: a);
    await s.starten();
    s.geteiltesTelefon = true;
    await t.pumpWidget(
      RosenwegRahmen(
        sitzung: s,
        inhalt: (_) => Haupt(sitzung: s, echtzeit: a.echtzeit()),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Solaranlage Rosenweg 9'), findsOneWidget);
    await t.scrollUntilVisible(
      find.textContaining('Mit Ihrer Karte am Telefon anmelden'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.textContaining('Mit Ihrer Karte am Telefon anmelden'), findsOneWidget);
    expect(find.text('Wohnung EG links'), findsNothing);
    expect(find.text('Mehr'), findsNothing);
    await ende(t);
  });

  testWidgets('ohne Anmeldung, Play-Build: „Vorführung ansehen“ unter Anmelden', (t) async {
    final a = Attrappe();
    final s = RosenwegSitzung(appAngaben, transport: a);
    final v = RosenwegVorfuehrung(transport: Attrappe.new, immer: true);
    await t.pumpWidget(
      MaterialApp(
        home: OhneAnmeldung(
          sitzung: s,
          api: RosenwegApi(a),
          vorfuehrung: v,
          inhalt: (_) => const Text('Inhalt der Vorführung'),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Vorführung ansehen'), findsOneWidget);
    expect(find.text(v.hinweis), findsOneWidget);
    await ende(t);
  });

  testWidgets('ohne Anmeldung ohne Vorführung: kein Knopf', (t) async {
    final a = Attrappe();
    final s = RosenwegSitzung(appAngaben, transport: a);
    await t.pumpWidget(
      MaterialApp(
        home: OhneAnmeldung(sitzung: s, api: RosenwegApi(a)),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Vorführung ansehen'), findsNothing);
    await ende(t);
  });

  testWidgets('ohne Anmeldung: Solaranlage und Anmelden', (t) async {
    final a = Attrappe();
    final s = RosenwegSitzung(appAngaben, transport: a);
    var gewuenscht = false;
    s.addListener(() => gewuenscht = s.anmeldungGewuenscht);
    await t.pumpWidget(
      MaterialApp(
        home: OhneAnmeldung(sitzung: s, api: RosenwegApi(a)),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Solaranlage Rosenweg 9'), findsOneWidget);
    expect(find.text('Wohin der Strom geht'), findsOneWidget);
    expect(find.textContaining('Solartarif 20.0 Rp./kWh'), findsOneWidget);
    await t.tap(find.text('Anmelden').first); // oben in der Leiste
    await t.pump();
    expect(gewuenscht, isTrue);
    expect(a.anfragen.where((x) => x.pfad.contains('/api/mqtt')), isEmpty, reason: 'ohne Anmeldung kein MQTT-Zugang');
    await ende(t);
  });

  test('Abmelden widerruft den MQTT-Zugang', () async {
    final a = Attrappe();
    final s = RosenwegSitzung(appAngaben, transport: a);
    await s.starten();
    final zugang = MqttZugang.ueberApi(s.api);
    final z = EnergieZustand(s, echtzeit: a.echtzeit(), zugang: zugang);
    await zugang.holen();
    await s.abmelden();
    expect(a.anfragen.map((x) => '${x.methode} ${x.pfad}'), contains('DELETE /api/mqtt/token'));
    expect(a.anfragen.last.koerper, {'token': 'rwmqtt_attrappe'});
    z.dispose();
  });

  test('Abfrage: Warnung einmal melden, beim ersten Lauf nur merken', () async {
    final a = Attrappe(rolle: AttrappeRolle.verwaltung);
    final s = RosenwegSitzung(appAngaben, transport: a);
    await s.starten();
    final sp = AppSpeicher.imSpeicher();
    final k = HintergrundKontext(sitzung: s, speicher: sp, imHintergrund: true);
    await energieAbfrage(k);
    expect(Benachrichtigung.attrappe, isEmpty);
    await sp.schreiben('neuigkeiten:warnungen', <String, String>{});
    await energieAbfrage(k);
    final b = Benachrichtigung.attrappe!.single;
    expect(b.titel, 'Zähler offline');
    expect(b.ziel, 'zaehler/r9-1og1');
    await energieAbfrage(k);
    expect(Benachrichtigung.attrappe!.length, 1, reason: 'nichts doppelt');
    // eine Warnung, die der Server nicht mehr nennt, verschwindet; die andere bleibt
    await k.meldungen('warnungen').zeigen(schluessel: 'warnung-vorbei', titel: 'Vorbei', text: '');
    await energieAbfrage(k);
    expect(Benachrichtigung.attrappe!.map((x) => x.titel), ['Zähler offline']);
  });

  test('Abfrage: jede neue Heizstab-Meldung einmal, ohne die Warnung zu stoeren', () async {
    final jetzt = DateTime.utc(2026, 12, 16, 12);
    final a = Attrappe(rolle: AttrappeRolle.bewohner, mitHeizstab: true, jetzt: jetzt);
    final s = RosenwegSitzung(appAngaben, transport: a);
    await s.starten();
    final sp = AppSpeicher.imSpeicher();
    final k = HintergrundKontext(sitzung: s, speicher: sp, imHintergrund: true);
    Map<String, dynamic> meldung(int min, String text, String ereignis, int stufe) => {
      'zaehler': 'r9-heizstab',
      'name': 'Heizstab',
      'art': 'regelung',
      'seit': jetzt.subtract(Duration(minutes: min)).toIso8601String(),
      'text': text,
      'eigen': true,
      'aktiv': stufe > 0,
      'ereignis': ereignis,
      'stufe': stufe,
      'wert_w': stufe * 30,
    };
    a.regelung = meldung(5, 'Heizstab ein: 35 % · 1.1 kW', 'ein', 35);
    await energieAbfrage(k, jetzt: jetzt);
    expect(Benachrichtigung.attrappe, isEmpty, reason: 'erster Lauf: nur merken');
    // gleiche Id: die neue Meldung ersetzt die vorige im System
    final gezeigt = <String>[];
    Future<void> lauf() async {
      Benachrichtigung.attrappe = [];
      await energieAbfrage(k, jetzt: jetzt);
      for (final b in Benachrichtigung.attrappe!) {
        expect(b.titel, 'Heizstab');
        expect(b.ziel, 'zaehler/r9-heizstab');
        gezeigt.add(b.text);
      }
    }

    a.regelung = meldung(3, 'Heizstab 35 % → 40 % · 1.3 kW', 'stufe', 40);
    await lauf();
    a.regelung = meldung(1, 'Heizstab aus', 'aus', 0);
    await lauf();
    await lauf();
    expect(gezeigt, ['Heizstab 35 % → 40 % · 1.3 kW', 'Heizstab aus'], reason: 'jede neue einmal');

    // erster Stand nach dem Einrichten und alte Meldungen nicht
    a.regelung = {...meldung(0, 'Heizstab aus', 'aus', 0), 'ereignis': null};
    await lauf();
    a.regelung = meldung(180, 'Heizstab ein: 35 % · 1.1 kW', 'ein', 35);
    await lauf();
    expect(gezeigt.length, 2);
  });

  testWidgets('Heizstab: Stand auf der Karte und im Zaehler, keine Warnung', (t) async {
    t.view.physicalSize = const Size(412, 900) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final a = Attrappe(mitHeizstab: true);
    final s = RosenwegSitzung(appAngaben, transport: a);
    await s.starten();
    await t.pumpWidget(
      RosenwegRahmen(
        sitzung: s,
        inhalt: (_) => Haupt(sitzung: s, echtzeit: a.echtzeit()),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('40 % · 1.3 kW'), findsOneWidget);
    expect(find.text('Heizstab 35 % → 40 % · 1.3 kW'), findsNothing, reason: 'nicht in der Warnleiste');
    await t.tap(find.text('40 % · 1.3 kW'));
    await t.pumpAndSettle();
    expect(find.text('Heizstab: 40 % · 1.3 kW'), findsOneWidget);
    await ende(t);
  });
}
