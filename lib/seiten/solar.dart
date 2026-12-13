// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../daten.dart';
import '../live.dart';
import 'bausteine.dart';

/// Eine Solaranlage live (wie pwa/solar): Produktion → Verbrauch / Netz,
/// Eigenverbrauch, Aufteilung (nur wo die Anlage sie hat) und „heute“ in
/// kWh und CHF mit dem Tarif des Hauses (nicht mehr fest im Code).
class SolarAnsicht extends StatelessWidget {
  const SolarAnsicht({super.key, required this.anlage, required this.live, this.tarif, this.oben, this.unten});
  final Anlage anlage;
  final EnergieLive live;
  final Tarif? tarif;

  /// z. B. „Vorführung ansehen“ im Play-Build ohne Anmeldung.
  final Widget? oben;

  /// z. B. der Knopf „Anmelden“ ohne Anmeldung.
  final Widget? unten;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: live.auffrischen,
    child: ListenableBuilder(
      listenable: live,
      builder: (context, _) {
        final s = live.solar(anlage.id);
        final fehler = live.solarFehler(anlage.id);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (oben != null) ...[oben!, const SizedBox(height: 12)],
            if (s == null && fehler != null)
              FehlerAnzeige.aus(fehler, nochmals: live.auffrischen)
            else if (s == null)
              const SizedBox(height: 240, child: LadeAnzeige(text: 'Lade Solaranlage …'))
            else ...[
              _Fluss(lage: s, anlage: anlage, perMqtt: live.perMqtt),
              const SizedBox(height: 12),
              if (anlage.hatWohnungen || anlage.hatBoiler || anlage.hatUeberschuss) ...[
                _Aufteilung(lage: s, anlage: anlage),
                const SizedBox(height: 12),
              ],
              _Heute(lage: s, tarif: tarif),
            ],
            if (unten != null) ...[const SizedBox(height: 16), unten!],
          ],
        );
      },
    ),
  );
}

class _Fluss extends StatelessWidget {
  const _Fluss({required this.lage, required this.anlage, required this.perMqtt});
  final SolarLage lage;
  final Anlage anlage;
  final bool perMqtt;

  @override
  Widget build(BuildContext context) {
    final s = lage;
    final f = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final speist = s.netzW < 0;
    final veraltet = s.stand != null && DateTime.now().difference(s.stand!) > const Duration(minutes: 2);
    final sonne = diagrammFarben[4];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(anlage.name, style: t.titleMedium),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _Knoten(
                    symbol: Icons.wb_sunny,
                    farbe: sonne,
                    titel: 'Produktion',
                    wert: leistungText(s.produktionW),
                  ),
                ),
                Icon(Icons.arrow_forward, color: f.outline),
                Expanded(
                  child: _Knoten(
                    symbol: Icons.home_outlined,
                    farbe: f.primary,
                    titel: 'Verbrauch',
                    wert: leistungText(s.verbrauchW),
                  ),
                ),
                Icon(speist ? Icons.arrow_forward : Icons.arrow_back, color: f.outline),
                Expanded(
                  child: _Knoten(
                    symbol: Icons.electrical_services,
                    farbe: speist ? RosenwegFarben.gut : RosenwegFarben.warnung,
                    titel: speist ? 'Einspeisung' : 'Bezug',
                    wert: leistungText(speist ? s.einspeisungW : s.bezugW),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Eigenverbrauch ${s.eigenProzent} %', style: t.labelLarge),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: s.eigenProzent / 100, minHeight: 8, color: sonne),
            ),
            const SizedBox(height: 8),
            Text(
              veraltet
                  ? 'Daten veraltet (Stand ${zeitpunktText(s.stand!)})'
                  : '${liveText(perMqtt: perMqtt, stand: s.stand)}${s.quelle == 'smartfox' ? ' · Quelle SmartFox' : (s.quelle == 'geeicht' ? ' · geeichte Zähler' : '')}',
              style: t.bodySmall?.copyWith(color: veraltet ? RosenwegFarben.warnung : f.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _Knoten extends StatelessWidget {
  const _Knoten({required this.symbol, required this.farbe, required this.titel, required this.wert});
  final IconData symbol;
  final Color farbe;
  final String titel;
  final String wert;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: farbe.withValues(alpha: 0.15),
          child: Icon(symbol, color: farbe),
        ),
        const SizedBox(height: 6),
        Text(titel, style: t.labelMedium, textAlign: TextAlign.center),
        FittedBox(
          child: Text(wert, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }
}

class _Aufteilung extends StatelessWidget {
  const _Aufteilung({required this.lage, required this.anlage});
  final SolarLage lage;
  final Anlage anlage;

  @override
  Widget build(BuildContext context) {
    final s = lage;
    final zeilen = <(IconData, String, double?, String?)>[
      if (anlage.hatWohnungen) (Icons.apartment, 'Wohnungen (Summe)', s.wohnungenW, null),
      if (anlage.hatWohnungen) (Icons.lightbulb_outline, 'Allgemein', s.allgemeinW, null),
      if (anlage.hatBoiler)
        (
          Icons.water_drop_outlined,
          'Boiler (Heizstab)',
          s.boilerW,
          s.boilerProzent == null ? null : '${s.boilerProzent!.round()} %',
        ),
      if (anlage.hatUeberschuss) (Icons.power_outlined, 'Überschuss-Verbraucher', s.ueberschussW, null),
    ];
    final summe = zeilen.fold<double>(0, (a, z) => a + (z.$3 ?? 0));
    return Abschnitt(
      titel: 'Wohin der Strom geht',
      kind: Column(
        children: [
          for (final (symbol, titel, w, zusatz) in zeilen)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(symbol, size: 20),
                  const SizedBox(width: 12),
                  Expanded(child: Text(titel)),
                  if (zusatz != null) Padding(padding: const EdgeInsets.only(right: 12), child: Text(zusatz)),
                  SizedBox(
                    width: 90,
                    child: Text(
                      leistungText(w),
                      textAlign: TextAlign.end,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          if (summe > 0 && anlage.hatBoiler) ...[
            const SizedBox(height: 4),
            Text(
              'Der Boiler wird von der SmartFox selbst geregelt; hier wird nur gezeigt, nicht geschaltet.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _Heute extends StatelessWidget {
  const _Heute({required this.lage, required this.tarif});
  final SolarLage lage;
  final Tarif? tarif;

  @override
  Widget build(BuildContext context) {
    final eigen = lage.eigenverbrauchHeuteKwh, ein = lage.heuteEinspeisungKwh;
    final t = tarif;
    final eigenChf = eigen == null || t?.solar == null ? null : eigen * t!.solar!;
    final einChf = ein == null || t?.ruecklieferung == null ? null : ein * t!.ruecklieferung!;
    return Abschnitt(
      titel: 'Heute',
      kind: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 32,
            runSpacing: 12,
            children: [
              Wert(titel: 'Produziert', wert: kwhText(lage.heuteProduktionKwh)),
              Wert(
                titel: 'Selbst verbraucht',
                wert: kwhText(eigen),
                unten: eigenChf == null ? null : chfText(eigenChf),
              ),
              Wert(titel: 'Eingespeist', wert: kwhText(ein), unten: einChf == null ? null : chfText(einChf)),
            ],
          ),
          if (eigenChf != null || einChf != null) ...[
            const SizedBox(height: 8),
            Text(
              'Franken geschätzt: ${[if (t?.solar != null) 'Solartarif ${(t!.solar! * 100).toStringAsFixed(1)} Rp./kWh', if (t?.ruecklieferung != null) 'Rücklieferung ${(t!.ruecklieferung! * 100).toStringAsFixed(1)} Rp./kWh'].join(', ')}.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}
