// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:rosenweg_basis/rosenweg_basis.dart';

import 'energie_api.dart';

/// Feste Warnungen als Benachrichtigung (Entscheid E4 b; kein Push-Dienst,
/// kein ntfy): Android etwa alle 15 Minuten im Hintergrund, iOS wann iOS
/// will, am Computer alle 5 Minuten, solange die App laeuft. Nie auf
/// geteilten Telefonen.
///
///  * Bewohner: „Dein Zähler ist offline“, „Hoher Verbrauch“ fuer die
///    eigenen Zaehler. Die Telegram-Waechter der Technik bleiben daneben.
///  * Technik (voller Zugriff): zusaetzlich „offline“ aller Zaehler.
///
/// Gemeldet wird jede Warnung einmal, wenn sie neu ist; endet sie und kommt
/// wieder, kommt auch die Benachrichtigung wieder. Beim allerersten Lauf
/// merkt sich die Abfrage nur den Stand.
Future<void> energieAbfrage(HintergrundKontext k) async {
  final warnungen = await EnergieApi(k.sitzung.api).warnungen();
  final neu = (await Neuigkeiten(
    k.speicher,
    'warnungen',
  ).vergleichen({for (final w in warnungen) w.schluessel: 'aktiv'})).toSet();
  for (final w in warnungen) {
    if (!neu.contains(w.schluessel)) continue;
    await Benachrichtigung.zeigen(
      id: Benachrichtigung.idFuer('warnung-${w.schluessel}'),
      titel: w.offline ? (w.eigen ? 'Dein Zähler ist offline' : 'Zähler offline') : 'Hoher Verbrauch',
      text: w.offline ? '${w.name}: seit einer Weile keine Messwerte.' : '${w.name}: ${w.text}',
      ziel: 'zaehler/${w.zaehler}',
    );
  }
}
