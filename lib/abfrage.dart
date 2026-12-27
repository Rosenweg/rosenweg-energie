// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:rosenweg_basis/rosenweg_basis.dart';

import 'energie_api.dart';

/// Feste Warnungen als Benachrichtigung (Entscheid E4 b; kein Push-Dienst,
/// kein ntfy): Android etwa alle 15 Minuten im Hintergrund, iOS wann iOS
/// will, am Computer alle 5 Minuten, solange die App laeuft. Nie auf
/// geteilten Telefonen.
///
///  * Bewohner: „Ihr Zähler ist offline“, „Hoher Verbrauch“ fuer die
///    eigenen Zaehler. Die Telegram-Waechter der Technik bleiben daneben.
///  * Technik (voller Zugriff): zusaetzlich „offline“ aller Zaehler.
///
/// Gemeldet wird jede Warnung einmal, wenn sie neu ist; endet sie und kommt
/// wieder, kommt auch die Benachrichtigung wieder. Beim allerersten Lauf
/// merkt sich die Abfrage nur den Stand.
///
/// Heizstab-Regelung (`art: regelung`, Website docs/energie-api.md 8.3):
/// jede neue Meldung (neues `seit`) ist eine eigene Benachrichtigung
/// „Heizstab“ mit dem Text der API („Heizstab 35 % → 40 % · 1.3 kW“); sie
/// ersetzt die vorige des gleichen Zaehlers. Nicht gemeldet: der erste Stand
/// nach dem Einrichten (`ereignis` null) und Meldungen, die schon aelter als
/// [regelungHoechstens] sind (z. B. nach einem Update der App).
///
/// Was nicht mehr gilt, verschwindet still aus den Benachrichtigungen
/// ([AktiveMeldungen]; Entscheid Stefan 27.12.2026). Warnung vorbei = weg.
Future<void> energieAbfrage(HintergrundKontext k, {DateTime? jetzt}) async {
  final warnungen = await EnergieApi(k.sitzung.api).warnungen();
  final neu = (await Neuigkeiten(
    k.speicher,
    'warnungen',
  ).vergleichen({for (final w in warnungen) w.schluessel: w.vergleichswert})).toSet();
  final meldungen = k.meldungen('warnungen');
  await meldungen.abgleichen([for (final w in warnungen) 'warnung-${w.schluessel}']);
  final nun = jetzt ?? DateTime.now();
  for (final w in warnungen) {
    if (!neu.contains(w.schluessel)) continue;
    if (w.regelung) {
      final seit = w.seit;
      if (w.ereignis == null || (seit != null && nun.difference(seit) > regelungHoechstens)) continue;
    }
    await meldungen.zeigen(
      schluessel: 'warnung-${w.schluessel}',
      titel: w.titel,
      text: w.meldung,
      ziel: 'zaehler/${w.zaehler}',
    );
  }
}

/// Aeltere Meldungen der Regelung kommen nicht mehr als Benachrichtigung.
const regelungHoechstens = Duration(hours: 2);
