import 'package:darts_counter/data/analytics.dart';
import 'package:darts_counter/data/match_controller.dart';
import 'package:darts_counter/data/storage.dart';
import 'package:darts_counter/games/engine.dart';
import 'package:darts_counter/games/x01.dart';
import 'package:darts_counter/models/dart.dart';
import 'package:darts_counter/models/player.dart';
import 'package:darts_counter/ui/celebration_fx.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

late GamePlayer simon;
late GamePlayer max;

/// Spielt ein X01-Match (First to 1 Leg) mit [start] Punkten; Simon gewinnt mit T20-Aufnahmen.
void playX01(int start) {
  final c = MatchController(
    config: GameConfig('x01', {'start': start, 'doubleOut': false, 'legs': 1}),
    players: [simon, max],
  );
  while (!c.engine.finished) {
    final p = c.engine.cur;
    if (p == 1) {
      c.throwDart(const Dart(0, 1));
      continue;
    }
    final rest = (c.engine as X01Game).scores[0];
    c.throwDart(rest > 60
        ? const Dart(20, 3)
        : rest > 20
            ? const Dart(20, 1)
            : Dart(rest, 1));
  }
  c.commitStats();
}

/// High Score über 5 Runden; Simon wirft 60er, Max 1er.
void playHighScore() {
  final c = MatchController(
    config: const GameConfig('highscore', {'rounds': 5}),
    players: [simon, max],
  );
  while (!c.engine.finished) {
    c.throwDart(c.engine.cur == 0 ? const Dart(20, 3) : const Dart(1, 1));
  }
  c.commitStats();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.init();
    final a = Store.ensureProfile('Simon');
    final b = Store.ensureProfile('Max');
    simon = GamePlayer(a.id, a.name, 0xFF5AA9FF);
    max = GamePlayer(b.id, b.name, 0xFFF5C84C);
  });

  group('Statistik nach Modus filtern', () {
    test('Filter-Auswahl enthält gespielte Modi und X01-Varianten', () {
      playX01(301);
      playX01(501);
      playHighScore();
      final f = Analytics.filtersFor(simon.profileId);
      expect(f.map((x) => x.label).toList(), ['Alle Modi', 'X01', '301', '501', 'High Score']);
      expect(Analytics.filtersForPair(simon.profileId, max.profileId), f);
    });

    test('Nur eine X01-Variante → keine Unter-Chips', () {
      playX01(501);
      playX01(501);
      expect(Analytics.filtersFor(simon.profileId).map((x) => x.label), ['Alle Modi', 'X01']);
    });

    test('Spielerwerte je Modus und je Startpunktzahl', () {
      playX01(301);
      playX01(501);
      playX01(501);
      playHighScore();
      final all = Analytics.statsFor(simon.profileId, Period.all);
      expect(all.x01.matches, 3);
      expect(all.modes['highscore']?.played, 1);

      final x301 = Analytics.statsFor(simon.profileId, Period.all, f: const StatsFilter(mode: 'x01', start: 301));
      expect(x301.x01.matches, 1);
      expect(x301.modes.keys, ['x01']);

      final hs = Analytics.statsFor(simon.profileId, Period.all, f: const StatsFilter(mode: 'highscore'));
      expect(hs.x01.matches, 0);
      expect(hs.modes['highscore']?.wins, 1);

      expect(Analytics.history(simon.profileId, f: const StatsFilter(mode: 'x01', start: 501)).length, 2);
      expect(Analytics.history(simon.profileId, f: const StatsFilter(mode: 'highscore')).length, 1);
      expect(Analytics.timeline(simon.profileId, Period.all, f: const StatsFilter(mode: 'highscore')), isEmpty);
    });

    test('Direktvergleich zählt alle Modi, X01-Werte nur aus X01', () {
      playX01(301);
      playX01(501);
      playHighScore();
      final h = Analytics.headToHead(simon.profileId, max.profileId);
      expect(h.matches, 3);
      expect(h.x01Matches, 2);
      expect(h.wins, [3, 0]);

      final hs = Analytics.headToHead(simon.profileId, max.profileId, f: const StatsFilter(mode: 'highscore'));
      expect(hs.matches, 1);
      expect(hs.x01Matches, 0);

      final x5 = Analytics.headToHead(simon.profileId, max.profileId, f: const StatsFilter(mode: 'x01', start: 501));
      expect(x5.matches, 1);
      expect(x5.avg[0].average, greaterThan(150));
    });
  });

  group('Jubel-Stufen', () {
    test('Eigene Animation je 10 Punkte ab 100', () {
      expect(fxForScore(99), isNull);
      expect(fxForScore(100), Fx.ton100);
      expect(fxForScore(109), Fx.ton100);
      expect(fxForScore(110), Fx.ton110);
      expect(fxForScore(125), Fx.ton120);
      expect(fxForScore(139), Fx.ton130);
      expect(fxForScore(140), Fx.ton140);
      expect(fxForScore(157), Fx.ton150);
      expect(fxForScore(160), Fx.ton160);
      expect(fxForScore(177), Fx.ton170);
      expect(fxForScore(180), isNull, reason: '180 behält die große Show');
      expect({for (var v = 100; v < 180; v += 10) fxForScore(v)!.label}.length, 8);
    });

    test('High Finish gestaffelt, 170 ist der Big Fish', () {
      expect(fxForFinish(99), isNull);
      expect(fxForFinish(100), Fx.finish);
      expect(fxForFinish(130), Fx.bigFinish);
      expect(fxForFinish(161), Fx.monsterFinish);
      expect(fxForFinish(167), Fx.monsterFinish);
      expect(fxForFinish(170), Fx.bigFish);
      expect(Fx.bigFish.label, 'BIG FISH');
    });
  });
}
