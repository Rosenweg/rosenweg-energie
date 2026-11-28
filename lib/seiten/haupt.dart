// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../abfrage.dart';
import '../zustand.dart';
import 'mehr.dart';
import 'solar.dart';
import 'strom.dart';
import 'zaehler.dart';

/// Die App nach der Anmeldung: „Strom“ (eigene Zaehler, wie „Mein Zähler“),
/// „Solar“ (nur mit Zaehler im Haus der Anlage, Entscheid E6) und „Mehr“
/// (Vergleich, CSV, je nach Recht Zaehler-Technik und Verwaltung).
/// Am Handy unten, ab 840 px als Leiste links.
class Haupt extends StatefulWidget {
  const Haupt({super.key, required this.sitzung, this.echtzeit, this.hintergrund});
  final RosenwegSitzung sitzung;

  /// Fuer Tests und die Attrappe; sonst der Broker der Anlage.
  final EchtzeitQuelle? echtzeit;

  /// Abfrage im Hintergrund beim System anmelden (main.dart); null in Tests.
  final Future<void> Function()? hintergrund;

  @override
  State<Haupt> createState() => _HauptZustand();
}

class _HauptZustand extends State<Haupt> {
  late final EnergieZustand _z = EnergieZustand(widget.sitzung, echtzeit: widget.echtzeit);
  final _abos = <StreamSubscription<Object>>[];
  String? _zielZaehler;

  @override
  void initState() {
    super.initState();
    _z.addListener(_zielPruefen);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.sitzung.rechte.laden().ignore();
      _z.laden();
      if (widget.hintergrund != null) _benachrichtigungen();
    });
  }

  /// Benachrichtigungen (Zaehler offline, hoher Verbrauch): einrichten,
  /// Abfrage im Hintergrund anmelden, beim ersten Mal um Erlaubnis fragen.
  /// Nie auf geteilten Telefonen (wechselnde Personen).
  Future<void> _benachrichtigungen() async {
    if (widget.sitzung.geteiltesTelefon) return;
    try {
      await Benachrichtigung.einrichten(widget.sitzung.app);
      _abos.add(Benachrichtigung.angetippt.listen(_ziel));
      final z = await Benachrichtigung.startZiel();
      if (z != null) _ziel(z);
      await widget.hintergrund?.call();
      final sp = await AppSpeicher.app();
      if (await sp.lesen('erlaubnis-gefragt') != true) {
        await sp.schreiben('erlaubnis-gefragt', true);
        await Benachrichtigung.erlaubnisFragen();
      }
    } catch (e) {
      Protokoll.schreiben('Benachrichtigungen', e);
    }
  }

  /// Ziel einer Benachrichtigung: `zaehler/<id>`.
  void _ziel(String ziel) {
    final t = ziel.split('/');
    if (t.length == 2 && t.first == 'zaehler') {
      _zielZaehler = t[1];
      _zielPruefen();
    }
  }

  void _zielPruefen() {
    final id = _zielZaehler, u = _z.uebersicht;
    if (id == null || u == null || !mounted) return;
    _zielZaehler = null;
    for (final z in u.zaehler) {
      if (z.id != id) continue;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ZaehlerSeite(api: _z.api, live: _z.live, zaehler: z, tarif: u.tarifFuer(z.haus)),
        ),
      );
    }
  }

  Future<void> _beimOeffnen() async {
    await _z.auffrischen();
    // Am Computer gibt es keine Abfrage des Systems: Benachrichtigungen, solange die App laeuft
    if (!widget.sitzung.geteiltesTelefon && !HintergrundAbfrage.vomSystem && widget.hintergrund != null) {
      await HintergrundAbfrage.einmal(widget.sitzung.app, energieAbfrage, sitzung: widget.sitzung);
    }
  }

  @override
  void dispose() {
    for (final a in _abos) {
      a.cancel();
    }
    _z.removeListener(_zielPruefen);
    _z.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.sitzung;
    return BeimOeffnen(
      pruefen: _beimOeffnen,
      alle: const Duration(minutes: 5),
      child: ListenableBuilder(
        listenable: _z,
        builder: (context, _) {
          final logo = Padding(
            padding: const EdgeInsets.all(10),
            child: FarbLogo(sitzung: s, klein: true),
          );
          if (_z.niemand) {
            final a = _z.offeneAnlagen;
            return RosenwegGeruest(
              titel: Text(s.app.name),
              logo: logo,
              aktionen: [_Menue(sitzung: s)],
              inhalt: a.isEmpty
                  ? const Center(child: Hinweis('Mit deiner Karte am Telefon anmelden, dann siehst du deinen Zähler.'))
                  : SolarAnsicht(
                      anlage: a.first,
                      live: _z.live,
                      unten: const Hinweis(
                        'Mit deiner Karte am Telefon anmelden, dann siehst du hier auch deinen Zähler.',
                      ),
                    ),
            );
          }
          final u = _z.uebersicht;
          final solar = u?.eigeneAnlagen ?? const [];
          return RosenwegGeruest(
            titel: Text(s.app.name),
            logo: logo,
            aktionen: [_Menue(sitzung: s)],
            ziele: [
              GeruestZiel(
                titel: 'Strom',
                symbol: Icons.bolt_outlined,
                gewaehltSymbol: Icons.bolt,
                seite: (_) => StromSeite(zustand: _z),
              ),
              if (solar.isNotEmpty)
                GeruestZiel(
                  titel: 'Solar',
                  symbol: Icons.wb_sunny_outlined,
                  gewaehltSymbol: Icons.wb_sunny,
                  seite: (_) => SolarAnsicht(anlage: solar.first, live: _z.live, tarif: u!.tarifFuer(solar.first.haus)),
                ),
              GeruestZiel(
                titel: 'Mehr',
                symbol: Icons.more_horiz,
                gewaehltSymbol: Icons.more_horiz,
                seite: (_) => MehrSeite(zustand: _z),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Menue oben rechts: Anmeldung (echter Stand, "Nach Updates suchen"),
/// Ueber, Abmelden (nicht auf geteilten Telefonen – dort meldet Rosenweg
/// Geraet ab). Abmelden widerruft den MQTT-Zugang ([EnergieZustand]).
class _Menue extends StatelessWidget {
  const _Menue({required this.sitzung});
  final RosenwegSitzung sitzung;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: 'Menü',
    onSelected: (w) async {
      switch (w) {
        case 'anmeldung':
          await zeigeAnmeldung(context, sitzung);
        case 'ueber':
          await zeigeUeber(context, sitzung.app);
        case 'abmelden':
          if (await frage(context, 'Abmelden?', 'Danach siehst du nur noch die Solaranlage.', ja: 'Abmelden')) {
            await HintergrundAbfrage.abmelden(sitzung.app);
            await sitzung.abmelden();
          }
      }
    },
    itemBuilder: (_) => [
      PopupMenuItem(value: 'anmeldung', child: Text('Anmeldung: ${sitzung.name ?? 'angemeldet'}')),
      PopupMenuItem(value: 'ueber', child: Text('Über ${sitzung.app.name}')),
      if (!sitzung.geteiltesTelefon) const PopupMenuItem(value: 'abmelden', child: Text('Abmelden')),
    ],
  );
}
