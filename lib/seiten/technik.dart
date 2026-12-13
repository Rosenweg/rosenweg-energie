// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../daten.dart';
import '../energie_api.dart';
import 'bausteine.dart';

/// Zaehler-Technik (wie stweg3/pages/zaehler-technik.html): Status aller
/// Zaehler, alle 10 s neu. Netzadresse, Seriennummer und Live-Werte fremder
/// Wohnungen nur mit vollem Zugriff – das entscheidet der Server.
class TechnikSeite extends StatefulWidget {
  const TechnikSeite({super.key, required this.api, this.alle = const Duration(seconds: 10)});
  final EnergieApi api;
  final Duration alle;

  @override
  State<TechnikSeite> createState() => _TechnikZustand();
}

class _TechnikZustand extends State<TechnikSeite> {
  Map<String, dynamic>? _stand;
  Object? _fehler;
  Timer? _uhr;

  @override
  void initState() {
    super.initState();
    _laden();
    _uhr = Timer.periodic(widget.alle, (_) => _laden());
  }

  Future<void> _laden() async {
    try {
      final s = await widget.api.technik();
      if (mounted) setState(() => (_stand = s, _fehler = null));
    } catch (e) {
      if (mounted) setState(() => _fehler = e);
    }
  }

  @override
  void dispose() {
    _uhr?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = _stand;
    if (s == null) {
      return _fehler != null ? FehlerAnzeige.aus(_fehler!, nochmals: _laden) : const LadeAnzeige(text: 'Lade Zähler …');
    }
    final voll = s['voll'] == true;
    final liste = [
      for (final m in (s['meters'] as List? ?? const []))
        if (m is Map<String, dynamic>) m,
    ];
    final offline = liste.where((m) => m['online'] != true).length;
    final t = Theme.of(context).textTheme;
    return RefreshIndicator(
      onRefresh: _laden,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Hinweis(
            '${liste.length} Zähler, ${offline == 0 ? 'alle online' : '$offline offline'}. '
            '${voll ? 'Volle Sicht mit Netzadresse und Seriennummer.' : 'Live-Werte fremder Wohnungen sind verborgen.'}',
            art: offline == 0 ? HinweisArt.gut : HinweisArt.warnung,
          ),
          const SizedBox(height: 12),
          for (final m in liste)
            Card(
              child: ExpansionTile(
                leading: OnlinePunkt(online: m['online'] == true),
                title: Text('${m['name'] ?? m['id']}'),
                subtitle: Text(
                  '${Kategorie.aus(m['category']).text} · ${m['online'] == true ? 'online' : 'zuletzt ${_zuletzt(m['last_seen'])}'}',
                ),
                trailing: Text(
                  m['live'] is Map ? leistungText(((m['live'] as Map)['power_w'] as num?)?.toDouble()) : '',
                ),
                children: [
                  for (final (titel, wert) in _felder(m, voll))
                    ListTile(
                      dense: true,
                      title: Text(titel),
                      trailing: Text(wert, style: t.bodyMedium),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _zuletzt(Object? ts) {
    final t = ts is String ? DateTime.tryParse(ts)?.toLocal() : null;
    return t == null ? 'nie' : zeitpunktText(t);
  }

  List<(String, String)> _felder(Map<String, dynamic> m, bool voll) {
    final l = m['live'] is Map ? m['live'] as Map : const {};
    String? n(Object? v, String e, int s) => v is num ? '${v.toStringAsFixed(s)} $e' : null;
    final geraet = m['device_time'] is String ? DateTime.tryParse(m['device_time'] as String)?.toLocal() : null;
    return [
      ('Kennung', '${m['id']}'),
      ('Typ', '${m['type'] ?? '–'}${m['shelly_type'] != null ? ' (${m['shelly_type']})' : ''}'),
      if (m['location'] != null) ('Standort', '${m['location']}'),
      if (voll && m['host'] != null) ('Netzadresse', '${m['host']}:${m['port'] ?? ''} · Unit ${m['unit_id'] ?? '–'}'),
      if (voll && m['serial'] != null) ('Seriennummer', '${m['serial']}'),
      if (geraet != null) ('Gerätezeit', zeitpunktText(geraet)),
      if (m['live_verborgen'] == true) ('Live-Werte', 'verborgen (fremde Wohnung)'),
      if (n(l['voltage_l1_v'], 'V', 1) != null) ('Spannung L1', n(l['voltage_l1_v'], 'V', 1)!),
      if (n(l['energy_import_kwh'], 'kWh', 2) != null) ('Zählerstand Bezug', n(l['energy_import_kwh'], 'kWh', 2)!),
      if (n(l['energy_export_kwh'], 'kWh', 2) != null) ('Zählerstand Lieferung', n(l['energy_export_kwh'], 'kWh', 2)!),
    ];
  }
}
