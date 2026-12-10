import 'package:darts_counter/data/callouts.dart';
import 'package:darts_counter/data/match_controller.dart';
import 'package:darts_counter/data/mode_report.dart';
import 'package:darts_counter/data/storage.dart';
import 'package:darts_counter/games/catalog.dart';
import 'package:darts_counter/games/dart_letters.dart';
import 'package:darts_counter/games/engine.dart';
import 'package:darts_counter/models/dart.dart';
import 'package:darts_counter/models/player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const a = GamePlayer('a', 'Anna', 0xFF5AA9FF);
const b = GamePlayer('b', 'Ben', 0xFFF5C84C);
const c = GamePlayer('c', 'Cleo', 0xFF7ED957);

DartLettersGame build([List<GamePlayer> players = const [a, b]]) =>
    buildEngine(const GameConfig('dart', {}), players, 0, 1) as DartLettersGame;

/// Wirft eine Aufnahme mit der Summe [s] (aus Single-Feldern, max. 60).
ThrowEvent visit(GameEngine g, int s) {
  assert(s <= 60);
  final parts = [s ~/ 3 + (s % 3 > 0 ? 1 : 0), s ~/ 3 + (s % 3 > 1 ? 1 : 0), s ~/ 3];
  late ThrowEvent ev;
  for (final p in parts) {
    ev = g.apply(Dart(p, 1));
  }
  return ev;
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.init();
  });

  test('Katalog: DART ist ein Minispiel ab 2 Spielern', () {
    final m = modeById('dart');
    expect(m.name, 'DART');
    expect(m.category, ModeCategory.mini);
    expect(m.minPlayers, 2);
  });

  test('Erster Wurf legt vor, Überbieten wechselt den Spieler', () {
    final g = build();
    expect(g.target, isNull);
    expect(g.hint!.label, 'Vorlegen');
    visit(g, 40);
    expect(g.target, 40);
    expect(g.cur, 1);
    expect(g.hint!.text, contains('41'));
    visit(g, 41);
    expect(g.letters, [0, 0]);
    expect(g.target, 41);
    expect(g.cur, 0);
  });

  test('Gleich viel reicht nicht: Buchstabe und sofort neu gegen den eigenen Wurf', () {
    final g = build();
    visit(g, 60);
    final ev = visit(g, 60);
    expect(ev.bust, isTrue);
    expect(g.letters[1], 1);
    expect(g.lettersOf(1), 'D');
    expect(g.cur, 1, reason: 'B wirft sofort noch einmal');
    expect(g.target, 60);
    expect(g.hint!.text, contains('dein letzter Wurf'));
  });

  test('Ziel wird nach Fehlwurf leichter (eigener letzter Wurf)', () {
    final g = build();
    visit(g, 60); // A legt 60 vor
    visit(g, 40); // B: D, Ziel 40
    expect(g.target, 40);
    visit(g, 30); // B: A, Ziel 30
    expect(g.letters[1], 2);
    expect(g.target, 30);
    expect(g.cur, 1);
    visit(g, 31); // B schafft es
    expect(g.letters[1], 2);
    expect(g.cur, 0);
    expect(g.target, 31);
  });

  test('Zwei Spieler: DART voll = Spiel vorbei, der andere gewinnt', () {
    final g = build();
    visit(g, 60);
    for (final s in [50, 40, 30]) {
      visit(g, s);
      expect(g.finished, isFalse);
    }
    final ev = visit(g, 20);
    expect(g.isOut(1), isTrue);
    expect(ev.gameOver, isTrue);
    expect(g.finished, isTrue);
    final r = g.results();
    expect(r.first.playerIndex, 0);
    expect(r.first.won, isTrue);
    expect(r.last.value, 'DART – raus');
  });

  test('Drei Spieler: Ausgeschiedener wird übersprungen, Nächster muss seinen letzten Wurf überbieten', () {
    final g = build([a, b, c]);
    visit(g, 60); // A
    for (final s in [50, 40, 30, 20]) {
      visit(g, s); // B scheitert 4x → raus mit 20
    }
    expect(g.isOut(1), isTrue);
    expect(g.finished, isFalse);
    expect(g.cur, 2, reason: 'C ist dran');
    expect(g.target, 20);
    visit(g, 21); // C überbietet
    expect(g.cur, 0, reason: 'B wird übersprungen');
    expect(g.target, 21);
    // A scheitert viermal → C gewinnt
    for (final s in [10, 9, 8, 7]) {
      visit(g, s);
    }
    expect(g.finished, isTrue);
    final r = g.results();
    expect([for (final x in r) x.playerIndex], [2, 0, 1]);
    expect(r.first.won, isTrue);
  });

  test('Anzeige: Buchstaben, Rest und letzte Aufnahme', () {
    final g = build();
    visit(g, 45);
    visit(g, 45);
    expect(g.mainValue(1), 'D···');
    expect(g.subLine(1), 'Noch 3 Buchstaben');
    expect(g.cardStat(0), '45');
    expect(g.input.kind, InputKind.full);
  });

  test('180 kann nicht überboten werden', () {
    final g = build();
    for (var i = 0; i < 3; i++) {
      g.apply(const Dart(20, 3));
    }
    expect(g.target, 180);
    expect(g.hint!.text, contains('nicht mehr möglich'));
  });

  test('Undo über MatchController stellt den Stand wieder her', () {
    final ctl = MatchController(config: const GameConfig('dart', {}), players: const [a, b]);
    for (final f in [20, 20, 20, 10, 10, 10]) {
      ctl.throwDart(Dart(f, 1));
    }
    final e = ctl.engine as DartLettersGame;
    expect(e.letters[1], 1);
    ctl.undo();
    final e2 = ctl.engine as DartLettersGame;
    expect(e2.letters[1], 0);
    expect(e2.turn.length, 2);
  });

  test('Statistik und Ansage der Aufnahme', () {
    final g = build();
    final darts = <Dart>[];
    for (final f in [20, 20, 20, 19, 19, 19]) {
      darts.add(Dart(f, 1));
    }
    final rep = ModeReport.build(
        config: const GameConfig('dart', {}), players: const [a, b], startIndex: 0, seed: 1, darts: darts)!;
    for (final d in darts) {
      g.apply(d);
    }
    final rows = modeRows(rep, g.results());
    expect(rows.map((r) => r.label), containsAll(['Average', 'Beste Aufnahme', '100+ / 140+ / 180']));

    final g2 = build();
    g2.apply(const Dart(20, 3));
    g2.apply(const Dart(20, 1));
    final ev = g2.apply(const Dart(20, 1));
    expect(Callouts.soundsFor(ev, g2), contains('100'));
  });
}
