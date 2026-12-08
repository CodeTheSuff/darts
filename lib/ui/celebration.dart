import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/sound.dart';
import '../data/storage.dart';
import '../games/engine.dart';
import '../models/dart.dart';
import 'celebration_fx.dart';
import 'dartboard.dart';
import 'theme.dart';

enum CelebrationKind { ton, ton40, max180, highFinish, legWon, match, washingMachine }

CelebrationKind kindOf(Celebration c) => switch (c) {
      Celebration.ton => CelebrationKind.ton,
      Celebration.ton40 => CelebrationKind.ton40,
      Celebration.max180 => CelebrationKind.max180,
      Celebration.highFinish => CelebrationKind.highFinish,
      Celebration.legWon => CelebrationKind.legWon,
      Celebration.washingMachine => CelebrationKind.washingMachine,
    };

/// Jubel-Ton zur Animation (null = keiner, weil die eigenen Ansagen ihn ersetzen).
String? celebrationSound(CelebrationKind k) {
  if (Store.announce &&
      (k == CelebrationKind.ton ||
          k == CelebrationKind.ton40 ||
          k == CelebrationKind.max180 ||
          k == CelebrationKind.match)) {
    return null;
  }
  return _cheer(k);
}

String _cheer(CelebrationKind k) => switch (k) {
      CelebrationKind.ton => 'ton',
      CelebrationKind.ton40 => 'ton40',
      CelebrationKind.max180 => 'max180',
      CelebrationKind.highFinish => 'finish',
      CelebrationKind.legWon => 'leg',
      CelebrationKind.match => 'win',
      CelebrationKind.washingMachine => 'leg',
    };

class _Burst {
  _Burst(this.t0, this.origin, this.count, this.speed, this.colors, this.seed,
      {this.ring = false, this.rocket = false, this.launchX});
  final double t0;
  final Offset origin; // 0..1
  final int count;
  final double speed;
  final List<Color> colors;
  final int seed;
  final bool ring;

  /// Feuerwerksrakete: steigt vor [t0] vom unteren Rand auf und explodiert bei [origin].
  final bool rocket;
  final double? launchX;

  /// Steigzeit einer Rakete in Sekunden.
  static const climb = 0.55;
}

class _Particle {
  _Particle(this.dir, this.speed, this.size, this.color, this.life, this.streak);
  final Offset dir;
  final double speed;
  final double size;
  final Color color;
  final double life;
  final bool streak;
}

/// Große Belohnungs-Animation. Antippen überspringt.
class CelebrationOverlay extends StatefulWidget {
  const CelebrationOverlay({
    super.key,
    required this.kind,
    required this.name,
    required this.color,
    required this.darts,
    required this.onDone,
    this.value,
    this.label,
  });

  final CelebrationKind kind;
  final String name;
  final Color color;
  final List<Dart> darts;
  final int? value;
  final String? label;
  final VoidCallback onDone;

  @override
  State<CelebrationOverlay> createState() => _CelebrationOverlayState();
}

class _CelebrationOverlayState extends State<CelebrationOverlay> with SingleTickerProviderStateMixin {
  /// Eigene Animation je 10er-Stufe ab 100 bzw. je Finish-Stufe (170 = Big Fish).
  late final Fx? _fx = switch (widget.kind) {
    CelebrationKind.ton || CelebrationKind.ton40 => fxForScore(widget.value),
    CelebrationKind.highFinish => fxForFinish(widget.value),
    _ => null,
  };

  late final double duration = _fx?.duration ?? switch (widget.kind) {
    CelebrationKind.ton => 3.6,
    CelebrationKind.ton40 => 4.1,
    CelebrationKind.max180 => 7.4,
    CelebrationKind.highFinish => 4.3,
    CelebrationKind.legWon => 3.1,
    CelebrationKind.match => 4.4,
    CelebrationKind.washingMachine => 4.6,
  };

  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (duration * 1000).round()),
  );

  late final List<_Burst> _bursts = _makeBursts();
  late final Map<_Burst, List<_Particle>> _particles = {
    for (final b in _bursts) b: _makeParticles(b),
  };

  bool _done = false;

  @override
  void initState() {
    super.initState();
    final snd = celebrationSound(widget.kind);
    if (snd != null) Sound.play(snd);
    _c.forward().whenComplete(_finish);
  }

  void _finish() {
    if (_done) return;
    _done = true;
    widget.onDone();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  List<_Burst> _makeBursts() {
    final col = widget.color;
    final rnd = Random(widget.kind.index * 31 + (widget.value ?? 0));
    const board = Offset(0.5, 0.47);
    final fx = _fx;
    if (fx != null) return _fxBursts(fx, board, rnd);
    switch (widget.kind) {
      case CelebrationKind.ton:
        return [
          _Burst(0.35, board, 70, 1.0, [col, Colors.white], 1),
          _Burst(0.35, board, 0, 1.0, [col], 2, ring: true),
        ];
      case CelebrationKind.ton40:
        return [
          _Burst(0.30, board, 90, 1.2, [col, Colors.white, C.gold], 1),
          _Burst(0.30, board, 0, 1.2, [col], 2, ring: true),
          _Burst(0.75, const Offset(0.25, 0.3), 50, 0.8, [col, Colors.white], 3),
          _Burst(0.95, const Offset(0.75, 0.32), 50, 0.8, [C.gold, Colors.white], 4),
        ];
      case CelebrationKind.max180:
        final list = <_Burst>[
          _Burst(0.30, board, 140, 1.5, [C.gold, Colors.white, col], 1),
          _Burst(0.30, board, 0, 1.6, [C.gold], 2, ring: true),
          _Burst(0.55, board, 0, 1.3, [col], 3, ring: true),
        ];
        // Großes Feuerwerk: Raketen in Wellen über die ganze Dauer
        const palettes = [
          [Color(0xFFFFD166), Colors.white],
          [Color(0xFFFF5C8A), Color(0xFFFFC2D4)],
          [Color(0xFF5AA9FF), Colors.white],
          [Color(0xFF7CFFB2), Color(0xFFE8FFF2)],
          [Color(0xFFB48CFF), Color(0xFFFFD166)],
          [Color(0xFFFF9F43), Color(0xFFFFE0B8)],
        ];
        for (var i = 0; i < 16; i++) {
          final x = 0.12 + rnd.nextDouble() * 0.76;
          // abwechselnd über und unter der Scheibe, damit das Feuerwerk frei sichtbar ist
          final y = i.isEven ? 0.06 + rnd.nextDouble() * 0.14 : 0.74 + rnd.nextDouble() * 0.14;
          list.add(_Burst(
            0.9 + i * 0.36 + rnd.nextDouble() * 0.2,
            Offset(x, y),
            110 + rnd.nextInt(50),
            1.25 + rnd.nextDouble() * 0.45,
            palettes[i % palettes.length],
            40 + i,
            rocket: true,
            launchX: x + (rnd.nextDouble() - 0.5) * 0.12,
          ));
        }
        for (var i = 0; i < 9; i++) {
          list.add(_Burst(
            0.7 + i * 0.32 + rnd.nextDouble() * 0.15,
            Offset(0.15 + rnd.nextDouble() * 0.7, 0.12 + rnd.nextDouble() * 0.5),
            60,
            0.8 + rnd.nextDouble() * 0.4,
            [
              [C.gold, Colors.white],
              [col, Colors.white],
              [const Color(0xFFFF8A5B), C.gold],
              [C.players[(i + 1) % 4], Colors.white],
            ][i % 4],
            10 + i,
          ));
        }
        return list;
      case CelebrationKind.highFinish:
        return [
          _Burst(0.35, board, 100, 1.2, [C.gold, Colors.white, col], 1),
          _Burst(0.35, board, 0, 1.3, [C.gold], 2, ring: true),
          _Burst(1.1, const Offset(0.3, 0.25), 55, 0.8, [C.gold, Colors.white], 3),
          _Burst(1.4, const Offset(0.7, 0.28), 55, 0.8, [col, C.gold], 4),
        ];
      case CelebrationKind.legWon:
        return [
          _Burst(0.3, board, 55, 0.9, [col, Colors.white], 1),
        ];
      case CelebrationKind.washingMachine:
        // Schaum statt Funken: die Blasen malt [_BubblePainter].
        return const [];
      case CelebrationKind.match:
        return [
          for (var i = 0; i < 6; i++)
            _Burst(0.2 + i * 0.35, Offset(0.2 + (i % 3) * 0.3, 0.2 + (i % 2) * 0.25), 70, 1.0,
                [col, C.gold, Colors.white, C.players[(i + 2) % 4]], i + 1),
        ];
    }
  }

  List<_Burst> _fxBursts(Fx fx, Offset board, Random rnd) {
    final acc = fx.accent(widget.color);
    List<_Burst> rockets(int n, double from, double gap, List<List<Color>> pals) => [
          for (var i = 0; i < n; i++)
            () {
              final x = 0.14 + rnd.nextDouble() * 0.72;
              final y = i.isEven ? 0.07 + rnd.nextDouble() * 0.12 : 0.76 + rnd.nextDouble() * 0.1;
              return _Burst(from + i * gap + rnd.nextDouble() * 0.15, Offset(x, y), 90 + rnd.nextInt(40),
                  1.1 + rnd.nextDouble() * 0.4, pals[i % pals.length], 40 + i,
                  rocket: true, launchX: x + (rnd.nextDouble() - 0.5) * 0.1);
            }(),
        ];
    switch (fx) {
      case Fx.ton100:
        return [_Burst(0.35, board, 70, 1.0, [acc, Colors.white], 1)];
      case Fx.ton110:
        return [_Burst(0.32, board, 60, 1.1, [acc, Colors.white], 1)];
      case Fx.ton120:
        return [_Burst(1.2, board, 80, 1.2, [acc, FxColors.pink, Colors.white], 1)];
      case Fx.ton130:
        return [_Burst(0.35, board, 70, 1.1, [acc, const Color(0xFFFFC14D), Colors.white], 1)];
      case Fx.ton140:
        return [
          _Burst(0.30, board, 90, 1.2, [acc, Colors.white, widget.color], 1),
          _Burst(0.30, board, 0, 1.2, [acc], 2, ring: true),
          ...rockets(6, 0.7, 0.45, [
            [C.gold, Colors.white],
            [widget.color, Colors.white],
            [const Color(0xFFFF8A5B), C.gold],
          ]),
        ];
      case Fx.ton150:
        return [
          _Burst(0.3, board, 80, 1.2, [acc, Colors.white], 1),
          _Burst(0.3, board, 0, 1.2, [acc], 2, ring: true),
        ];
      case Fx.ton160:
        return [
          _Burst(1.4, board, 120, 1.6, [acc, Colors.white, FxColors.electric], 1),
          _Burst(1.4, board, 0, 1.6, [Colors.white], 2, ring: true),
        ];
      case Fx.ton170:
        return [
          _Burst(0.30, board, 110, 1.4, [acc, C.gold, Colors.white], 1),
          _Burst(0.30, board, 0, 1.5, [acc], 2, ring: true),
          _Burst(1.0, const Offset(0.22, 0.25), 60, 0.9, [C.gold, Colors.white], 3),
          _Burst(1.3, const Offset(0.78, 0.28), 60, 0.9, [acc, Colors.white], 4),
        ];
      case Fx.finish:
        return [
          _Burst(0.35, board, 100, 1.2, [C.gold, Colors.white, widget.color], 1),
          _Burst(0.35, board, 0, 1.3, [C.gold], 2, ring: true),
        ];
      case Fx.bigFinish:
        return [
          _Burst(0.35, board, 110, 1.3, [C.gold, Colors.white, widget.color], 1),
          _Burst(0.35, board, 0, 1.3, [C.gold], 2, ring: true),
          _Burst(1.1, const Offset(0.3, 0.22), 60, 0.9, [C.gold, Colors.white], 3),
          _Burst(1.4, const Offset(0.7, 0.26), 60, 0.9, [widget.color, C.gold], 4),
        ];
      case Fx.monsterFinish:
        return [
          _Burst(0.35, board, 130, 1.4, [C.gold, Colors.white, widget.color], 1),
          _Burst(0.35, board, 0, 1.5, [C.gold], 2, ring: true),
          ...rockets(9, 0.8, 0.42, [
            [C.gold, Colors.white],
            [const Color(0xFFFF5C8A), const Color(0xFFFFC2D4)],
            [const Color(0xFF5AA9FF), Colors.white],
            [widget.color, Colors.white],
          ]),
        ];
      case Fx.bigFish:
        // Spritzer, wenn der Fisch an der Scheibe vorbeizieht
        return [
          _Burst(2.5, board, 70, 1.0, [const Color(0xFFB3E5FC), Colors.white, C.gold], 1),
          _Burst(2.5, board, 0, 1.1, [const Color(0xFFB3E5FC)], 2, ring: true),
        ];
    }
  }

  List<_Particle> _makeParticles(_Burst b) {
    final rnd = Random(b.seed * 97 + widget.kind.index);
    return List.generate(b.count, (_) {
      final a = rnd.nextDouble() * 2 * pi;
      return _Particle(
        Offset(cos(a), sin(a)),
        b.speed * (b.rocket ? 0.55 + rnd.nextDouble() * 0.5 : 0.35 + rnd.nextDouble() * 0.9),
        b.rocket ? 2.4 + rnd.nextDouble() * 2.8 : 2 + rnd.nextDouble() * 3.5,
        b.colors[rnd.nextInt(b.colors.length)],
        b.rocket ? 1.3 + rnd.nextDouble() * 0.9 : 0.9 + rnd.nextDouble() * 0.9,
        b.rocket ? rnd.nextDouble() < 0.7 : rnd.nextDouble() < 0.45,
      );
    });
  }

  String get _label {
    if (widget.label != null) return widget.label!;
    final fx = _fx;
    if (fx != null) return fx.label;
    return switch (widget.kind) {
      CelebrationKind.ton => 'TON!',
      CelebrationKind.ton40 => 'TON 40!',
      CelebrationKind.max180 => 'ONE HUNDRED AND EIGHTY',
      CelebrationKind.highFinish => 'HIGH FINISH',
      CelebrationKind.legWon => 'LEG GEWONNEN',
      CelebrationKind.match => 'MATCH GEWONNEN',
      CelebrationKind.washingMachine => 'WASCHMASCHINE',
    };
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finish,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value * duration; // Sekunden
          final fadeIn = (t / 0.25).clamp(0.0, 1.0);
          final fadeOut = ((duration - t) / 0.4).clamp(0.0, 1.0);
          final vis = fadeIn * fadeOut;
          final pop = Curves.elasticOut.transform(((t - 0.05) / 0.9).clamp(0.0, 1.0));
          final is180 = widget.kind == CelebrationKind.max180;
          final shakeAmp = is180 ? 10.0 * (1 - ((t - 0.3) / 0.8).clamp(0.0, 1.0)) * (t > 0.3 ? 1 : 0) : 0.0;
          final shake = Offset(sin(t * 63) * shakeAmp, cos(t * 51) * shakeAmp);
          final size = MediaQuery.sizeOf(context);
          final boardSize = min(size.width * 0.74, 320.0);
          final fx = _fx;
          final accent = fx?.accent(widget.color) ?? switch (widget.kind) {
            CelebrationKind.max180 || CelebrationKind.highFinish => C.gold,
            CelebrationKind.washingMachine => _WasherPainter.water,
            _ => widget.color,
          };
          final washer = widget.kind == CelebrationKind.washingMachine;

          return Stack(
            fit: StackFit.expand,
            children: [
              Opacity(
                opacity: vis,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      colors: [
                        accent.withValues(alpha: 0.28),
                        const Color(0xF20A0B0D),
                      ],
                      radius: 0.9,
                    ),
                  ),
                ),
              ),
              if (fx != null)
                Opacity(
                  opacity: fadeOut,
                  child: CustomPaint(painter: FxPainter(fx, t, accent)),
                ),
              Opacity(
                opacity: fadeOut,
                child: CustomPaint(
                  painter: washer ? _BubblePainter(t) : _ParticlePainter(_bursts, _particles, t),
                ),
              ),
              Transform.translate(
                offset: shake,
                child: Opacity(
                  opacity: vis,
                  child: SafeArea(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Transform.scale(
                            scale: 0.6 + 0.4 * pop,
                            child: _GlowText(
                              _label,
                              color: accent,
                              size: is180 || _label.length > 11 ? 22 : 28,
                              spacing: is180 ? 3 : 4,
                            ),
                          ),
                          const SizedBox(height: 18),
                          if (washer)
                            Transform.scale(
                              scale: 0.5 + 0.5 * pop,
                              child: _WashingMachine(t: t, size: boardSize, darts: widget.darts, color: widget.color),
                            )
                          else
                          Transform.rotate(
                            angle: (1 - pop) * -0.5,
                            child: Transform.scale(
                              scale: 0.5 + 0.5 * pop,
                              child: Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: accent.withValues(alpha: 0.45),
                                      blurRadius: 60,
                                      spreadRadius: 6,
                                    ),
                                  ],
                                ),
                                child: Dartboard(size: boardSize, darts: widget.darts, color: widget.color),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          if (widget.value != null)
                            Transform.scale(
                              scale: 0.4 + 0.6 * Curves.elasticOut.transform(((t - 0.25) / 0.9).clamp(0.0, 1.0)),
                              child: _GlowText(
                                '${widget.value}',
                                color: is180 || fx == Fx.bigFish ? C.gold : Colors.white,
                                family: numFont,
                                size: is180 ? 96 : 76,
                                spacing: -2,
                                weight: FontWeight.w800,
                              ),
                            ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 8),
                              Text(widget.name,
                                  style: const TextStyle(
                                      fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white)),
                            ],
                          ),
                          const SizedBox(height: 28),
                          Text('Tippen zum Fortfahren',
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 13)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (fx != null)
                Opacity(
                  opacity: fadeOut,
                  child: CustomPaint(painter: FxPainter(fx, t, accent, front: true)),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _GlowText extends StatelessWidget {
  const _GlowText(this.text,
      {required this.color, required this.size, this.spacing = 0, this.weight = FontWeight.w900, this.family});
  final String text;
  final String? family;
  final Color color;
  final double size;
  final double spacing;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: color,
          fontFamily: family,
          fontSize: size,
          fontWeight: weight,
          letterSpacing: spacing,
          height: 1,
          fontFeatures: tabular,
          shadows: [
            Shadow(color: color.withValues(alpha: 0.8), blurRadius: 24),
            Shadow(color: color.withValues(alpha: 0.5), blurRadius: 48),
          ],
        ),
      ),
    );
  }
}

class _ParticlePainter extends CustomPainter {
  _ParticlePainter(this.bursts, this.particles, this.t);
  final List<_Burst> bursts;
  final Map<_Burst, List<_Particle>> particles;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.shortestSide;
    for (final b in bursts) {
      final dt = t - b.t0;
      final o = Offset(b.origin.dx * size.width, b.origin.dy * size.height);
      if (b.rocket && dt < 0) {
        // Aufsteigende Rakete mit leuchtendem Schweif
        if (dt < -_Burst.climb) continue;
        final k = Curves.easeOut.transform(1 + dt / _Burst.climb);
        final start = Offset((b.launchX ?? b.origin.dx) * size.width, size.height * 1.02);
        final pos = Offset.lerp(start, o, k)!;
        final tail = Offset.lerp(start, o, (k - 0.12).clamp(0.0, 1.0))!;
        canvas.drawLine(
          tail,
          pos,
          Paint()
            ..shader = LinearGradient(colors: [b.colors.first.withValues(alpha: 0), b.colors.last])
                .createShader(Rect.fromPoints(tail, pos))
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawCircle(pos, 3.5, Paint()..color = Colors.white);
        continue;
      }
      if (dt < 0) continue;
      if (b.rocket && dt < 0.18) {
        // kurzer Lichtblitz bei der Explosion
        final f = 1 - dt / 0.18;
        canvas.drawCircle(
          o,
          unit * 0.09 * (1 + dt * 3),
          Paint()
            ..color = b.colors.last.withValues(alpha: 0.55 * f)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
        );
      }
      if (b.ring) {
        if (dt > 0.8) continue;
        final k = dt / 0.8;
        canvas.drawCircle(
          o,
          unit * 0.08 + unit * 0.6 * b.speed * Curves.easeOut.transform(k),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 10 * (1 - k) + 1
            ..color = b.colors.first.withValues(alpha: 0.7 * (1 - k))
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
        continue;
      }
      for (final p in particles[b]!) {
        if (dt > p.life) continue;
        final k = dt / p.life;
        // Abbremsen durch Luftwiderstand + Schwerkraft
        const drag = 2.6;
        final dist = unit * 0.55 * p.speed * (1 - exp(-drag * dt)) / drag * 2.2;
        final fall = unit * 0.18 * dt * dt;
        final pos = o + p.dir * dist + Offset(0, fall);
        var alpha = (1 - k) * (1 - k);
        // Feuerwerksfunken glitzern zum Ende hin
        if (b.rocket && k > 0.45) alpha *= 0.55 + 0.45 * sin(dt * 38 + p.size * 7).abs();
        final paint = Paint()..color = p.color.withValues(alpha: alpha);
        if (p.streak) {
          final vel = p.dir * (unit * 0.55 * p.speed * exp(-drag * dt) * 0.05) + Offset(0, unit * 0.36 * dt * 0.05);
          canvas.drawLine(
            pos,
            pos - vel * 2,
            paint
              ..strokeWidth = p.size * 0.7
              ..strokeCap = StrokeCap.round,
          );
        } else {
          canvas.drawCircle(
              pos,
              p.size * 2.2 * (1 - k * 0.5),
              Paint()
                ..color = p.color.withValues(alpha: alpha * 0.35)
                ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
          canvas.drawCircle(pos, p.size * (1 - k * 0.5), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_ParticlePainter old) => old.t != t;
}

/// Frontlader für die „Waschmaschine“ (20, 5, 1): Im Bullauge schleudert die Scheibe
/// mit den drei Pfeilen, das Wasser schwappt, die Maschine wackelt im Schleudergang.
class _WashingMachine extends StatelessWidget {
  const _WashingMachine({required this.t, required this.size, required this.darts, required this.color});
  final double t;
  final double size;
  final List<Dart> darts;
  final Color color;

  /// Drehzahl in Umdrehungen pro Sekunde: anlaufen, ab 1,2 s schleudern, ab 3,4 s auslaufen.
  static double _rps(double x) => x < 1.2
      ? 0.4 + 2.2 * Curves.easeIn.transform(x / 1.2)
      : x < 3.4
          ? 2.6
          : 2.6 - 2.3 * Curves.easeOut.transform(((x - 3.4) / 1.0).clamp(0.0, 1.0));

  /// Drehwinkel zur Zeit [t] (Summe der Drehzahl, damit es beim Beschleunigen nicht springt).
  static double angle(double t) {
    const step = 1 / 120;
    var a = 0.0;
    for (var x = 0.0; x < t; x += step) {
      a += _rps(x) * step;
    }
    return a * 2 * pi;
  }

  @override
  Widget build(BuildContext context) {
    final w = size;
    final h = size * 1.12;
    final spin = t > 1.2 && t < 3.6;
    final wobble = spin ? Offset(sin(t * 47) * 2.2, cos(t * 39) * 1.6) : Offset.zero;
    final panelH = h * _WasherPainter.panel;
    final door = w * _WasherPainter.door;
    final drum = door * 0.80;
    return Transform.translate(
      offset: wobble,
      child: SizedBox(
        width: w,
        height: h,
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _WasherPainter(t, color))),
            Positioned(
              left: (w - drum) / 2,
              top: panelH + (h - panelH - drum) / 2,
              child: ClipOval(
                child: SizedBox(
                  width: drum,
                  height: drum,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Transform.rotate(
                        angle: -angle(t),
                        child: Dartboard(size: drum * 0.94, darts: darts, color: color),
                      ),
                      Positioned.fill(child: CustomPaint(painter: _WaterPainter(t))),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Gehäuse, Bedienleiste und Türring der Waschmaschine.
class _WasherPainter extends CustomPainter {
  _WasherPainter(this.t, this.accent);
  final double t;
  final Color accent;

  static const water = Color(0xFF4FC3F7);

  /// Anteil der Bedienleiste an der Höhe und Türdurchmesser im Verhältnis zur Breite.
  static const panel = 0.19;
  static const door = 0.70;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final body = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(w * 0.08));
    canvas.drawRRect(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF4F6F8), Color(0xFFC3CAD0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawRRect(
        body,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xFF8C969E));
    // Bedienleiste
    final panelH = h * panel;
    canvas.drawLine(
        Offset(w * 0.04, panelH),
        Offset(w * 0.96, panelH),
        Paint()
          ..color = const Color(0xFF9AA4AC)
          ..strokeWidth = 2);
    // Waschmittelschublade
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.07, panelH * 0.28, w * 0.28, panelH * 0.44), const Radius.circular(4)),
        Paint()..color = const Color(0xFFDDE2E6));
    // Display: Start → Schleudern → Ende
    final disp = Rect.fromLTWH(w * 0.42, panelH * 0.24, w * 0.26, panelH * 0.52);
    canvas.drawRRect(RRect.fromRectAndRadius(disp, const Radius.circular(4)), Paint()..color = const Color(0xFF15202A));
    final tp = TextPainter(
      text: TextSpan(
        text: t < 1.2 ? '5·20·1' : t < 3.6 ? '1400' : 'ENDE',
        style: TextStyle(
            color: water, fontFamily: numFont, fontSize: panelH * 0.36, fontWeight: FontWeight.w800, fontFeatures: tabular),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: disp.width);
    tp.paint(canvas, disp.center - Offset(tp.width / 2, tp.height / 2));
    // Drehknopf mit Zeiger in Spielerfarbe
    final knob = Offset(w * 0.83, panelH * 0.5);
    final kr = panelH * 0.30;
    canvas.drawCircle(knob, kr, Paint()..color = const Color(0xFFB7C0C7));
    canvas.drawCircle(
        knob,
        kr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xFF7E8890));
    final ka = -pi / 2 + t.clamp(0.0, 1.0) * 2.2;
    canvas.drawLine(
        knob,
        knob + Offset(cos(ka), sin(ka)) * kr * 0.8,
        Paint()
          ..color = accent
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round);
    // Türring und dunkle Trommel
    final d = w * door;
    final c = Offset(w / 2, panelH + (h - panelH) / 2);
    canvas.drawCircle(c, d / 2, Paint()..color = const Color(0xFF9EA8B0));
    canvas.drawCircle(
        c,
        d / 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xFF6E7880));
    canvas.drawCircle(
        c,
        d / 2 * 0.90,
        Paint()
          ..shader = const RadialGradient(colors: [Color(0xFF5B6770), Color(0xFF242B30)])
              .createShader(Rect.fromCircle(center: c, radius: d / 2)));
  }

  @override
  bool shouldRepaint(_WasherPainter old) => old.t != t;
}

/// Schwappendes Wasser mit Schaumkrone und Glanz auf dem Bullauge.
class _WaterPainter extends CustomPainter {
  _WaterPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // Wasserstand: einlaufen, beim Schleudern sinken, am Ende abpumpen.
    final fill = t < 1.0
        ? 0.42 * Curves.easeOut.transform(t / 1.0)
        : t < 3.6
            ? 0.42 - 0.14 * Curves.easeInOut.transform(((t - 1.0) / 0.8).clamp(0.0, 1.0))
            : 0.28 * (1 - ((t - 3.6) / 0.8).clamp(0.0, 1.0));
    if (fill > 0.005) {
      final level = h * (1 - fill);
      final amp = h * (t < 3.6 ? 0.05 : 0.02);
      double y(double x) =>
          level + sin(x / w * 2 * pi * 1.3 + t * 7) * amp + sin(x / w * 2 * pi * 2.7 - t * 5) * amp * 0.4;
      final path = Path()..moveTo(0, h);
      for (var x = 0.0; x <= w; x += 4) {
        path.lineTo(x, y(x));
      }
      path
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(path, Paint()..color = _WasherPainter.water.withValues(alpha: 0.45));
      final foam = Paint()..color = Colors.white.withValues(alpha: 0.85);
      final rnd = Random(7);
      for (var i = 0; i < 14; i++) {
        final x = (i / 13) * w + sin(t * 3 + i) * 6;
        canvas.drawCircle(Offset(x, y(x) - 2), 3 + rnd.nextDouble() * 5, foam);
      }
    }
    canvas.drawArc(
      Rect.fromLTWH(w * 0.12, h * 0.12, w * 0.76, h * 0.76),
      pi * 1.05,
      pi * 0.45,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.05
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.28),
    );
  }

  @override
  bool shouldRepaint(_WaterPainter old) => old.t != t;
}

/// Seifenblasen, die über den ganzen Bildschirm aufsteigen.
class _BubblePainter extends CustomPainter {
  _BubblePainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = Random(26);
    for (var i = 0; i < 46; i++) {
      final start = 0.3 + rnd.nextDouble() * 3.4;
      final life = 1.6 + rnd.nextDouble() * 1.6;
      final x0 = rnd.nextDouble();
      final r = 5 + rnd.nextDouble() * 16;
      final drift = 0.03 + rnd.nextDouble() * 0.05;
      final phase = rnd.nextDouble() * 2 * pi;
      final dt = t - start;
      if (dt < 0 || dt > life) continue;
      final k = dt / life;
      final pos = Offset(
        (x0 + sin(dt * 2.4 + phase) * drift) * size.width,
        size.height * (1.02 - k * 0.95),
      );
      final a = (k < 0.15 ? k / 0.15 : 1.0) * (1 - Curves.easeIn.transform(k));
      canvas.drawCircle(pos, r, Paint()..color = _WasherPainter.water.withValues(alpha: 0.10 * a));
      canvas.drawCircle(
          pos,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = Colors.white.withValues(alpha: 0.55 * a));
      canvas.drawCircle(
          pos + Offset(-r * 0.35, -r * 0.35), r * 0.18, Paint()..color = Colors.white.withValues(alpha: 0.7 * a));
    }
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.t != t;
}
