// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../daten.dart';
import '../energie_api.dart';
import '../live.dart';
import 'solar.dart';

/// Ohne Anmeldung: die Solaranlage (offene Daten, Entscheid E3) und der
/// Knopf zum Anmelden fuer den eigenen Zaehler. Live per HTTP (der Broker
/// verlangt eine Anmeldung).
class OhneAnmeldung extends StatefulWidget {
  const OhneAnmeldung({super.key, required this.sitzung, this.api, this.vorfuehrung, this.inhalt});
  final RosenwegSitzung sitzung;

  /// Play-Build: „Vorführung ansehen“ unter „Anmelden“ (rosenweg_basis
  /// docs/vorfuehrung.md, Apps mit eigenem Teil ohne Anmeldung); null = keiner.
  final RosenwegVorfuehrung? vorfuehrung;

  /// Inhalt der Vorfuehrung (wie angemeldet).
  final Widget Function(RosenwegSitzung sitzung)? inhalt;

  /// Fuer Tests; sonst die API der Sitzung (ohne Token).
  final RosenwegApi? api;

  @override
  State<OhneAnmeldung> createState() => _OhneAnmeldungZustand();
}

class _OhneAnmeldungZustand extends State<OhneAnmeldung> {
  late final _api = EnergieApi(widget.api ?? widget.sitzung.api);
  late final _live = EnergieLive(api: _api);
  late Future<(List<Anlage>, Map<String, Tarif>)> _anlagen = _laden();

  Future<(List<Anlage>, Map<String, Tarif>)> _laden() async {
    final a = await _api.anlagen();
    _live.anlagenSetzen(a);
    final tarife = <String, Tarif>{};
    for (final h in {for (final x in a) ?x.haus}) {
      try {
        tarife[h] = await _api.tarif(h);
      } catch (e) {
        Protokoll.schreiben('Energie: Tarif $h', e);
      }
    }
    return (a, tarife);
  }

  @override
  void dispose() {
    _live.dispose();
    super.dispose();
  }

  Widget _anmelden(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Ihr eigener Strom', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          const Text('Melden Sie sich an, dann sehen Sie Ihren Zähler: jetzt, heute, Verlauf und die geschätzten Kosten.'),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: widget.sitzung.anmeldungZeigen,
            icon: const Icon(Icons.login),
            label: const Text('Anmelden'),
          ),
        ],
      ),
    ),
  );

  /// Play-Build: „Vorführung ansehen“ zuoberst (fuer die Pruefung gut sichtbar).
  Widget? _vorfuehrung(BuildContext context) {
    final v = widget.vorfuehrung, inhalt = widget.inhalt;
    if (v == null || inhalt == null) return null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Ohne Konto ausprobieren', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(v.hinweis),
            const SizedBox(height: 12),
            VorfuehrungKnopf(app: widget.sitzung.app, vorfuehrung: v, inhalt: inhalt),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => RosenwegGeruest(
    titel: Text(widget.sitzung.app.name),
    logo: Padding(
      padding: const EdgeInsets.all(10),
      child: FarbLogo(sitzung: widget.sitzung, klein: true),
    ),
    aktionen: [
      TextButton.icon(
        onPressed: widget.sitzung.anmeldungZeigen,
        icon: const Icon(Icons.login),
        label: const Text('Anmelden'),
      ),
      // Vor der Anmeldung: Einstellungsseite ohne Sitzung (Updates, Über)
      IconButton(
        tooltip: 'Einstellungen',
        onPressed: () => zeigeEinstellungen(context, widget.sitzung.app),
        icon: const Icon(Icons.settings_outlined),
      ),
    ],
    inhalt: FutureBuilder<(List<Anlage>, Map<String, Tarif>)>(
      future: _anlagen,
      builder: (context, s) {
        if (s.hasError) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ?_vorfuehrung(context),
              FehlerAnzeige.aus(s.error!, nochmals: () => setState(() => _anlagen = _laden())),
              _anmelden(context),
            ],
          );
        }
        final d = s.data;
        if (d == null) return const LadeAnzeige(text: 'Lade Solaranlage …');
        final (anlagen, tarife) = d;
        if (anlagen.isEmpty) return ListView(padding: const EdgeInsets.all(16), children: [?_vorfuehrung(context), _anmelden(context)]);
        final a = anlagen.first;
        return SolarAnsicht(anlage: a, live: _live, tarif: tarife[a.haus], oben: _vorfuehrung(context), unten: _anmelden(context));
      },
    ),
  );
}
