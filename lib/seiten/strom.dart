// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../daten.dart';
import '../zustand.dart';
import 'bausteine.dart';
import 'zaehler.dart';

/// Startschirm „Strom“: oben die eigenen Zaehler (und die der Gemeinschaft),
/// gross und einfach. Wer mehr sieht (STWEG-Sicht, Technik), bekommt darunter
/// die weiteren Zaehler je Haus, zugeklappt.
class StromSeite extends StatelessWidget {
  const StromSeite({super.key, required this.zustand});
  final EnergieZustand zustand;

  void _oeffnen(BuildContext context, Zaehler z) {
    final u = zustand.uebersicht;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ZaehlerSeite(
          api: zustand.api,
          live: zustand.live,
          zaehler: z,
          tarif: u?.tarifFuer(z.haus) ?? const Tarif(),
          regelung: u?.regelungFuer(z.id),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([zustand, zustand.live]),
    builder: (context, _) {
      final u = zustand.uebersicht;
      if (u == null) {
        final f = zustand.fehler;
        if (f != null) return FehlerAnzeige.aus(f, nochmals: zustand.auffrischen);
        return const LadeAnzeige(text: 'Lade Ihre Zähler …');
      }
      final alle = [for (final z in u.zaehler) zustand.live.zaehler(z.id) ?? z];
      final meine = alle.where((z) => z.persoenlich).toList();
      final weitere = alle.where((z) => !z.persoenlich).toList();
      final haeuser = <String?, List<Zaehler>>{};
      for (final z in weitere) {
        haeuser.putIfAbsent(z.haus, () => []).add(z);
      }
      final zuMir = {for (final z in u.zaehler) z.id: z};
      return RefreshIndicator(
        onRefresh: zustand.auffrischen,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            WarnLeiste(
              warnungen: u.warnungen,
              antippen: (w) {
                final z = zuMir[w.zaehler];
                if (z != null) _oeffnen(context, zustand.live.zaehler(z.id) ?? z);
              },
            ),
            if (u.warnungen.isNotEmpty) const SizedBox(height: 8),
            if (meine.isEmpty && weitere.isEmpty) const _KeinZaehler(),
            for (final z in meine) ...[
              _ZaehlerKarte(
                zaehler: z,
                tarif: u.tarifFuer(z.haus),
                regelung: u.regelungFuer(z.id)?.stand,
                perMqtt: zustand.live.perMqtt,
                oeffnen: () => _oeffnen(context, z),
              ),
              const SizedBox(height: 8),
            ],
            if (meine.isNotEmpty) ...[KostenHinweis(tarif: u.tarifFuer(meine.first.haus)), const SizedBox(height: 8)],
            for (final e in haeuser.entries)
              _Haus(
                haus: e.key,
                zaehler: e.value,
                rolle: e.value.first.rolle,
                oeffnen: (z) => _oeffnen(context, z),
                offen: meine.isEmpty && haeuser.length == 1,
              ),
          ],
        ),
      );
    },
  );
}

class _KeinZaehler extends StatelessWidget {
  const _KeinZaehler();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final f = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(Icons.electric_meter_outlined, size: 48, color: f.onSurfaceVariant),
            const SizedBox(height: 12),
            Text('Ihnen ist noch kein Zähler zugeordnet', style: t.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(
              'Die Technik ordnet die Zähler den Wohnungen zu. Melden Sie sich bei ihr, wenn Sie Ihren Strom hier sehen möchten.',
              style: t.bodyMedium?.copyWith(color: f.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

/// Ein eigener Zaehler: Leistung jetzt gross, heute kWh und CHF.
class _ZaehlerKarte extends StatelessWidget {
  const _ZaehlerKarte({
    required this.zaehler,
    required this.tarif,
    this.regelung,
    required this.perMqtt,
    required this.oeffnen,
  });
  final Zaehler zaehler;
  final Tarif tarif;

  /// Heizstab-Regelung jetzt, z. B. „35 % · 1.1 kW“.
  final String? regelung;
  final bool perMqtt;
  final VoidCallback oeffnen;

  @override
  Widget build(BuildContext context) {
    final z = zaehler;
    final t = Theme.of(context).textTheme;
    final f = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: oeffnen,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  OnlinePunkt(online: z.online),
                  const SizedBox(width: 8),
                  Expanded(child: Text(z.name, style: t.titleMedium)),
                  Text(z.rolle.text, style: t.labelSmall?.copyWith(color: f.onSurfaceVariant)),
                  const Icon(Icons.chevron_right),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 32,
                runSpacing: 8,
                children: [
                  Wert(titel: 'Jetzt', wert: z.online ? leistungText(z.leistungW) : 'offline', gross: true),
                  Wert(
                    titel: 'Heute',
                    wert: kwhText(z.heute.kwh),
                    unten: tarif.hatPreis ? chfText(z.heute.kostenChf) : null,
                  ),
                  if (z.heute.solarAnteil != null) Wert(titel: 'Vom Dach', wert: prozentText(z.heute.solarAnteil)),
                  if (regelung != null) Wert(titel: 'Heizstab', wert: regelung!),
                ],
              ),
              if (z.online) ...[
                const SizedBox(height: 4),
                Text(
                  liveText(perMqtt: perMqtt, stand: z.stand),
                  style: t.bodySmall?.copyWith(color: f.onSurfaceVariant),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Weitere Zaehler eines Hauses (STWEG-Sicht oder alle), zugeklappt.
class _Haus extends StatelessWidget {
  const _Haus({
    required this.haus,
    required this.zaehler,
    required this.rolle,
    required this.oeffnen,
    this.offen = false,
  });
  final String? haus;
  final List<Zaehler> zaehler;
  final Rolle rolle;
  final void Function(Zaehler z) oeffnen;
  final bool offen;

  @override
  Widget build(BuildContext context) {
    final verbrauch = zaehler.where((z) => z.kategorie == Kategorie.verbraucher || z.kategorie == Kategorie.allgemein);
    final summe = verbrauch.fold<double>(0, (a, z) => a + (z.heute.kwh ?? 0));
    final jetzt = verbrauch.fold<double>(0, (a, z) => a + (z.online ? (z.leistungW ?? 0) : 0));
    final offline = zaehler.where((z) => !z.online).length;
    return Card(
      child: ExpansionTile(
        initiallyExpanded: offen,
        leading: const Icon(Icons.apartment_outlined),
        title: Text('${hausText(haus)} · ${rolle == Rolle.alle ? 'alle Zähler' : 'Zähler der STWEG'}'),
        subtitle: Text(
          '${zaehler.length} Zähler · jetzt ${leistungText(jetzt)} · heute ${kwhText(summe)}'
          '${offline > 0 ? ' · $offline offline' : ''}',
        ),
        children: [
          for (final z in zaehler)
            ListTile(
              leading: OnlinePunkt(online: z.online),
              title: Text(z.name),
              subtitle: Text('${z.kategorie.text} · heute ${kwhText(z.heute.kwh)}'),
              trailing: Text(z.online ? leistungText(z.leistungW) : 'offline'),
              onTap: () => oeffnen(z),
            ),
        ],
      ),
    );
  }
}
