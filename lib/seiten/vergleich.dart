// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../daten.dart';
import '../energie_api.dart';

/// Verbrauch mehrerer Zaehler (hoechstens 10) im gleichen Zeitraum, als
/// Balken nebeneinander (`/api/energy/compare`).
class VergleichSeite extends StatefulWidget {
  const VergleichSeite({super.key, required this.api, required this.zaehler});
  final EnergieApi api;
  final List<Zaehler> zaehler;

  @override
  State<VergleichSeite> createState() => _VergleichZustand();
}

class _VergleichZustand extends State<VergleichSeite> {
  static const _zeitraeume = [(7, '7 Tage'), (30, '30 Tage'), (90, '3 Monate'), (365, 'Jahr')];
  late final Set<String> _gewaehlt = {for (final z in widget.zaehler.where(_vergleichbar).take(4)) z.id};
  int _tage = 30;
  Future<Map<String, double>>? _werte;

  static bool _vergleichbar(Zaehler z) => z.kategorie == Kategorie.verbraucher || z.kategorie == Kategorie.allgemein;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  void _laden() =>
      _werte = _gewaehlt.isEmpty ? Future.value(const {}) : widget.api.vergleich(_gewaehlt.toList(), _tage);

  @override
  Widget build(BuildContext context) {
    final namen = {for (final z in widget.zaehler) z.id: z.name};
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SegmentedButton<int>(
          showSelectedIcon: false,
          segments: [for (final (t, titel) in _zeitraeume) ButtonSegment(value: t, label: Text(titel))],
          selected: {_tage},
          onSelectionChanged: (s) => setState(() {
            _tage = s.first;
            _laden();
          }),
        ),
        const SizedBox(height: 12),
        FutureBuilder<Map<String, double>>(
          future: _werte,
          builder: (context, s) {
            if (s.hasError) return FehlerAnzeige.aus(s.error!, nochmals: () => setState(_laden));
            final w = s.data;
            if (w == null) return const SizedBox(height: 120, child: LadeAnzeige());
            if (w.isEmpty) return const Hinweis('Wählen Sie unten mindestens einen Zähler.');
            final max = w.values.fold<double>(0.001, (a, b) => a > b ? a : b);
            final sortiert = w.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < sortiert.length; i++) ...[
                      Text(namen[sortiert[i].key] ?? sortiert[i].key),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: sortiert[i].value / max,
                                minHeight: 14,
                                color: diagrammFarben[i % diagrammFarben.length],
                              ),
                            ),
                          ),
                          SizedBox(width: 96, child: Text(kwhText(sortiert[i].value), textAlign: TextAlign.end)),
                        ],
                      ),
                      Text(
                        'Ø ${kwhText(sortiert[i].value / _tage)} pro Tag',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              for (final z in widget.zaehler)
                CheckboxListTile(
                  value: _gewaehlt.contains(z.id),
                  title: Text(z.name),
                  subtitle: Text('${hausText(z.haus)} · ${z.kategorie.text}'),
                  onChanged: !_gewaehlt.contains(z.id) && _gewaehlt.length >= 10
                      ? null
                      : (an) => setState(() {
                          an == true ? _gewaehlt.add(z.id) : _gewaehlt.remove(z.id);
                          _laden();
                        }),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
