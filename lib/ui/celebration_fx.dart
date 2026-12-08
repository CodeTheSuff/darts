import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Feine Unterteilung der Jubel-Animationen.
///
/// Wird nur aus Art und Wert abgeleitet (siehe [fxForScore], [fxForFinish]) –
/// die Spiel-Logik und gekoppelte Geräte mit älterer Version merken davon nichts.
enum Fx {
  ton100,
  ton110,
  ton120,
  ton130,
  ton140,
  ton150,
  ton160,
  ton170,
  finish,
  bigFinish,
  monsterFinish,
  bigFish,
}

/// Eigene Animation je 10 Punkte von 100 bis 179 (180 hat ihre eigene große Show).
Fx? fxForScore(int? v) {
  if (v == null || v < 100 || v >= 180) return null;
  return Fx.values[v ~/ 10 - 10];
}

/// High Finish ab 100, gestaffelt; 170 ist der Big Fish.
Fx? fxForFinish(int? v) {
  if (v == null || v < 100) return null;
  if (v == 170) return Fx.bigFish;
  if (v >= 160) return Fx.monsterFinish;
  if (v >= 130) return Fx.bigFinish;
  return Fx.finish;
}

extension FxX on Fx {
  String get label => switch (this) {
        Fx.ton100 => 'TON!',
        Fx.ton110 => 'TON-TEN!',
        Fx.ton120 => 'TON-TWENTY!',
        Fx.ton130 => 'TON-THIRTY!',
        Fx.ton140 => 'TON-FORTY!',
        Fx.ton150 => 'TON-FIFTY!',
        Fx.ton160 => 'TON-SIXTY!',
        Fx.ton170 => 'TON-SEVENTY!',
        Fx.finish => 'HIGH FINISH',
        Fx.bigFinish => 'BIG FINISH',
        Fx.monsterFinish => 'MONSTER FINISH',
        Fx.bigFish => 'BIG FISH',
      };

  /// Akzentfarbe der Stufe (Spielerfarbe bei 100).
  Color accent(Color player) => switch (this) {
        Fx.ton100 => player,
        Fx.ton110 => FxColors.electric,
        Fx.ton120 => FxColors.violet,
        Fx.ton130 => FxColors.fire,
        Fx.ton140 => C.gold,
        Fx.ton150 => FxColors.ice,
        Fx.ton160 => FxColors.pink,
        Fx.ton170 => FxColors.amber,
        Fx.finish || Fx.bigFinish || Fx.monsterFinish || Fx.bigFish => C.gold,
      };

  double get duration => switch (this) {
        Fx.ton100 => 3.6,
        Fx.ton110 => 3.8,
        Fx.ton120 => 3.8,
        Fx.ton130 => 3.9,
        Fx.ton140 => 4.1,
        Fx.ton150 => 4.2,
        Fx.ton160 => 4.3,
        Fx.ton170 => 4.6,
        Fx.finish => 4.3,
        Fx.bigFinish => 4.6,
        Fx.monsterFinish => 5.0,
        Fx.bigFish => 5.6,
      };

  bool get isFinish => index >= Fx.finish.index;
}

abstract final class FxColors {
  static const electric = Color(0xFF6FD3FF);
  static const violet = Color(0xFFB57CFF);
  static const fire = Color(0xFFFF6A2B);
  static const ice = Color(0xFF5CFFE1);
  static const pink = Color(0xFFFF4FA3);
  static const amber = Color(0xFFFFB300);
  static const water = Color(0xFF1E88E5);
}

/// Mittelpunkt der großen Scheibe im Overlay (relativ).
const _board = Offset(0.5, 0.47);

/// Effekt-Ebene einer Stufe. [front] = vor Scheibe und Text (Blitze, Konfetti,
/// Münzen, der große Fisch), sonst dahinter.
class FxPainter extends CustomPainter {
  FxPainter(this.fx, this.t, this.accent, {this.front = false});
  final Fx fx;
  final double t;
  final Color accent;
  final bool front;

  @override
  void paint(Canvas canvas, Size size) {
    if (front) {
      switch (fx) {
        case Fx.ton110:
          _lightning(canvas, size);
        case Fx.ton170:
          _coins(canvas, size);
        case Fx.finish:
          _confetti(canvas, size, 80);
        case Fx.bigFinish:
          _confetti(canvas, size, 110);
        case Fx.monsterFinish:
          _confetti(canvas, size, 150);
        case Fx.bigFish:
          _bigFish(canvas, size);
        default:
          break;
      }
      return;
    }
    switch (fx) {
      case Fx.ton100:
        _shockwaves(canvas, size);
      case Fx.ton110:
        _crackle(canvas, size);
      case Fx.ton120:
        _spiral(canvas, size);
      case Fx.ton130:
        _flames(canvas, size);
      case Fx.ton140:
        _twinkle(canvas, size, 34);
      case Fx.ton150:
        _meteors(canvas, size);
      case Fx.ton160:
        _warp(canvas, size);
      case Fx.ton170:
        _sunburst(canvas, size, 18);
      case Fx.finish:
        _twinkle(canvas, size, 20);
      case Fx.bigFinish:
        _spotlights(canvas, size);
      case Fx.monsterFinish:
        _sunburst(canvas, size, 14);
        _spotlights(canvas, size);
      case Fx.bigFish:
        _water(canvas, size);
    }
  }

  @override
  bool shouldRepaint(FxPainter old) => old.t != t || old.fx != fx || old.front != front;

  Offset _center(Size s) =>Offset(s.width * _board.dx, s.height * _board.dy);

  double _in(double from, double len) => ((t - from) / len).clamp(0.0, 1.0);

  // ---------------------------------------------------------------- 100: Schockwellen
  void _shockwaves(Canvas c, Size s) {
    final o = _center(s);
    final unit = s.shortestSide;
    for (var i = 0; i < 4; i++) {
      final dt = t - (0.3 + i * 0.32);
      if (dt < 0 || dt > 1.3) continue;
      final k = dt / 1.3;
      final r = unit * 0.12 + unit * 0.95 * Curves.easeOutCubic.transform(k);
      c.drawCircle(
        o,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 16 * (1 - k) + 1
          ..color = (i.isEven ? accent : Colors.white).withValues(alpha: 0.55 * (1 - k)),
      );
    }
    // Strahlen, die mit der ersten Welle hinausschießen
    final k = _in(0.3, 0.9);
    if (k > 0 && k < 1) {
      final p = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3
        ..color = accent.withValues(alpha: 0.8 * (1 - k));
      for (var i = 0; i < 24; i++) {
        final a = i / 24 * 2 * pi;
        final d = Offset(cos(a), sin(a));
        final r1 = unit * (0.2 + 0.7 * Curves.easeOut.transform(k));
        c.drawLine(o + d * r1, o + d * (r1 + unit * 0.06), p);
      }
    }
  }

  // ---------------------------------------------------------------- 110: Blitze
  static List<Offset> _bolt(Offset a, Offset b, Random r, double disp, int depth) {
    if (depth == 0) return [a, b];
    final d = b - a;
    final len = d.distance;
    final n = len == 0 ? Offset.zero : Offset(-d.dy / len, d.dx / len);
    final m = Offset.lerp(a, b, 0.5)! + n * ((r.nextDouble() - 0.5) * disp);
    return [..._bolt(a, m, r, disp / 2, depth - 1), ..._bolt(m, b, r, disp / 2, depth - 1).skip(1)];
  }

  void _drawBolt(Canvas c, List<Offset> pts, double alpha, double width) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    c.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width * 4
        ..strokeJoin = StrokeJoin.round
        ..color = accent.withValues(alpha: 0.35 * alpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    c.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white.withValues(alpha: alpha),
    );
  }

  void _lightning(Canvas c, Size s) {
    final o = _center(s);
    final unit = s.shortestSide;
    const strikes = [0.30, 0.80, 1.35, 1.95, 2.55];
    for (var i = 0; i < strikes.length; i++) {
      final dt = t - strikes[i];
      if (dt < 0 || dt > 0.5) continue;
      final flick = (dt * 28).floor();
      final alpha = (1 - dt / 0.5) * (flick.isEven ? 1.0 : 0.55);
      final rnd = Random(i * 977 + flick);
      final start = Offset(s.width * (0.12 + Random(i * 31).nextDouble() * 0.76), -12);
      final end = o + Offset((rnd.nextDouble() - 0.5) * unit * 0.2, (rnd.nextDouble() - 0.5) * unit * 0.2);
      final pts = _bolt(start, end, rnd, s.width * 0.22, 7);
      _drawBolt(c, pts, alpha, 3);
      // zwei Seitenäste
      for (var b = 0; b < 2; b++) {
        final from = pts[pts.length ~/ 3 + b * pts.length ~/ 4];
        final to = from + Offset((rnd.nextDouble() - 0.5) * s.width * 0.5, unit * (0.12 + rnd.nextDouble() * 0.15));
        _drawBolt(c, _bolt(from, to, rnd, unit * 0.1, 5), alpha * 0.7, 1.6);
      }
      if (dt < 0.09) {
        c.drawRect(Offset.zero & s, Paint()..color = Colors.white.withValues(alpha: 0.22 * (1 - dt / 0.09)));
      }
    }
  }

  /// Knisternde Entladungen rund um die Scheibe (hinter der Scheibe).
  void _crackle(Canvas c, Size s) {
    if (t < 0.3) return;
    final o = _center(s);
    final unit = s.shortestSide;
    final rnd = Random((t * 14).floor());
    final r = min(s.width * 0.74, 320.0) / 2 + 6;
    for (var i = 0; i < 6; i++) {
      final a = rnd.nextDouble() * 2 * pi;
      final b = a + 0.4 + rnd.nextDouble() * 0.6;
      final pa = o + Offset(cos(a), sin(a)) * r;
      final pb = o + Offset(cos(b), sin(b)) * (r + unit * 0.02);
      _drawBolt(c, _bolt(pa, pb, rnd, unit * 0.08, 4), 0.6, 1.4);
    }
    c.drawCircle(
      o,
      r + 4,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..color = accent.withValues(alpha: 0.18 + 0.1 * sin(t * 40).abs())
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
  }

  // ---------------------------------------------------------------- 120: Wirbel
  void _spiral(Canvas c, Size s) {
    final o = _center(s);
    final unit = s.shortestSide;
    final grow = Curves.easeOutCubic.transform(_in(0.25, 1.1));
    if (grow == 0) return;
    final rot = t * 1.9 + 0.6 * t * t;
    const arms = 4;
    const per = 70;
    for (var arm = 0; arm < arms; arm++) {
      for (var j = 0; j < per; j++) {
        final f = j / per;
        final r = unit * (0.06 + 0.72 * f) * grow;
        final a = arm * 2 * pi / arms + f * 4.4 + rot * (1.3 - f * 0.7);
        final pos = o + Offset(cos(a), sin(a)) * r;
        final col = Color.lerp(Colors.white, j.isEven ? accent : FxColors.pink, f)!;
        final rad = 2.4 + 5.5 * (1 - f);
        c.drawCircle(pos, rad * 2.4, Paint()..color = col.withValues(alpha: 0.22 * (1 - f * 0.4)));
        c.drawCircle(pos, rad, Paint()..color = col.withValues(alpha: 1 - f * 0.4));
      }
    }
    c.drawCircle(
      o,
      unit * 0.22 * grow,
      Paint()
        ..shader = RadialGradient(colors: [accent.withValues(alpha: 0.45), accent.withValues(alpha: 0)])
            .createShader(Rect.fromCircle(center: o, radius: unit * 0.22 * grow + 1)),
    );
  }

  // ---------------------------------------------------------------- 130: Flammen
  void _flames(Canvas c, Size s) {
    final rise = Curves.easeOutBack.transform(_in(0.2, 0.7));
    if (rise == 0) return;
    final w = s.width;
    final base = s.height + 6;
    // Hitzeschein
    final glow = Rect.fromLTWH(0, s.height * 0.45, w, s.height * 0.55);
    c.drawRect(
      glow,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [FxColors.fire.withValues(alpha: 0), FxColors.fire.withValues(alpha: 0.35 * rise)],
        ).createShader(glow),
    );
    const n = 9;
    for (var layer = 0; layer < 3; layer++) {
      final scale = [1.0, 0.72, 0.45][layer];
      final colors = [
        [const Color(0x00FF2D00), const Color(0xCCFF3D00), const Color(0xFFFF6A2B)],
        [const Color(0x00FF8A00), const Color(0xDDFF9800), const Color(0xFFFFB74D)],
        [const Color(0x00FFF59D), const Color(0xEEFFEB3B), const Color(0xFFFFFDE7)],
      ][layer];
      for (var i = 0; i < n + layer; i++) {
        final x = (i + 0.5 - layer * 0.5) / (n - 1) * w;
        final fw = w / n * (1.9 - layer * 0.3);
        final h = s.height *
            scale *
            rise *
            (0.26 + 0.1 * sin(t * 7.3 + i * 1.7 + layer) + 0.05 * sin(t * 13.1 + i * 2.3));
        final sway = sin(t * 5 + i * 0.9 + layer) * fw * 0.25;
        final path = Path()
          ..moveTo(x - fw / 2, base)
          ..quadraticBezierTo(x - fw * 0.55 + sway * 0.4, base - h * 0.55, x + sway, base - h)
          ..quadraticBezierTo(x + fw * 0.55 + sway * 0.4, base - h * 0.55, x + fw / 2, base)
          ..close();
        final rect = Rect.fromLTRB(x - fw, base - h, x + fw, base);
        c.drawPath(
          path,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: colors,
              stops: const [0, 0.45, 1],
            ).createShader(rect),
        );
      }
    }
    // Funken, die nach oben steigen
    final rnd = Random(130);
    for (var i = 0; i < 46; i++) {
      final t0 = 0.3 + rnd.nextDouble() * 2.6;
      final life = 0.9 + rnd.nextDouble() * 0.9;
      final x0 = rnd.nextDouble() * w;
      final dt = t - t0;
      if (dt < 0 || dt > life) continue;
      final k = dt / life;
      final pos = Offset(x0 + sin(dt * 6 + i) * 14, base - s.height * (0.08 + 0.6 * k));
      c.drawCircle(pos, 2.2 * (1 - k) + 0.6, Paint()..color = const Color(0xFFFFC14D).withValues(alpha: 1 - k));
    }
  }

  // ---------------------------------------------------------------- 140 / Finish: Glitzern
  void _twinkle(Canvas c, Size s, int count) {
    final rnd = Random(count * 7 + 140);
    for (var i = 0; i < count; i++) {
      final pos = Offset(rnd.nextDouble() * s.width, rnd.nextDouble() * s.height);
      final t0 = 0.3 + rnd.nextDouble() * 2.6;
      final dt = t - t0;
      if (dt < 0 || dt > 0.8) continue;
      final k = sin(dt / 0.8 * pi);
      final r = (6 + rnd.nextDouble() * 9) * k;
      _star(c, pos, r, (i.isEven ? accent : Colors.white).withValues(alpha: 0.9 * k));
    }
  }

  static void _star(Canvas c, Offset p, double r, Color col) {
    final path = Path()
      ..moveTo(p.dx, p.dy - r)
      ..quadraticBezierTo(p.dx, p.dy, p.dx + r, p.dy)
      ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy + r)
      ..quadraticBezierTo(p.dx, p.dy, p.dx - r, p.dy)
      ..quadraticBezierTo(p.dx, p.dy, p.dx, p.dy - r)
      ..close();
    c.drawPath(path, Paint()..color = col);
  }

  // ---------------------------------------------------------------- 150: Meteorschauer
  void _meteors(Canvas c, Size s) {
    final rnd = Random(150);
    final dir = const Offset(-0.5, 1) / const Offset(-0.5, 1).distance;
    for (var i = 0; i < 44; i++) {
      final t0 = 0.2 + i * 0.07 + rnd.nextDouble() * 0.25;
      final life = 0.75 + rnd.nextDouble() * 0.45;
      final x0 = s.width * (0.25 + rnd.nextDouble() * 1.0);
      final y0 = -s.height * (0.04 + rnd.nextDouble() * 0.2);
      final tail = s.height * (0.14 + rnd.nextDouble() * 0.12);
      final width = 2.6 + rnd.nextDouble() * 4.0;
      final dt = t - t0;
      if (dt < 0 || dt > life) continue;
      final k = dt / life;
      final head = Offset(x0, y0) + dir * (s.height * 1.35 * k);
      final end = head - dir * tail;
      c.drawLine(
        end,
        head,
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = width
          ..shader = LinearGradient(colors: [accent.withValues(alpha: 0), i.isEven ? Colors.white : accent])
              .createShader(Rect.fromPoints(end, head)),
      );
      c.drawCircle(head, width * 2.4, Paint()..color = accent.withValues(alpha: 0.25));
      c.drawCircle(head, width * 0.9, Paint()..color = Colors.white);
    }
  }

  // ---------------------------------------------------------------- 160: Warp
  void _warp(Canvas c, Size s) {
    final o = _center(s);
    final reach = sqrt(s.width * s.width + s.height * s.height) * 0.6;
    final v = Curves.easeIn.transform(_in(0.15, 1.2));
    if (t < 0.15) return;
    final rnd = Random(160);
    for (var i = 0; i < 150; i++) {
      final a = rnd.nextDouble() * 2 * pi;
      final z0 = rnd.nextDouble();
      final speed = 0.35 + rnd.nextDouble() * 0.4;
      final phase = (z0 + (t - 0.15) * speed * (0.3 + 1.5 * v)) % 1.0;
      final d = Offset(cos(a), sin(a));
      final r = reach * pow(phase, 2.2).toDouble();
      final len = reach * (0.02 + 0.22 * v) * phase;
      final col = [Colors.white, accent, FxColors.electric][i % 3];
      c.drawLine(
        o + d * max(0, r - len),
        o + d * r,
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 0.8 + 2.6 * phase
          ..color = col.withValues(alpha: (0.25 + 0.75 * phase) * min(1, phase * 6)),
      );
    }
    // heller Tunnel-Kern
    c.drawCircle(
      o,
      s.shortestSide * 0.35,
      Paint()
        ..shader = RadialGradient(colors: [
          Colors.white.withValues(alpha: 0.25 * v),
          accent.withValues(alpha: 0.12 * v),
          accent.withValues(alpha: 0),
        ]).createShader(Rect.fromCircle(center: o, radius: s.shortestSide * 0.35)),
    );
  }

  // ---------------------------------------------------------------- 170 / Monster: Strahlenkranz
  void _sunburst(Canvas c, Size s, int rays) {
    final o = _center(s);
    final reach = sqrt(s.width * s.width + s.height * s.height);
    final k = Curves.easeOut.transform(_in(0.2, 0.8));
    if (k == 0) return;
    final rot = t * 0.35;
    for (var i = 0; i < rays; i++) {
      final a = rot + i / rays * 2 * pi;
      final w = pi / rays * 0.55;
      final path = Path()
        ..moveTo(o.dx, o.dy)
        ..lineTo(o.dx + cos(a - w) * reach, o.dy + sin(a - w) * reach)
        ..lineTo(o.dx + cos(a + w) * reach, o.dy + sin(a + w) * reach)
        ..close();
      c.drawPath(
        path,
        Paint()
          ..shader = RadialGradient(
            colors: [accent.withValues(alpha: (i.isEven ? 0.30 : 0.18) * k), accent.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: o, radius: reach * 0.7)),
      );
    }
  }

  // ---------------------------------------------------------------- 170: Goldmünzen
  void _coins(Canvas c, Size s) {
    final rnd = Random(170);
    for (var i = 0; i < 40; i++) {
      final t0 = 0.4 + rnd.nextDouble() * 2.6;
      final life = 1.3 + rnd.nextDouble() * 0.8;
      final x0 = rnd.nextDouble() * s.width;
      final r = 7 + rnd.nextDouble() * 9;
      final spin = 5 + rnd.nextDouble() * 6;
      final dt = t - t0;
      if (dt < 0 || dt > life) continue;
      final k = dt / life;
      final pos = Offset(x0 + sin(dt * 3 + i) * 12, -r * 2 + (s.height + r * 4) * Curves.easeIn.transform(k));
      final flip = cos(dt * spin + i);
      final rect = Rect.fromCenter(center: pos, width: max(1.5, (r * 2 * flip).abs()), height: r * 2);
      c.drawOval(
        rect,
        Paint()
          ..shader = LinearGradient(
            colors: flip > 0
                ? const [Color(0xFFFFF3B0), Color(0xFFFFC107), Color(0xFFB8860B)]
                : const [Color(0xFFB8860B), Color(0xFFFFB300), Color(0xFFFFE082)],
          ).createShader(rect),
      );
      c.drawOval(
        rect.deflate(r * 0.22 * flip.abs()),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = const Color(0xFF8D6E00).withValues(alpha: 0.6),
      );
    }
  }

  // ---------------------------------------------------------------- Finish: Konfetti
  void _confetti(Canvas c, Size s, int count) {
    final rnd = Random(count);
    final palette = [C.gold, accent, Colors.white, ...C.players, FxColors.pink, FxColors.ice];
    for (var i = 0; i < count; i++) {
      final t0 = 0.25 + rnd.nextDouble() * 1.8;
      final life = 2.0 + rnd.nextDouble() * 1.4;
      final x0 = rnd.nextDouble() * s.width;
      final w = 9 + rnd.nextDouble() * 8;
      final h = 4 + rnd.nextDouble() * 4;
      final spin = (rnd.nextDouble() - 0.5) * 10;
      final phase = rnd.nextDouble() * 2 * pi;
      final col = palette[rnd.nextInt(palette.length)];
      final dt = t - t0;
      if (dt < 0 || dt > life) continue;
      final k = dt / life;
      final pos = Offset(x0 + sin(dt * 2.2 + phase) * 26, -12 + (s.height + 24) * k);
      c.save();
      c.translate(pos.dx, pos.dy);
      c.rotate(dt * spin + phase);
      c.scale(1, cos(dt * 7 + phase));
      c.drawRect(Rect.fromCenter(center: Offset.zero, width: w, height: h),
          Paint()..color = col.withValues(alpha: k > 0.85 ? (1 - k) / 0.15 : 1));
      c.restore();
    }
  }

  // ---------------------------------------------------------------- Finish: Scheinwerfer
  void _spotlights(Canvas c, Size s) {
    final k = _in(0.15, 0.5);
    if (k == 0) return;
    final reach = s.height * 1.15;
    for (var side = 0; side < 2; side++) {
      final src = Offset(side == 0 ? -s.width * 0.05 : s.width * 1.05, s.height * 1.02);
      final base = side == 0 ? -pi / 2 + 0.45 : -pi / 2 - 0.45;
      final a = base + sin(t * 1.6 + side * pi) * 0.38 * (side == 0 ? 1 : -1);
      const w = 0.13;
      final path = Path()
        ..moveTo(src.dx, src.dy)
        ..lineTo(src.dx + cos(a - w) * reach, src.dy + sin(a - w) * reach)
        ..lineTo(src.dx + cos(a + w) * reach, src.dy + sin(a + w) * reach)
        ..close();
      c.drawPath(
        path,
        Paint()
          ..shader = RadialGradient(
            colors: [Colors.white.withValues(alpha: 0.32 * k), accent.withValues(alpha: 0.10 * k), accent.withValues(alpha: 0)],
            stops: const [0, 0.55, 1],
          ).createShader(Rect.fromCircle(center: src, radius: reach)),
      );
    }
  }

  // ---------------------------------------------------------------- 170-Finish: Big Fish
  void _water(Canvas c, Size s) {
    final k = _in(0, 0.5);
    final rect = Offset.zero & s;
    c.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF4FC3F7).withValues(alpha: 0.30 * k),
            FxColors.water.withValues(alpha: 0.35 * k),
            const Color(0xFF0D2A4A).withValues(alpha: 0.55 * k),
          ],
        ).createShader(rect),
    );
    // Lichtstreifen von der Wasseroberfläche
    for (var i = 0; i < 6; i++) {
      final x = s.width * (i / 5) + sin(t * 0.8 + i * 1.3) * s.width * 0.06;
      final w = s.width * (0.05 + 0.03 * sin(t * 1.3 + i));
      final path = Path()
        ..moveTo(x - w, 0)
        ..lineTo(x + w, 0)
        ..lineTo(x + w * 2.4 - s.width * 0.12, s.height)
        ..lineTo(x - w * 0.4 - s.width * 0.12, s.height)
        ..close();
      c.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white.withValues(alpha: 0.14 * k), Colors.white.withValues(alpha: 0)],
          ).createShader(Rect.fromLTWH(0, 0, s.width, s.height)),
      );
    }
    // Wellenlinie oben
    final wave = Path()..moveTo(0, 0);
    for (var x = 0.0; x <= s.width; x += 8) {
      wave.lineTo(x, 18 + sin(x / 38 + t * 3) * 7 + sin(x / 17 - t * 2) * 3);
    }
    wave
      ..lineTo(s.width, 0)
      ..close();
    c.drawPath(wave, Paint()..color = const Color(0xFFB3E5FC).withValues(alpha: 0.25 * k));
    // kleiner Schwarm hinten, schwimmt in die andere Richtung
    final rnd = Random(17);
    for (var i = 0; i < 9; i++) {
      final t0 = 0.2 + rnd.nextDouble() * 1.8;
      final dur = 2.6 + rnd.nextDouble() * 1.4;
      final y = s.height * (0.12 + rnd.nextDouble() * 0.76);
      final len = s.width * (0.07 + rnd.nextDouble() * 0.05);
      final dt = t - t0;
      if (dt < 0 || dt > dur) continue;
      final x = s.width + len - (s.width + len * 2) * dt / dur;
      drawFish(c, Offset(x, y + sin(dt * 3 + i) * 8), len, sin(dt * 14 + i),
          flip: true,
          top: const Color(0xFF90A4AE),
          belly: const Color(0xFFE3F2FD),
          fin: const Color(0xFF78909C),
          alpha: 0.75);
    }
    // aufsteigende Luftblasen
    final br = Random(26);
    for (var i = 0; i < 40; i++) {
      final t0 = 0.2 + br.nextDouble() * 4.2;
      final life = 1.4 + br.nextDouble() * 1.4;
      final x0 = br.nextDouble();
      final r = 3 + br.nextDouble() * 9;
      final dt = t - t0;
      if (dt < 0 || dt > life) continue;
      final q = dt / life;
      final pos = Offset((x0 + sin(dt * 2.6 + i) * 0.02) * s.width, s.height * (1.02 - q));
      final a = (q < 0.15 ? q / 0.15 : 1.0) * (1 - q);
      c.drawCircle(
          pos,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3
            ..color = Colors.white.withValues(alpha: 0.6 * a));
      c.drawCircle(pos + Offset(-r * 0.35, -r * 0.35), r * 0.2, Paint()..color = Colors.white.withValues(alpha: 0.7 * a));
    }
  }

  /// Zeitraum, in dem der große Fisch einmal quer durchs Bild schwimmt.
  static const fishFrom = 0.55;
  static const fishTo = 4.6;

  void _bigFish(Canvas c, Size s) {
    final dt = t - fishFrom;
    final dur = fishTo - fishFrom;
    if (dt < 0 || dt > dur) return;
    final len = min(s.width * 0.92, s.height * 0.62);
    final k = dt / dur;
    // etwas schneller am Anfang und Ende, langsamer über der Scheibe
    final p = k + sin(k * 2 * pi) * 0.06;
    final x = -len * 0.6 + (s.width + len * 1.2) * p;
    final y = s.height * 0.5 + sin(dt * 1.9) * s.height * 0.05;
    final tilt = cos(dt * 1.9) * 0.09;
    // Blasen aus dem Maul
    final br = Random(5);
    for (var i = 0; i < 10; i++) {
      final bt = (dt - i * 0.33);
      if (bt < 0 || bt > 1.1) continue;
      final bx = -len * 0.6 + (s.width + len * 1.2) * ((dt - bt) / dur) + len * 0.5;
      final pos = Offset(bx + sin(bt * 6) * 6, y - len * 0.02 - bt * s.height * 0.22);
      final r = 3 + br.nextDouble() * 6;
      c.drawCircle(
          pos,
          r * (0.6 + bt * 0.5),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = Colors.white.withValues(alpha: 0.7 * (1 - bt / 1.1)));
    }
    // Schatten
    c.drawOval(
      Rect.fromCenter(center: Offset(x, y + len * 0.36), width: len * 0.8, height: len * 0.07),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    drawFish(c, Offset(x, y), len, sin(dt * 9.5), tilt: tilt);
  }
}

/// Malt einen Fisch, Maul in Richtung +x (bzw. −x bei [flip]).
/// [tail] von −1 bis 1 bewegt Schwanzflosse und Brustflosse.
void drawFish(
  Canvas c,
  Offset pos,
  double len,
  double tail, {
  double tilt = 0,
  bool flip = false,
  Color top = const Color(0xFFE65100),
  Color belly = const Color(0xFFFFE082),
  Color fin = const Color(0xFFFF8F00),
  double alpha = 1,
}) {
  final l = len;
  c.save();
  c.translate(pos.dx, pos.dy);
  c.rotate(tilt);
  if (flip) c.scale(-1, 1);

  Color a(Color col, [double f = 1]) => col.withValues(alpha: col.a * alpha * f);

  // Schwanzflosse (dreht um die Schwanzwurzel)
  c.save();
  c.translate(-0.30 * l, 0);
  c.rotate(tail * 0.38);
  final tailPath = Path()
    ..moveTo(0.02 * l, 0)
    ..quadraticBezierTo(-0.08 * l, -0.07 * l, -0.22 * l, -0.21 * l)
    ..quadraticBezierTo(-0.15 * l, 0, -0.22 * l, 0.21 * l)
    ..quadraticBezierTo(-0.08 * l, 0.07 * l, 0.02 * l, 0)
    ..close();
  c.drawPath(
    tailPath,
    Paint()
      ..shader = LinearGradient(colors: [a(fin), a(fin, 0.55)])
          .createShader(Rect.fromLTRB(-0.22 * l, -0.21 * l, 0.02 * l, 0.21 * l)),
  );
  // Flossenstrahlen
  final ray = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = l * 0.004
    ..color = a(Colors.black, 0.18);
  for (var i = -3; i <= 3; i++) {
    c.drawLine(Offset.zero, Offset(-0.19 * l, i * 0.055 * l), ray);
  }
  c.restore();

  // Rückenflosse
  final dorsal = Path()
    ..moveTo(0.14 * l, -0.18 * l)
    ..quadraticBezierTo(0.02 * l, -0.37 * l, -0.20 * l, -0.32 * l)
    ..quadraticBezierTo(-0.14 * l, -0.22 * l, -0.19 * l, -0.11 * l)
    ..close();
  c.drawPath(dorsal, Paint()..color = a(fin, 0.9));
  // Bauchflosse
  final ventral = Path()
    ..moveTo(0.0, 0.17 * l)
    ..quadraticBezierTo(-0.06 * l, 0.29 * l, -0.15 * l, 0.27 * l)
    ..quadraticBezierTo(-0.1 * l, 0.18 * l, -0.14 * l, 0.12 * l)
    ..close();
  c.drawPath(ventral, Paint()..color = a(fin, 0.85));

  // Körper
  final body = Path()
    ..moveTo(0.5 * l, 0.01 * l)
    ..cubicTo(0.44 * l, -0.19 * l, 0.06 * l, -0.25 * l, -0.32 * l, -0.045 * l)
    ..lineTo(-0.32 * l, 0.045 * l)
    ..cubicTo(0.06 * l, 0.22 * l, 0.42 * l, 0.17 * l, 0.5 * l, 0.01 * l)
    ..close();
  final bodyRect = Rect.fromLTRB(-0.32 * l, -0.22 * l, 0.5 * l, 0.2 * l);
  c.drawPath(
    body,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [a(top), a(Color.lerp(top, belly, 0.55)!), a(belly)],
        stops: const [0, 0.55, 1],
      ).createShader(bodyRect),
  );
  // Schuppen
  c.save();
  c.clipPath(body);
  final scale = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = l * 0.005
    ..color = a(Colors.black, 0.14);
  final step = 0.065 * l;
  var row = 0;
  for (var y = -0.22 * l; y < 0.22 * l; y += step * 0.75) {
    for (var x = -0.3 * l + (row.isOdd ? step / 2 : 0); x < 0.27 * l; x += step) {
      c.drawArc(Rect.fromCircle(center: Offset(x, y), radius: step * 0.6), -pi / 2, pi, false, scale);
    }
    row++;
  }
  // Glanz auf dem Rücken
  c.drawOval(
    Rect.fromLTRB(-0.15 * l, -0.19 * l, 0.36 * l, -0.07 * l),
    Paint()..color = a(Colors.white, 0.22),
  );
  c.restore();
  // Umriss
  c.drawPath(
    body,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = l * 0.007
      ..color = a(Colors.black, 0.35),
  );
  // Kiemenbogen
  c.drawArc(
    Rect.fromCenter(center: Offset(0.25 * l, 0.0), width: 0.1 * l, height: 0.24 * l),
    -pi / 2.6,
    pi / 1.3,
    false,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = l * 0.008
      ..color = a(Colors.black, 0.3),
  );
  // Brustflosse
  c.save();
  c.translate(0.2 * l, 0.06 * l);
  c.rotate(0.35 + tail * 0.25);
  final pectoral = Path()
    ..moveTo(0, 0)
    ..quadraticBezierTo(-0.09 * l, 0.03 * l, -0.15 * l, 0.1 * l)
    ..quadraticBezierTo(-0.05 * l, 0.08 * l, 0, 0)
    ..close();
  c.drawPath(pectoral, Paint()..color = a(fin, 0.8));
  c.restore();
  // Auge
  const eye = Offset(0.37, -0.045);
  c.drawCircle(eye * l, 0.042 * l, Paint()..color = a(Colors.white));
  c.drawCircle(eye * l + Offset(0.008 * l, 0), 0.024 * l, Paint()..color = a(const Color(0xFF111111)));
  c.drawCircle(eye * l + Offset(0.014 * l, -0.01 * l), 0.008 * l, Paint()..color = a(Colors.white));
  // Maul
  c.drawLine(
    Offset(0.5 * l, 0.012 * l),
    Offset(0.44 * l, 0.035 * l),
    Paint()
      ..strokeWidth = l * 0.008
      ..strokeCap = StrokeCap.round
      ..color = a(Colors.black, 0.45),
  );
  c.restore();
}
