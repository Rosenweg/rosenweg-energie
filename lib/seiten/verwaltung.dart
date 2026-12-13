// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../daten.dart';
import '../energie_api.dart';

/// Zaehlerverwaltung (wie energie-config.html): Zaehler, Tarife und
/// Zuordnungen. Lesen mit `energie-config` lesen, Aendern mit schreiben;
/// Aenderungen mit der Karte protokolliert der Server.
class VerwaltungSeite extends StatelessWidget {
  const VerwaltungSeite({super.key, required this.api, required this.schreiben});
  final EnergieApi api;
  final bool schreiben;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Zähler verwalten'),
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Zähler'),
            Tab(text: 'Tarife'),
          ],
        ),
      ),
      body: RosenwegInhalt(
        child: TabBarView(
          children: [
            _ZaehlerListe(api: api, schreiben: schreiben),
            _TarifListe(api: api, schreiben: schreiben),
          ],
        ),
      ),
    ),
  );
}

Future<void> _ausfuehren(BuildContext context, Future<void> Function() aufgabe, String erfolg) async {
  try {
    await aufgabe();
    if (context.mounted) zeigeMeldung(context, erfolg);
  } catch (e) {
    if (context.mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
  }
}

// ─── Zaehler ───────────────────────────────────────────────────────

class _ZaehlerListe extends StatefulWidget {
  const _ZaehlerListe({required this.api, required this.schreiben});
  final EnergieApi api;
  final bool schreiben;

  @override
  State<_ZaehlerListe> createState() => _ZaehlerListeZustand();
}

class _ZaehlerListeZustand extends State<_ZaehlerListe> {
  late Future<List<Map<String, dynamic>>> _liste = widget.api.alleZaehler();

  void _neu() => setState(() => _liste = widget.api.alleZaehler());

  Future<void> _bearbeiten(Map<String, dynamic>? m) async {
    final gespeichert = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _ZaehlerFormular(api: widget.api, zaehler: m, schreiben: widget.schreiben),
      ),
    );
    if (gespeichert == true) _neu();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    floatingActionButton: widget.schreiben
        ? FloatingActionButton.extended(
            onPressed: () => _bearbeiten(null),
            icon: const Icon(Icons.add),
            label: const Text('Neuer Zähler'),
          )
        : null,
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _liste,
      builder: (context, s) {
        if (s.hasError) return FehlerAnzeige.aus(s.error!, nochmals: _neu);
        final l = s.data;
        if (l == null) return const LadeAnzeige();
        final gruppen = <String, List<Map<String, dynamic>>>{};
        for (final m in l) {
          gruppen.putIfAbsent('${m['group_id'] ?? ''}', () => []).add(m);
        }
        return RefreshIndicator(
          onRefresh: () async => _neu(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              for (final g in gruppen.entries) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
                  child: Text(hausText(g.key.isEmpty ? null : g.key), style: Theme.of(context).textTheme.titleSmall),
                ),
                Card(
                  child: Column(
                    children: [
                      for (final m in g.value)
                        ListTile(
                          leading: Icon(
                            m['active'] == false ? Icons.pause_circle_outline : Icons.electric_meter_outlined,
                          ),
                          title: Text('${m['name']}'),
                          subtitle: Text(
                            '${m['id']} · ${Kategorie.aus(m['category']).text} · ${m['type']}'
                            '${m['host'] != null ? ' · ${m['host']}' : ''}${m['active'] == false ? ' · inaktiv' : ''}',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _bearbeiten(m),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    ),
  );
}

class _ZaehlerFormular extends StatefulWidget {
  const _ZaehlerFormular({required this.api, required this.zaehler, required this.schreiben});
  final EnergieApi api;
  final Map<String, dynamic>? zaehler;
  final bool schreiben;

  @override
  State<_ZaehlerFormular> createState() => _ZaehlerFormularZustand();
}

class _ZaehlerFormularZustand extends State<_ZaehlerFormular> {
  final _form = GlobalKey<FormState>();
  late final Map<String, dynamic> _m = {...?widget.zaehler};
  late final _id = TextEditingController(text: '${_m['id'] ?? ''}');
  late final _name = TextEditingController(text: '${_m['name'] ?? ''}');
  late final _host = TextEditingController(text: '${_m['host'] ?? ''}');
  late final _port = TextEditingController(text: '${_m['port'] ?? 502}');
  late final _unit = TextEditingController(text: '${_m['unit_id'] ?? 1}');
  late final _ort = TextEditingController(text: '${_m['location'] ?? ''}');
  late final _gruppe = TextEditingController(text: '${_m['group_id'] ?? ''}');
  late String _typ = '${_m['type'] ?? 'modbus'}';
  late String _shelly = '${_m['shelly_type'] ?? 'pro3em'}';
  late String _kategorie = '${_m['category'] ?? 'consumer'}';
  bool _laeuft = false;

  bool get _neu => widget.zaehler == null;

  Map<String, dynamic> get _daten => {
    'id': _id.text.trim(),
    'name': _name.text.trim(),
    'type': _typ,
    'host': _host.text.trim(),
    'port': int.tryParse(_port.text) ?? 502,
    'unit_id': int.tryParse(_unit.text) ?? 1,
    'shelly_type': _typ == 'shelly' ? _shelly : null,
    'location': _ort.text.trim().isEmpty ? null : _ort.text.trim(),
    'category': _kategorie,
    'group_id': _gruppe.text.trim().isEmpty ? null : _gruppe.text.trim().toLowerCase(),
  };

  Future<void> _speichern() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _laeuft = true);
    try {
      await widget.api.zaehlerSpeichern(_daten, alteId: _neu ? null : '${_m['id']}');
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
    } finally {
      if (mounted) setState(() => _laeuft = false);
    }
  }

  Future<void> _testen() async {
    setState(() => _laeuft = true);
    try {
      final r = await widget.api.zaehlerTesten('${_m['id']}');
      if (!mounted) return;
      final ok = r is Map && (r['success'] == true || r['ok'] == true);
      final d = r is Map && r['data'] is Map ? r['data'] as Map : (r is Map ? r : const {});
      final w = d['power_w'] is num ? ' · ${leistungText((d['power_w'] as num).toDouble())}' : '';
      zeigeMeldung(
        context,
        ok ? 'Verbindung klappt$w' : 'Keine Verbindung: ${r is Map ? r['error'] ?? r : r}',
        fehler: !ok,
      );
    } catch (e) {
      if (mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
    } finally {
      if (mounted) setState(() => _laeuft = false);
    }
  }

  Future<void> _loeschen() async {
    if (!await frage(
      context,
      'Zähler löschen?',
      '„${_m['name']}“ und seine Zuordnungen werden entfernt. Messwerte bleiben in der Datenbank.',
      ja: 'Löschen',
      gefaehrlich: true,
    )) {
      return;
    }
    try {
      await widget.api.zaehlerLoeschen('${_m['id']}');
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.schreiben && !_laeuft;
    String? pflicht(String? v) => (v ?? '').trim().isEmpty ? 'Bitte ausfüllen' : null;
    return Scaffold(
      appBar: AppBar(
        title: Text(_neu ? 'Neuer Zähler' : '${_m['name']}'),
        actions: [
          if (!_neu && widget.schreiben)
            IconButton(tooltip: 'Löschen', onPressed: s ? _loeschen : null, icon: const Icon(Icons.delete_outline)),
        ],
      ),
      body: RosenwegInhalt(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextFormField(
                controller: _id,
                enabled: s && _neu,
                decoration: const InputDecoration(labelText: 'Kennung (z. B. r9-eg1)'),
                validator: pflicht,
              ),
              TextFormField(
                controller: _name,
                enabled: s,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: pflicht,
              ),
              DropdownButtonFormField<String>(
                initialValue: _typ,
                decoration: const InputDecoration(labelText: 'Typ'),
                items: const [
                  DropdownMenuItem(value: 'modbus', child: Text('Modbus (smart-me)')),
                  DropdownMenuItem(value: 'shelly', child: Text('Shelly')),
                  DropdownMenuItem(value: 'smartfox', child: Text('SmartFox')),
                ],
                onChanged: s ? (v) => setState(() => _typ = v ?? 'modbus') : null,
              ),
              if (_typ == 'shelly')
                DropdownButtonFormField<String>(
                  initialValue: _shelly,
                  decoration: const InputDecoration(labelText: 'Shelly-Modell'),
                  items: const [
                    DropdownMenuItem(value: 'pro3em', child: Text('Pro 3EM')),
                    DropdownMenuItem(value: 'em', child: Text('EM')),
                    DropdownMenuItem(value: 'plug', child: Text('Plug')),
                  ],
                  onChanged: s ? (v) => setState(() => _shelly = v ?? 'pro3em') : null,
                ),
              TextFormField(
                controller: _host,
                enabled: s,
                decoration: const InputDecoration(labelText: 'Netzadresse (IP)'),
                validator: pflicht,
              ),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _port,
                      enabled: s,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Port'),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _unit,
                      enabled: s,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Unit-ID'),
                    ),
                  ),
                ],
              ),
              TextFormField(
                controller: _ort,
                enabled: s,
                decoration: const InputDecoration(labelText: 'Standort'),
              ),
              DropdownButtonFormField<String>(
                initialValue: _kategorie,
                decoration: const InputDecoration(labelText: 'Kategorie'),
                items: [for (final k in Kategorie.values) DropdownMenuItem(value: k.wert, child: Text(k.text))],
                onChanged: s ? (v) => setState(() => _kategorie = v ?? 'consumer') : null,
              ),
              TextFormField(
                controller: _gruppe,
                enabled: s,
                decoration: const InputDecoration(labelText: 'Haus (Gruppe, z. B. r9)'),
              ),
              const SizedBox(height: 16),
              if (widget.schreiben)
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: s ? _speichern : null,
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('Speichern'),
                    ),
                    if (!_neu)
                      OutlinedButton.icon(
                        onPressed: s ? _testen : null,
                        icon: const Icon(Icons.network_check),
                        label: const Text('Verbindung testen'),
                      ),
                    if (!_neu)
                      OutlinedButton.icon(
                        onPressed: s
                            ? () => _ausfuehren(
                                context,
                                () => widget.api.zaehlerAktiv('${_m['id']}', _m['active'] == false),
                                _m['active'] == false ? 'Aktiviert' : 'Deaktiviert',
                              ).then((_) => setState(() => _m['active'] = _m['active'] == false))
                            : null,
                        icon: Icon(_m['active'] == false ? Icons.play_arrow : Icons.pause),
                        label: Text(_m['active'] == false ? 'Aktivieren' : 'Deaktivieren'),
                      ),
                  ],
                ),
              if (!_neu) ...[
                const SizedBox(height: 24),
                _Zuordnungen(api: widget.api, zaehlerId: '${_m['id']}', schreiben: widget.schreiben),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Personen und Authentik-Gruppen eines Zaehlers.
class _Zuordnungen extends StatefulWidget {
  const _Zuordnungen({required this.api, required this.zaehlerId, required this.schreiben});
  final EnergieApi api;
  final String zaehlerId;
  final bool schreiben;

  @override
  State<_Zuordnungen> createState() => _ZuordnungenZustand();
}

class _ZuordnungenZustand extends State<_Zuordnungen> {
  late Future<(List<Map<String, dynamic>>, List<String>)> _daten = _laden();

  Future<(List<Map<String, dynamic>>, List<String>)> _laden() async =>
      (await widget.api.personen(widget.zaehlerId), await widget.api.gruppen(widget.zaehlerId));

  void _neu() => setState(() => _daten = _laden());

  Future<void> _person() async {
    final email = TextEditingController(), name = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Person zuordnen'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: email,
              decoration: const InputDecoration(labelText: 'E-Mail'),
              keyboardType: TextInputType.emailAddress,
            ),
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Zuordnen')),
        ],
      ),
    );
    if (ok != true || email.text.trim().isEmpty || !mounted) return;
    await _ausfuehren(
      context,
      () => widget.api.personZuordnen(widget.zaehlerId, email.text.trim().toLowerCase(), name.text.trim()),
      'Zugeordnet',
    );
    _neu();
  }

  Future<void> _gruppe() async {
    final g = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Gruppe zuordnen'),
        content: TextField(
          controller: g,
          decoration: const InputDecoration(labelText: 'Authentik-Gruppe (z. B. r9-bewohner)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Zuordnen')),
        ],
      ),
    );
    if (ok != true || g.text.trim().isEmpty || !mounted) return;
    await _ausfuehren(context, () => widget.api.gruppeZuordnen(widget.zaehlerId, g.text.trim()), 'Zugeordnet');
    _neu();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<(List<Map<String, dynamic>>, List<String>)>(
    future: _daten,
    builder: (context, s) {
      if (s.hasError) return FehlerAnzeige.aus(s.error!, nochmals: _neu);
      final d = s.data;
      if (d == null) return const LadeAnzeige();
      final (personen, gruppen) = d;
      final t = Theme.of(context).textTheme;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Wer diesen Zähler sieht', style: t.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                for (final p in personen)
                  ListTile(
                    leading: const Icon(Icons.person_outline),
                    title: Text('${p['user_name'] ?? p['user_email']}'),
                    subtitle: Text('${p['user_email']}'),
                    trailing: widget.schreiben
                        ? IconButton(
                            tooltip: 'Entfernen',
                            icon: const Icon(Icons.remove_circle_outline),
                            onPressed: () async {
                              await _ausfuehren(
                                context,
                                () => widget.api.personEntfernen(widget.zaehlerId, '${p['user_email']}'),
                                'Entfernt',
                              );
                              _neu();
                            },
                          )
                        : null,
                  ),
                for (final g in gruppen)
                  ListTile(
                    leading: const Icon(Icons.group_outlined),
                    title: Text(g),
                    subtitle: const Text('Gruppe (Gemeinschaft)'),
                    trailing: widget.schreiben
                        ? IconButton(
                            tooltip: 'Entfernen',
                            icon: const Icon(Icons.remove_circle_outline),
                            onPressed: () async {
                              await _ausfuehren(
                                context,
                                () => widget.api.gruppeEntfernen(widget.zaehlerId, g),
                                'Entfernt',
                              );
                              _neu();
                            },
                          )
                        : null,
                  ),
                if (personen.isEmpty && gruppen.isEmpty) const ListTile(title: Text('Noch niemand zugeordnet.')),
              ],
            ),
          ),
          if (widget.schreiben)
            Wrap(
              spacing: 12,
              children: [
                TextButton.icon(
                  onPressed: _person,
                  icon: const Icon(Icons.person_add_alt),
                  label: const Text('Person'),
                ),
                TextButton.icon(
                  onPressed: _gruppe,
                  icon: const Icon(Icons.group_add_outlined),
                  label: const Text('Gruppe'),
                ),
              ],
            ),
        ],
      );
    },
  );
}

// ─── Tarife ────────────────────────────────────────────────────────

class _TarifListe extends StatefulWidget {
  const _TarifListe({required this.api, required this.schreiben});
  final EnergieApi api;
  final bool schreiben;

  @override
  State<_TarifListe> createState() => _TarifListeZustand();
}

class _TarifListeZustand extends State<_TarifListe> {
  late Future<List<Map<String, dynamic>>> _liste = widget.api.tarife();

  void _neu() => setState(() => _liste = widget.api.tarife());

  static const _arten = {'bezug': 'Bezug (Netz)', 'solar': 'Solarstrom', 'ruecklieferung': 'Rücklieferung'};

  Future<void> _bearbeiten(Map<String, dynamic>? t) async {
    final name = TextEditingController(text: '${t?['name'] ?? ''}');
    final preis = TextEditingController(
      text: t?['price_per_kwh'] == null ? '' : '${double.tryParse('${t!['price_per_kwh']}') ?? ''}',
    );
    final text = TextEditingController(text: '${t?['description'] ?? ''}');
    final ab = TextEditingController(text: '${t?['valid_from'] ?? ''}'.split('T').first);
    final bis = TextEditingController(text: t?['valid_to'] == null ? '' : '${t!['valid_to']}'.split('T').first);
    final haus = TextEditingController(text: '${t?['group_id'] ?? ''}');
    var art = '${t?['art'] ?? 'bezug'}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, neu) => AlertDialog(
          title: Text(t == null ? 'Neuer Tarif' : 'Tarif ändern'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
                DropdownButtonFormField<String>(
                  initialValue: _arten.containsKey(art) ? art : 'bezug',
                  decoration: const InputDecoration(labelText: 'Art'),
                  items: [for (final e in _arten.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
                  onChanged: (v) => neu(() => art = v ?? 'bezug'),
                ),
                TextField(
                  controller: preis,
                  decoration: const InputDecoration(labelText: 'Preis CHF/kWh (z. B. 0.27)'),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                ),
                TextField(
                  controller: haus,
                  decoration: const InputDecoration(labelText: 'Gilt für Haus (leer = alle ZEV-Häuser)'),
                ),
                TextField(
                  controller: ab,
                  decoration: const InputDecoration(labelText: 'Gültig ab (JJJJ-MM-TT)'),
                ),
                TextField(
                  controller: bis,
                  decoration: const InputDecoration(labelText: 'Gültig bis (leer = offen)'),
                ),
                TextField(
                  controller: text,
                  decoration: const InputDecoration(labelText: 'Beschreibung'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Abbrechen')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Speichern')),
          ],
        ),
      ),
    );
    final p = double.tryParse(preis.text.replaceAll(',', '.'));
    if (ok != true || !mounted) return;
    if (name.text.trim().isEmpty || p == null) {
      zeigeMeldung(context, 'Name und Preis sind nötig.', fehler: true);
      return;
    }
    await _ausfuehren(
      context,
      () => widget.api.tarifSpeichern({
        'name': name.text.trim(),
        'price_per_kwh': p,
        'description': text.text.trim(),
        'valid_from': ab.text.trim().isEmpty ? null : ab.text.trim(),
        'valid_to': bis.text.trim().isEmpty ? null : bis.text.trim(),
        'art': art,
        'group_id': haus.text.trim().isEmpty ? null : haus.text.trim().toLowerCase(),
      }, id: t?['id']),
      'Tarif gespeichert',
    );
    _neu();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    floatingActionButton: widget.schreiben
        ? FloatingActionButton.extended(
            onPressed: () => _bearbeiten(null),
            icon: const Icon(Icons.add),
            label: const Text('Neuer Tarif'),
          )
        : null,
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _liste,
      builder: (context, s) {
        if (s.hasError) return FehlerAnzeige.aus(s.error!, nochmals: _neu);
        final l = s.data;
        if (l == null) return const LadeAnzeige();
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            const Hinweis(
              'In Häusern mit ZEV gilt der ZEV-Tarif, sonst der Strompreis der Gemeinde (ElCom). Ein Tarif mit Haus gilt nur dort.',
            ),
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  for (final t in l)
                    ListTile(
                      leading: const Icon(Icons.sell_outlined),
                      title: Text(
                        '${t['name']} · ${((double.tryParse('${t['price_per_kwh']}') ?? 0) * 100).toStringAsFixed(2)} Rp./kWh',
                      ),
                      subtitle: Text(
                        '${_arten[t['art']] ?? 'ohne Art'} · ${t['group_id'] == null ? 'alle ZEV-Häuser' : hausText('${t['group_id']}')}'
                        ' · ab ${'${t['valid_from'] ?? '–'}'.split('T').first}${t['valid_to'] != null ? ' bis ${'${t['valid_to']}'.split('T').first}' : ''}',
                      ),
                      onTap: widget.schreiben ? () => _bearbeiten(t) : null,
                      trailing: widget.schreiben
                          ? IconButton(
                              tooltip: 'Löschen',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                if (!await frage(
                                  context,
                                  'Tarif löschen?',
                                  '„${t['name']}“ wird entfernt.',
                                  ja: 'Löschen',
                                  gefaehrlich: true,
                                )) {
                                  return;
                                }
                                if (!context.mounted) return;
                                await _ausfuehren(
                                  context,
                                  () => widget.api.tarifLoeschen(t['id'] as Object),
                                  'Gelöscht',
                                );
                                _neu();
                              },
                            )
                          : null,
                    ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}
