import 'package:darts_counter/data/match_controller.dart';
import 'package:darts_counter/data/storage.dart';
import 'package:darts_counter/games/engine.dart';
import 'package:darts_counter/games/x01.dart';
import 'package:darts_counter/models/dart.dart';
import 'package:darts_counter/models/player.dart';
import 'package:darts_counter/net/link.dart';
import 'package:darts_counter/net/relay.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'net_test_relay.dart';

Future<void> _wait(bool Function() cond, {int ms = 6000}) async {
  for (var i = 0; i < ms ~/ 20 && !cond(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

const _players = [
  GamePlayer('a', 'Anna', 0xFF5AA9FF),
  GamePlayer('b', 'Ben', 0xFFFF5C8A),
  GamePlayer('c', 'Cleo', 0xFF7CFFB2),
];

/// Wer am Wurf ist, checkt 101 sofort: T17 (51) + Bullseye (50).
void _winLeg(MatchController c) {
  c.throwDart(const Dart(17, 3));
  c.throwDart(const Dart(25, 2));
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.init();
  });

  group('X01: Anwurf reihum', () {
    test('Neues Set beginnt der nächste Spieler – auch zu dritt mit 2 Legs je Set', () {
      final c = MatchController(
        config: GameConfig('x01', {'start': 101, 'doubleOut': true, 'legs': 2, 'format': 'sets', 'sets': 5}),
        players: _players,
      );
      final g = c.engine as X01Game;
      final starters = <int>[g.cur];
      // Der jeweils Anwerfende gewinnt sein Leg sofort.
      for (var leg = 0; leg < 6; leg++) {
        _winLeg(c);
        if (g.finished) break;
        starters.add(g.cur);
      }
      // Legs 1–2 = Set 1, Legs 3–4 = Set 2 …: der Anwurf wandert immer weiter.
      expect(starters, [0, 1, 2, 0, 1, 2, 0]);
    });

    test('Ohne Sets bleibt es reihum', () {
      final c = MatchController(
        config: GameConfig('x01', {'start': 101, 'doubleOut': true, 'legs': 5}),
        players: _players,
      );
      final g = c.engine as X01Game;
      final starters = <int>[g.cur];
      for (var leg = 0; leg < 4; leg++) {
        _winLeg(c);
        starters.add(g.cur);
      }
      expect(starters, [0, 1, 2, 0, 1]);
    });
  });

  group('Waschmaschine', () {
    test('Erkennung: 20, 5, 1 als Singles in beliebiger Reihenfolge', () {
      expect(isWashingMachine(const [Dart(5, 1), Dart(20, 1), Dart(1, 1)]), isTrue);
      expect(isWashingMachine(const [Dart(1, 1), Dart(5, 1), Dart(20, 1)]), isTrue);
      expect(isWashingMachine(const [Dart(20, 3), Dart(5, 1), Dart(1, 1)]), isFalse);
      expect(isWashingMachine(const [Dart(20, 1), Dart(20, 1), Dart(1, 1)]), isFalse);
      expect(isWashingMachine(const [Dart(20, 1), Dart(5, 1)]), isFalse);
    });

    test('X01 meldet die Waschmaschine am Ende der Aufnahme', () {
      final c = MatchController(
        config: GameConfig('x01', {'start': 501, 'doubleOut': true, 'legs': 1}),
        players: _players.take(2).toList(),
      );
      c.throwDart(const Dart(5, 1));
      c.throwDart(const Dart(20, 1));
      final ev = c.throwDart(const Dart(1, 1));
      expect(ev.turnEnded, isTrue);
      expect(ev.celebration, Celebration.washingMachine);
      expect(ev.celebrationValue, 26);
      expect((c.engine as X01Game).scores[0], 475);
    });

    test('Eine echte Aufnahme ab 100 hat Vorrang (keine Waschmaschine)', () {
      final c = MatchController(
        config: GameConfig('x01', {'start': 501, 'doubleOut': true, 'legs': 1}),
        players: _players.take(2).toList(),
      );
      c.throwDart(const Dart(20, 3));
      c.throwDart(const Dart(20, 3));
      final ev = c.throwDart(const Dart(1, 1));
      expect(ev.celebration, Celebration.ton);
    });
  });

  group('Host übergeben', () {
    final links = <Link>[];
    Link mk({String? device}) {
      final l = Link.forTest()..deviceForTest = device;
      links.add(l);
      return l;
    }

    tearDown(() async {
      for (final l in links) {
        await l.stop();
      }
      links.clear();
    });

    /// Der Gast übernimmt wie die App: Stand annehmen, danach Host werden.
    void acceptHandover(Link g, List<Map<String, dynamic>> got) {
      g.onHandover = (msg) async {
        got.add(msg);
        Future<void>(() => g.takeOverHost(msg));
        return true;
      };
    }

    test('Online: gleicher Raum-Code, bisheriger Host wird Gast ohne neue Freigabe', () async {
      RelayClient.retryDelays = const [Duration(milliseconds: 50)];
      final relay = await TestRelay.start();
      addTearDown(relay.stop);
      Store.serverUrl = relay.url;

      final host = mk();
      final asked = <String>[];
      host.onJoinRequest = (d, n) async {
        asked.add(d);
        return true;
      };
      host.trustAll = false;
      host.hostState = () => {'match': {'n': 1}, 'tournament': null};
      await host.startOnlineHost();
      final room = host.code!;

      final g = mk(device: 'g1');
      final states = <Map<String, dynamic>>[];
      g.onState = states.add;
      g.hostState = () => {'match': {'n': 2}, 'tournament': null};
      final got = <Map<String, dynamic>>[];
      acceptHandover(g, got);
      expect(await g.joinOnline(room), isTrue);
      await _wait(() => states.isNotEmpty);
      expect(host.peers.single.canHost, isTrue);

      final hostStates = <Map<String, dynamic>>[];
      host.onState = hostStates.add;
      final err = await host.handOver('g1', {'match': {'n': 1}});
      expect(err, isNull);
      expect(got.single['room'], room);
      expect(got.single['match'], {'n': 1});

      await _wait(() => g.isHost && g.isConnected && host.isClient && host.isConnected && hostStates.isNotEmpty);
      expect(g.isHost, isTrue);
      expect(g.code, room, reason: 'Online bleibt der Raum-Code gleich');
      expect(host.isClient, isTrue);
      expect(host.isConnected, isTrue);
      expect(hostStates.last['hostDevice'], 'g1');
      expect((hostStates.last['match'] as Map)['n'], 2);
      expect(asked, ['g1'], reason: 'Der bisherige Host braucht keine neue Freigabe');
    });

    test('Ältere App beim Gast: Übergabe wird abgelehnt', () async {
      RelayClient.retryDelays = const [Duration(milliseconds: 50)];
      final relay = await TestRelay.start();
      addTearDown(relay.stop);
      Store.serverUrl = relay.url;
      final host = mk();
      host.hostState = () => {'match': null, 'tournament': null};
      await host.startOnlineHost();
      final g = mk(device: 'g1')..compat = 4;
      var s = 0;
      g.onState = (_) => s++;
      expect(await g.joinOnline(host.code!), isTrue);
      await _wait(() => s > 0);
      expect(host.peers.single.canHost, isFalse);
      final err = await host.handOver('g1', const {});
      expect(err, contains('3.3.0'));
      expect(host.isHost, isTrue);
    });

    test('WLAN: neuer Host öffnet seinen Raum, bisheriger Host verbindet sich dorthin', () async {
      Link.searchOnRetry = false;
      final host = mk();
      host.hostState = () => {'match': {'n': 1}, 'tournament': null};
      await host.startHost(preferredPort: 0);

      final g = mk(device: 'g1');
      var s = 0;
      g.onState = (_) => s++;
      g.hostState = () => {'match': {'n': 2}, 'tournament': null};
      final got = <Map<String, dynamic>>[];
      acceptHandover(g, got);
      expect(await g.join('127.0.0.1', host.port, host.code!), isTrue);
      await _wait(() => s > 0);

      final hostStates = <Map<String, dynamic>>[];
      host.onState = hostStates.add;
      expect(await host.handOver('g1', const {}), isNull);
      expect(got.single['mode'], 'lan');
      await _wait(() => g.isHost && host.isClient && host.isConnected && hostStates.isNotEmpty, ms: 10000);
      expect(g.isHost, isTrue);
      expect(host.isConnected, isTrue);
      expect(hostStates.last['hostDevice'], 'g1');
    });
  });
}
