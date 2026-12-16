// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../daten.dart';
import '../energie_api.dart';
import '../live.dart';
import 'bausteine.dart';

/// Ein Zaehler, einfach wie „Mein Zähler“ (Entscheid E11): jetzt, heute mit
/// Kosten, Verlauf Tag/Woche/Monat/Jahr, Prognose. Phasen, Messwerte und
/// CSV stehen unter „Mehr“ unten.
class ZaehlerSeite extends StatefulWidget {
  const ZaehlerSeite({
    super.key,
    required this.api,
    required this.live,
    required this.zaehler,
    required this.tarif,
    this.regelung,
  });
  final EnergieApi api;
  final EnergieLive live;
  final Zaehler zaehler;
  final Tarif tarif;

  /// Letzte Meldung der Heizstab-Regelung dieses Zaehlers, sonst null.
  final Warnung? regelung;

  @override
  State<ZaehlerSeite> createState() => _ZaehlerSeiteZustand();
}

class _ZaehlerSeiteZustand extends State<ZaehlerSeite> {
  Spanne _spanne = Spanne.tag;
  Future<Messreihe>? _reihe;
  Future<Prognose>? _prognose;

  @override
  void initState() {
    super.initState();
    _laden();
    _prognose = widget.api.prognose(widget.zaehler);
  }

  void _laden() {
    final bis = DateTime.now();
    _reihe = widget.api.reihe(
      widget.zaehler,
      von: bis.subtract(_spanne.dauer),
      bis: bis,
      raster: _spanne.raster,
      wert: _spanne.wert,
    );
  }

  Future<void> _auffrischen() async {
    setState(() {
      _laden();
      _prognose = widget.api.prognose(widget.zaehler);
    });
    await widget.live.auffrischen();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.zaehler.name)),
    body: RosenwegInhalt(
      child: RefreshIndicator(
        onRefresh: _auffrischen,
        child: ListenableBuilder(
          listenable: widget.live,
          builder: (context, _) {
            final z = widget.live.zaehler(widget.zaehler.id) ?? widget.zaehler;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _Jetzt(zaehler: z, perMqtt: widget.live.perMqtt),
                const SizedBox(height: 12),
                if (widget.regelung case final r? when r.stand != null) ...[
                  _RegelungKarte(regelung: r),
                  const SizedBox(height: 12),
                ],
                _HeuteKarte(zaehler: z, tarif: widget.tarif),
                const SizedBox(height: 12),
                _Verlauf(
                  spanne: _spanne,
                  reihe: _reihe,
                  geaendert: (s) => setState(() {
                    _spanne = s;
                    _laden();
                  }),
                ),
                const SizedBox(height: 12),
                if (z.kategorie == Kategorie.verbraucher || z.kategorie == Kategorie.allgemein)
                  _PrognoseKarte(prognose: _prognose, tarif: widget.tarif),
                const SizedBox(height: 12),
                _Mehr(api: widget.api, zaehler: z, tarif: widget.tarif),
              ],
            );
          },
        ),
      ),
    ),
  );
}

class _Jetzt extends StatelessWidget {
  const _Jetzt({required this.zaehler, required this.perMqtt});
  final Zaehler zaehler;
  final bool perMqtt;

  @override
  Widget build(BuildContext context) {
    final z = zaehler;
    final f = Theme.of(context).colorScheme;
    final erzeugt = z.kategorie == Kategorie.erzeugung;
    final netz = z.kategorie == Kategorie.netz;
    final w = z.leistungW;
    final titel = netz && w != null && w < 0
        ? 'Einspeisung jetzt'
        : (erzeugt ? 'Produktion jetzt' : (netz ? 'Bezug jetzt' : 'Leistung jetzt'));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Wert(
                titel: titel,
                wert: z.online || w != null ? leistungText(w?.abs()) : 'offline',
                unten: z.online ? liveText(perMqtt: perMqtt, stand: z.stand) : 'Der Zähler meldet zurzeit nichts.',
                gross: true,
                farbe: z.online ? null : f.onSurfaceVariant,
              ),
            ),
            Icon(erzeugt ? Icons.solar_power_outlined : Icons.bolt, size: 40, color: z.online ? f.primary : f.outline),
          ],
        ),
      ),
    );
  }
}

/// Heizstab-Regelung: Stand jetzt und die letzte Meldung.
class _RegelungKarte extends StatelessWidget {
  const _RegelungKarte({required this.regelung});
  final Warnung regelung;

  @override
  Widget build(BuildContext context) {
    final r = regelung;
    final f = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        leading: Icon(Icons.water_drop_outlined, color: r.aktiv == true ? f.primary : f.outline),
        title: Text('Heizstab: ${r.stand}'),
        subtitle: Text(r.seit == null ? r.text : '${r.text} · ${zeitpunktText(r.seit!)}'),
      ),
    );
  }
}

class _HeuteKarte extends StatelessWidget {
  const _HeuteKarte({required this.zaehler, required this.tarif});
  final Zaehler zaehler;
  final Tarif tarif;

  @override
  Widget build(BuildContext context) {
    final h = zaehler.heute;
    final anteil = h.solarAnteil;
    final verbraucher = zaehler.kategorie == Kategorie.verbraucher || zaehler.kategorie == Kategorie.allgemein;
    return Abschnitt(
      titel: 'Heute',
      kind: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 32,
            runSpacing: 12,
            children: [
              Wert(titel: zaehler.kategorie == Kategorie.erzeugung ? 'Erzeugt' : 'Verbrauch', wert: kwhText(h.kwh)),
              if (verbraucher && tarif.hatPreis) Wert(titel: 'Kosten (geschätzt)', wert: chfText(h.kostenChf)),
              if (anteil != null) Wert(titel: 'Vom Dach', wert: prozentText(anteil), unten: kwhText(h.solarKwh)),
            ],
          ),
          if (anteil != null) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: anteil, minHeight: 8, color: diagrammFarben[4]),
            ),
            const SizedBox(height: 4),
            Text(
              'Solarstrom ${kwhText(h.solarKwh)} · aus dem Netz ${kwhText(h.netzKwh)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          if (verbraucher) ...[const SizedBox(height: 8), KostenHinweis(tarif: tarif)],
        ],
      ),
    );
  }
}

class _Verlauf extends StatelessWidget {
  const _Verlauf({required this.spanne, required this.reihe, required this.geaendert});
  final Spanne spanne;
  final Future<Messreihe>? reihe;
  final ValueChanged<Spanne> geaendert;

  @override
  Widget build(BuildContext context) => Abschnitt(
    titel: 'Verlauf',
    kind: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<Spanne>(
          showSelectedIcon: false,
          segments: [for (final s in Spanne.alle) ButtonSegment(value: s, label: Text(s.titel), tooltip: s.lang)],
          selected: {spanne},
          onSelectionChanged: (s) => geaendert(s.first),
        ),
        const SizedBox(height: 8),
        Text(spanne.lang, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 8),
        FutureBuilder<Messreihe>(
          future: reihe,
          builder: (context, s) {
            if (s.hasError) return FehlerAnzeige.aus(s.error!, nochmals: () => geaendert(spanne));
            final r = s.data;
            if (r == null) return const SizedBox(height: 240, child: LadeAnzeige());
            return Verlaufsdiagramm(
              reihe: r,
              art: spanne.balken ? DiagrammArt.balken : DiagrammArt.linie,
              nullLinie: true,
              luecke: spanne.balken ? null : const Duration(minutes: 20),
            );
          },
        ),
      ],
    ),
  );
}

class _PrognoseKarte extends StatelessWidget {
  const _PrognoseKarte({required this.prognose, required this.tarif});
  final Future<Prognose>? prognose;
  final Tarif tarif;

  @override
  Widget build(BuildContext context) => FutureBuilder<Prognose>(
    future: prognose,
    builder: (context, s) {
      final p = s.data;
      if (p == null || p.tage == 0) return const SizedBox.shrink();
      return Abschnitt(
        titel: 'Prognose',
        kind: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 32,
              runSpacing: 12,
              children: [
                Wert(titel: 'Pro Tag', wert: kwhText(p.schnittTagKwh)),
                Wert(titel: 'Pro Monat', wert: kwhText(p.monatKwh), unten: tarif.hatPreis ? chfText(p.monatChf) : null),
                Wert(titel: 'Pro Jahr', wert: kwhText(p.jahrKwh), unten: tarif.hatPreis ? chfText(p.jahrChf) : null),
              ],
            ),
            const SizedBox(height: 8),
            Text('Aus den letzten ${p.tage} Tagen gerechnet.', style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      );
    },
  );
}

/// „Mehr“: Phasen und Messwerte, CSV-Export.
class _Mehr extends StatelessWidget {
  const _Mehr({required this.api, required this.zaehler, required this.tarif});
  final EnergieApi api;
  final Zaehler zaehler;
  final Tarif tarif;

  @override
  Widget build(BuildContext context) => Card(
    child: ExpansionTile(
      leading: const Icon(Icons.more_horiz),
      title: const Text('Mehr'),
      subtitle: const Text('Phasen, alle Messwerte, CSV-Export'),
      children: [
        ListTile(
          leading: const Icon(Icons.table_rows_outlined),
          title: const Text('Phasen und Messwerte'),
          subtitle: const Text('Leistung, Spannung und Strom je Phase, Zählerstände'),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => MesswerteSeite(api: api, zaehler: zaehler),
            ),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.download_outlined),
          title: const Text('Verbrauch als CSV'),
          subtitle: const Text('Verbrauch je Tag mit geschätzten Kosten, für Excel'),
          onTap: () => csvExport(context, api, zaehler, tarif),
        ),
      ],
    ),
  );
}

/// CSV der letzten [tage] Tage (Verbrauch je Tag) speichern oder teilen.
Future<void> csvExport(BuildContext context, EnergieApi api, Zaehler z, Tarif tarif, {int? tage}) async {
  final t = tage ?? await _tageWaehlen(context);
  if (t == null || !context.mounted) return;
  try {
    final bis = DateTime.now();
    final von = DateTime(bis.year, bis.month, bis.day).subtract(Duration(days: t));
    final r = await api.reihe(z, von: von, bis: bis, raster: '1d', wert: 'verbrauch');
    final text = csvAus(z.name, r, tarif);
    // BOM, damit Excel die Umlaute richtig liest
    final d = DateiDaten(
      name: csvName(z.id, von, bis),
      bytes: Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(text)]),
      typ: 'text/csv',
    );
    if (!context.mounted) return;
    await dateiTeilen(context, d, text: 'Verbrauch ${z.name}');
  } catch (e) {
    if (context.mounted) zeigeMeldung(context, fehlerText(e), fehler: true);
  }
}

Future<int?> _tageWaehlen(BuildContext context) => showDialog<int>(
  context: context,
  builder: (c) => SimpleDialog(
    title: const Text('Zeitraum für die CSV-Datei'),
    children: [
      for (final (titel, tage) in [
        ('Letzte 7 Tage', 7),
        ('Letzte 30 Tage', 30),
        ('Letzte 90 Tage', 90),
        ('Letztes Jahr', 365),
      ])
        SimpleDialogOption(onPressed: () => Navigator.pop(c, tage), child: Text(titel)),
    ],
  ),
);

/// Alle Felder des Zaehlers jetzt, wie die Tabelle im Energie-Monitor.
class MesswerteSeite extends StatelessWidget {
  const MesswerteSeite({super.key, required this.api, required this.zaehler});
  final EnergieApi api;
  final Zaehler zaehler;

  static const _felder = <(String, String, String, int)>[
    ('power_w', 'Leistung', 'W', 0),
    ('power_l1_w', 'Leistung L1', 'W', 0),
    ('power_l2_w', 'Leistung L2', 'W', 0),
    ('power_l3_w', 'Leistung L3', 'W', 0),
    ('voltage_l1_v', 'Spannung L1', 'V', 1),
    ('voltage_l2_v', 'Spannung L2', 'V', 1),
    ('voltage_l3_v', 'Spannung L3', 'V', 1),
    ('current_l1_a', 'Strom L1', 'A', 2),
    ('current_l2_a', 'Strom L2', 'A', 2),
    ('current_l3_a', 'Strom L3', 'A', 2),
    ('pf_l1', 'cos φ L1', '', 2),
    ('pf_l2', 'cos φ L2', '', 2),
    ('pf_l3', 'cos φ L3', '', 2),
    ('tariff', 'Tarif (T1/T2)', '', 0),
    ('energy_import_kwh', 'Zählerstand Bezug', 'kWh', 2),
    ('energy_import_t1_kwh', 'Bezug T1', 'kWh', 2),
    ('energy_import_t2_kwh', 'Bezug T2', 'kWh', 2),
    ('energy_export_kwh', 'Zählerstand Lieferung', 'kWh', 2),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Messwerte · ${zaehler.name}')),
    body: RosenwegInhalt(
      child: FutureBuilder<Map<String, dynamic>>(
        future: api.messwerte(zaehler),
        builder: (context, s) {
          if (s.hasError) return FehlerAnzeige.aus(s.error!);
          final m = s.data;
          if (m == null) return const LadeAnzeige(text: 'Lade Messwerte …');
          final phasen = [
            for (final p in ['l1', 'l2', 'l3']) (m['power_${p}_w'] as num?)?.toDouble(),
          ];
          final zeilen = [
            for (final (k, titel, einheit, stellen) in _felder)
              if (m[k] is num)
                (titel, '${(m[k] as num).toStringAsFixed(stellen)}${einheit.isEmpty ? '' : ' $einheit'}'),
          ];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (phasen.every((p) => p != null)) _Phasen(phasen: phasen.cast<double>()),
              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: [
                    for (final (titel, wert) in zeilen)
                      ListTile(
                        dense: true,
                        title: Text(titel),
                        trailing: Text(wert, style: Theme.of(context).textTheme.titleSmall),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

/// Leistung je Phase als drei Balken.
class _Phasen extends StatelessWidget {
  const _Phasen({required this.phasen});
  final List<double> phasen;

  @override
  Widget build(BuildContext context) {
    final max = phasen.map((p) => p.abs()).fold<double>(1, (a, b) => a > b ? a : b);
    return Abschnitt(
      titel: 'Phasenverteilung',
      kind: Column(
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(width: 32, child: Text('L${i + 1}')),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: phasen[i].abs() / max,
                        minHeight: 10,
                        color: diagrammFarben[i],
                      ),
                    ),
                  ),
                  SizedBox(width: 72, child: Text(leistungText(phasen[i]), textAlign: TextAlign.end)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
