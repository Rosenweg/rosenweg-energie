// SPDX-License-Identifier: GPL-3.0-or-later
//
// Bildschirmfotos mit den Vorfuehrdaten (Attrappe), nur auf Wunsch:
//   RW_FOTO=$HOME/Downloads flutter test test/bildschirmfoto_test.dart
// Laedt Roboto und die Material-Symbole aus dem Flutter-SDK, sonst zeigen
// Widget-Tests nur Kaesten. Muster: rosenweg-profil.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';
import 'package:rosenweg_energie/app.dart';
import 'package:rosenweg_energie/attrappe.dart';
import 'package:rosenweg_energie/seiten/haupt.dart';
import 'package:rosenweg_energie/seiten/ohne_anmeldung.dart';

final ziel = Platform.environment['RW_FOTO'];

Future<void> schriften() async {
  final sdk = File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.parent.path;
  final ordner =
      ['$sdk/artifacts/material_fonts', '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts']
          .map(Directory.new)
          .firstWhere(
            (d) => d.existsSync(),
            orElse: () => Directory('/opt/homebrew/share/flutter/bin/cache/artifacts/material_fonts'),
          );
  Future<void> laden(String familie, List<String> dateien) async {
    final l = FontLoader(familie);
    for (final d in dateien) {
      l.addFont(Future.value(ByteData.sublistView(File('${ordner.path}/$d').readAsBytesSync())));
    }
    await l.load();
  }

  await laden('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']);
  await laden('MaterialIcons', ['MaterialIcons-Regular.otf']);
}

Future<void> foto(WidgetTester t, String datei) async {
  final rb = t.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
  final bild = await t.runAsync(() => rb.toImage(pixelRatio: 2));
  final png = await t.runAsync(() => bild!.toByteData(format: ui.ImageByteFormat.png));
  File('$ziel/$datei').writeAsBytesSync(png!.buffer.asUint8List());
}

void main() {
  setUpAll(() async {
    Protokoll.nurKonsole = true;
    if (ziel != null) await schriften();
  });

  Future<void> bilder(WidgetTester t) async {
    final c = t.element(find.byType(MaterialApp));
    for (final f in ['', '-verwaltung', '-technik']) {
      await t.runAsync(() => precacheImage(AssetImage('assets/logo/rosenweg-energie$f-512.png'), c));
      await t.runAsync(() => precacheImage(AssetImage('assets/logo/rosenweg-energie$f-klein.png'), c));
    }
    await t.pumpAndSettle();
  }

  Future<void> zeigen(
    WidgetTester t,
    Size groesse, {
    AttrappeRolle rolle = AttrappeRolle.bewohner,
    String? bereich,
  }) async {
    t.view.physicalSize = groesse * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final a = Attrappe(rolle: rolle);
    final s = RosenwegSitzung(appAngaben, transport: a);
    await s.starten();
    await t.pumpWidget(
      RepaintBoundary(
        key: UniqueKey(),
        child: RosenwegRahmen(
          sitzung: s,
          inhalt: (_) => Haupt(sitzung: s, echtzeit: a.echtzeit()),
        ),
      ),
    );
    await bilder(t);
    if (bereich != null) {
      await t.tap(find.text(bereich).last);
      await t.pumpAndSettle();
    }
  }

  Future<void> ohneAnmeldung(WidgetTester t, Size groesse) async {
    t.view.physicalSize = groesse * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final a = Attrappe();
    final s = RosenwegSitzung(appAngaben, transport: a);
    await t.pumpWidget(
      RepaintBoundary(
        key: UniqueKey(),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: rosenwegThema(Brightness.light, RosenwegGruppe.bewohner),
          home: OhneAnmeldung(sitzung: s, api: RosenwegApi(a)),
        ),
      ),
    );
    await bilder(t);
  }

  testWidgets('Fotos', (t) async {
    const handy = Size(412, 900), station = Size(1280, 800);
    await zeigen(t, handy);
    await foto(t, 'rosenweg-energie-handy.png');
    await t.tap(find.text('Wohnung EG links'));
    await t.pumpAndSettle();
    await foto(t, 'rosenweg-energie-zaehler.png');
    await zeigen(t, handy, bereich: 'Solar');
    await foto(t, 'rosenweg-energie-solar.png');
    await zeigen(t, handy, rolle: AttrappeRolle.verwaltung);
    await foto(t, 'rosenweg-energie-verwaltung.png');
    await zeigen(t, handy, rolle: AttrappeRolle.technik, bereich: 'Mehr');
    await foto(t, 'rosenweg-energie-technik-mehr.png');
    await t.tap(find.text('Zähler verwalten'));
    await t.pumpAndSettle();
    await foto(t, 'rosenweg-energie-verwalten.png');
    await zeigen(t, station);
    await foto(t, 'rosenweg-energie-station.png');
    await ohneAnmeldung(t, handy);
    await foto(t, 'rosenweg-energie-ohne-anmeldung.png');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }, skip: ziel == null);
}
