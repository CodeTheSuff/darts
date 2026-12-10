import '../models/dart.dart';
import 'engine.dart';

// ======================================================================
// DART – Überbieten
// ======================================================================

/// Modus „DART“: Jeder muss die letzte Aufnahme überbieten (mindestens 1 Punkt mehr).
///
/// - Wer zuerst wirft (nach dem Ausbullen), legt frei vor.
/// - Schafft der Nächste mehr Punkte, ist sein Wert das neue Ziel für den Spieler danach.
/// - Schafft er es nicht (gleich viel reicht nicht), bekommt er den nächsten Buchstaben von
///   D-A-R-T und wirft sofort noch einmal – Ziel ist dann sein eigener, zu niedriger Wurf.
/// - Wer DART voll hat, scheidet aus; der Nächste muss dessen letzten Wurf überbieten.
/// - Wer als Letzter übrig ist, gewinnt.
class DartLettersGame extends GameEngine {
  DartLettersGame(super.players, super.config, {super.startIndex, super.seed}) {
    letters = List.filled(n, 0);
    lastScore = List<int?>.filled(n, null);
    bestVisit = List.filled(n, 0);
    outOrder = [];
  }

  static const word = 'DART';

  /// Buchstaben pro Spieler (0–4).
  late List<int> letters;

  /// Letzte Aufnahme pro Spieler (null = noch nicht geworfen).
  late List<int?> lastScore;
  late List<int> bestVisit;

  /// Ausgeschiedene Spieler in der Reihenfolge ihres Ausscheidens.
  late List<int> outOrder;

  /// Wert, der überboten werden muss (null = freier Wurf, z. B. beim allerersten Wurf).
  int? target;

  /// Wer das Ziel geworfen hat.
  int? targetBy;

  @override
  bool isOut(int i) => letters[i] >= word.length;

  int get aliveCount => List.generate(n, (i) => !isOut(i)).where((x) => x).length;

  /// Buchstaben eines Spielers als Text, z. B. „DA“ (leer = noch keiner).
  String lettersOf(int i) => word.substring(0, letters[i].clamp(0, word.length));

  @override
  void onDart(Dart d, ThrowEvent ev) {}

  @override
  void onTurnComplete(ThrowEvent ev) {
    final p = cur;
    final name = players[p].name;
    final s = sumOf(turn);
    lastScore[p] = s;
    if (s > bestVisit[p]) bestVisit[p] = s;
    final old = target;
    if (old == null || s > old) {
      target = s;
      targetBy = p;
      ev.message = old == null ? '$name legt $s vor' : '$name überbietet $old mit $s';
      return; // normaler Wechsel zum Nächsten
    }
    // Nicht überboten: Buchstabe, eigener Wurf wird das neue Ziel.
    letters[p]++;
    target = s;
    targetBy = p;
    ev.bust = true;
    if (isOut(p)) {
      outOrder.add(p);
      if (aliveCount <= 1) {
        final w = List.generate(n, (i) => i).firstWhere((i) => !isOut(i), orElse: () => p);
        ev.message = '$name hat DART – ${players[w].name} gewinnt!';
        finishGame();
        return;
      }
      ev.message = '$name hat DART und ist raus!';
      return; // Der Nächste muss die $s überbieten.
    }
    ev.message = '$name: $s reicht nicht für $old – ${word[letters[p] - 1]}';
    endTurn(ev, next: p);
  }

  @override
  String get title => 'DART';

  @override
  String get subtitle => n > 2 ? 'Überbieten · noch $aliveCount im Spiel' : 'Überbieten';

  @override
  String mainValue(int i) {
    final k = letters[i].clamp(0, word.length);
    return word.substring(0, k) + '·' * (word.length - k);
  }

  @override
  String? subLine(int i) {
    if (isOut(i)) return 'Raus';
    final left = word.length - letters[i];
    return 'Noch $left ${left == 1 ? 'Buchstabe' : 'Buchstaben'}';
  }

  @override
  String? cardStat(int i) => lastScore[i] == null ? null : '${lastScore[i]}';

  @override
  Hint? get hint {
    final t = target;
    if (t == null) return const Hint('Vorlegen', 'Freier Wurf – so viele Punkte wie möglich', strong: true);
    final need = t + 1;
    if (need > 180) {
      return Hint('Ziel', '$t überbieten – nicht mehr möglich', strong: true);
    }
    final by = targetBy == cur ? 'dein letzter Wurf' : players[targetBy!].name;
    return Hint('Ziel', 'Mindestens $need ($by: $t)', strong: true);
  }

  @override
  List<PlayerResult> results() {
    final list = [
      for (var i = 0; i < n; i++)
        PlayerResult(
          playerIndex: i,
          value: isOut(i) ? 'DART – raus' : (letters[i] == 0 ? 'Ohne Buchstaben' : lettersOf(i)),
          detail: 'Beste Aufnahme ${bestVisit[i]}',
          metric: bestVisit[i],
        )
    ];
    return rankBy(list, (r) {
      final i = r.playerIndex;
      if (!isOut(i)) return 1000 - letters[i];
      return outOrder.indexOf(i);
    });
  }
}
