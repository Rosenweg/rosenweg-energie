// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/material.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';
import 'package:url_launcher/url_launcher.dart';

import '../daten.dart';
import '../zustand.dart';
import 'bausteine.dart';
import 'solar.dart';
import 'technik.dart';
import 'vergleich.dart';
import 'verwaltung.dart';
import 'zaehler.dart';

/// „Mehr“: was Bewohner selten brauchen (Vergleich, CSV), dazu je nach Recht
/// Zaehler-Technik und Zaehlerverwaltung – auf geteilten Telefonen nie
/// (Entscheid E7).
class MehrSeite extends StatelessWidget {
  const MehrSeite({super.key, required this.zustand});
  final EnergieZustand zustand;

  void _zeigen(BuildContext context, String titel, Widget seite) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(titel)),
        body: RosenwegInhalt(child: seite),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: zustand,
    builder: (context, _) {
      final u = zustand.uebersicht;
      if (u == null) return const LadeAnzeige();
      final geteilt = zustand.sitzung.geteiltesTelefon;
      final r = u.rechte;
      final eigeneAnlagen = u.eigeneAnlagen;
      final andereAnlagen = [
        for (final a in u.anlagen)
          if (!eigeneAnlagen.contains(a)) a,
      ];
      final mitZev = u.tarife.values.any((t) => t.quelle == 'zev');
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              children: [
                if (u.zaehler.length > 1)
                  ListTile(
                    leading: const Icon(Icons.stacked_bar_chart),
                    title: const Text('Zähler vergleichen'),
                    subtitle: const Text('Verbrauch mehrerer Zähler im gleichen Zeitraum'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _zeigen(context, 'Vergleich', VergleichSeite(api: zustand.api, zaehler: u.zaehler)),
                  ),
                if (u.zaehler.isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.download_outlined),
                    title: const Text('Verbrauch als CSV'),
                    subtitle: const Text('Verbrauch je Tag, für Excel'),
                    onTap: () async {
                      final z = u.zaehler.length == 1 ? u.zaehler.first : await _zaehlerWaehlen(context, u.zaehler);
                      if (z != null && context.mounted) await csvExport(context, zustand.api, z, u.tarifFuer(z.haus));
                    },
                  ),
                for (final a in andereAnlagen)
                  ListTile(
                    leading: const Icon(Icons.solar_power_outlined),
                    title: Text(a.name),
                    subtitle: const Text('Produktion und Verbrauch live'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _zeigen(
                      context,
                      a.name,
                      SolarAnsicht(anlage: a, live: zustand.live, tarif: a.haus == null ? null : u.tarife[a.haus]),
                    ),
                  ),
                if (mitZev)
                  ListTile(
                    leading: const Icon(Icons.receipt_long_outlined),
                    title: const Text('Rechnungen'),
                    subtitle: const Text('Verbindlich ist die Rechnung in Rosenweg ZEV'),
                    trailing: const Icon(Icons.open_in_new),
                    onTap: () => launchUrl(zevRechnungen, mode: LaunchMode.externalApplication),
                  ),
              ],
            ),
          ),
          if (!geteilt && (r.zaehlerTechnik || r.verwaltenLesen)) ...[
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  if (r.zaehlerTechnik)
                    ListTile(
                      leading: const Icon(Icons.monitor_heart_outlined),
                      title: const Text('Zähler-Technik'),
                      subtitle: Text(
                        r.technik == 'voll' ? 'Status aller Zähler mit Technikfeldern' : 'Status aller Zähler',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _zeigen(context, 'Zähler-Technik', TechnikSeite(api: zustand.api)),
                    ),
                  if (r.verwaltenLesen)
                    ListTile(
                      leading: const Icon(Icons.settings_outlined),
                      title: const Text('Zähler verwalten'),
                      subtitle: Text(
                        r.verwaltenSchreiben
                            ? 'Zähler, Tarife und Zuordnungen'
                            : 'Zähler, Tarife und Zuordnungen (nur ansehen)',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => VerwaltungSeite(api: zustand.api, schreiben: r.verwaltenSchreiben),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (geteilt) ...[
            const SizedBox(height: 12),
            const Hinweis(
              'Auf geteilten Telefonen gibt es keine Zählerverwaltung. Dafür die App am eigenen Gerät oder an einer Station öffnen.',
            ),
          ],
        ],
      );
    },
  );
}

Future<Zaehler?> _zaehlerWaehlen(BuildContext context, List<Zaehler> zaehler) => showDialog<Zaehler>(
  context: context,
  builder: (c) => SimpleDialog(
    title: const Text('Welcher Zähler?'),
    children: [for (final z in zaehler) SimpleDialogOption(onPressed: () => Navigator.pop(c, z), child: Text(z.name))],
  ),
);
