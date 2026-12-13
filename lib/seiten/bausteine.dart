// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';
import 'package:url_launcher/url_launcher.dart';

import '../daten.dart';

/// Rechnungen gibt es nur in Rosenweg ZEV (Entscheid E5): Link dorthin
/// (App-Link; ohne die App oeffnet sich die Web-Seite).
final zevRechnungen = Uri.parse('https://pwa.rosenweg4303.ch/zev-meine-rechnungen.html');

/// Grosser Wert mit Titel, z. B. „Jetzt · 812 W“.
class Wert extends StatelessWidget {
  const Wert({super.key, required this.titel, required this.wert, this.unten, this.farbe, this.gross = false});
  final String titel;
  final String wert;
  final String? unten;
  final Color? farbe;
  final bool gross;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final f = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(titel, style: t.labelMedium?.copyWith(color: f.onSurfaceVariant)),
        Text(
          wert,
          style: (gross ? t.headlineMedium : t.titleLarge)?.copyWith(fontWeight: FontWeight.w600, color: farbe),
        ),
        if (unten != null) Text(unten!, style: t.bodySmall?.copyWith(color: f.onSurfaceVariant)),
      ],
    );
  }
}

/// Feste Warnungen (offline, hoher Verbrauch) als Leiste.
class WarnLeiste extends StatelessWidget {
  const WarnLeiste({super.key, required this.warnungen, this.antippen});
  final List<Warnung> warnungen;
  final void Function(Warnung w)? antippen;

  @override
  Widget build(BuildContext context) {
    if (warnungen.isEmpty) return const SizedBox.shrink();
    final f = Theme.of(context).colorScheme;
    return Card(
      color: RosenwegFarben.warnung.withValues(alpha: 0.12),
      child: Column(
        children: [
          for (final w in warnungen)
            ListTile(
              leading: Icon(w.offline ? Icons.portable_wifi_off : Icons.trending_up, color: RosenwegFarben.warnung),
              title: Text(w.text),
              subtitle: w.seit == null ? null : Text('seit ${zeitpunktText(w.seit!)}'),
              trailing: antippen == null ? null : Icon(Icons.chevron_right, color: f.onSurfaceVariant),
              onTap: antippen == null ? null : () => antippen!(w),
            ),
        ],
      ),
    );
  }
}

/// „Geschätzte Kosten …“ und der Link zu den Rechnungen in Rosenweg ZEV.
class KostenHinweis extends StatelessWidget {
  const KostenHinweis({super.key, required this.tarif});
  final Tarif tarif;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final f = Theme.of(context).colorScheme;
    final text = tarif.hatPreis
        ? '${(tarif.hinweis ?? 'Geschätzte Kosten').replaceAll(RegExp(r'\.$'), '')}. Preis: ${tarif.quelleText}'
              '${tarif.bezug != null ? ', ${(tarif.bezug! * 100).toStringAsFixed(1)} Rp./kWh' : ''}.'
        : 'Für dieses Haus ist kein Strompreis hinterlegt, darum ohne Kosten.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: t.bodySmall?.copyWith(color: f.onSurfaceVariant)),
        if (tarif.quelle == 'zev')
          TextButton.icon(
            onPressed: () => launchUrl(zevRechnungen, mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.receipt_long_outlined),
            label: const Text('Rechnungen in Rosenweg ZEV'),
          ),
      ],
    );
  }
}

/// Kleiner Punkt: gruen online, grau offline.
class OnlinePunkt extends StatelessWidget {
  const OnlinePunkt({super.key, required this.online});
  final bool online;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: online ? 'online' : 'offline',
    child: Icon(Icons.circle, size: 10, color: online ? RosenwegFarben.gut : Theme.of(context).colorScheme.outline),
  );
}

/// Text zum Stand der Live-Werte (MQTT oder Abfrage).
String liveText({required bool perMqtt, DateTime? stand}) {
  final s = stand == null ? '' : ' · Stand ${zeitpunktText(stand)}';
  return perMqtt ? 'live$s' : 'alle 10 Sekunden abgefragt$s';
}
