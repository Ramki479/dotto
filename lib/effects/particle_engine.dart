import 'dart:math' as math;
import 'dart:ui';

import '../rendering/dotto_colors.dart';

enum ParticleKind { heart, tear, zzz, sparkle, celebrate }

class Particle {
  ParticleKind kind = ParticleKind.heart;
  double x = 0;
  double y = 0;
  double vx = 0;
  double vy = 0;
  double life = 0;
  double maxLife = 1;
  double size = 1;
  double brightness = 1;
  Color color = DottoColors.accentMagenta;
  bool active = false;
  double phase = 0; // for wobble/rotation
}

/// Fixed-capacity particle pool. No allocations during updates.
class ParticleEngine {
  ParticleEngine({int capacity = 80})
      : _pool = List<Particle>.generate(capacity, (_) => Particle());

  final List<Particle> _pool;
  final math.Random _rng = math.Random();

  Iterable<Particle> get active => _pool.where((p) => p.active);

  void clear() {
    for (final p in _pool) {
      p.active = false;
    }
  }

  Particle? _alloc() {
    for (final p in _pool) {
      if (!p.active) {
        p.active = true;
        return p;
      }
    }
    return null;
  }

  void spawnHeart({
    required double x,
    required double y,
    double intensity = 1.0,
  }) {
    final p = _alloc();
    if (p == null) return;
    p.kind = ParticleKind.heart;
    p.x = x + (_rng.nextDouble() - 0.5) * 6.0;
    p.y = y + (_rng.nextDouble() - 0.5) * 2.0;
    p.vx = (_rng.nextDouble() - 0.5) * 6.0;
    p.vy = -(10.0 + _rng.nextDouble() * 10.0) * (0.7 + 0.3 * intensity);
    p.life = 0;
    p.maxLife = 1.6 + _rng.nextDouble() * 1.2;
    p.size = 0.7 + _rng.nextDouble() * 0.6;
    p.brightness = 0.7 + _rng.nextDouble() * 0.3;
    p.color = DottoColors.accentMagenta;
    p.phase = _rng.nextDouble() * math.pi * 2;
  }

  void burstHearts({required double x, required double y, int count = 8}) {
    for (int i = 0; i < count; i++) {
      spawnHeart(x: x, y: y, intensity: 1.2);
    }
  }

  void spawnTear({required double x, required double y}) {
    final p = _alloc();
    if (p == null) return;
    p.kind = ParticleKind.tear;
    p.x = x;
    p.y = y;
    p.vx = (_rng.nextDouble() - 0.5) * 1.5;
    p.vy = 6.0 + _rng.nextDouble() * 4.0;
    p.life = 0;
    p.maxLife = 2.2;
    p.size = 1.0;
    p.brightness = 0.9;
    p.color = DottoColors.sadBlue;
    p.phase = 0;
  }

  void spawnZ({required double x, required double y}) {
    final p = _alloc();
    if (p == null) return;
    p.kind = ParticleKind.zzz;
    p.x = x + (_rng.nextDouble() - 0.5) * 3.0;
    p.y = y;
    p.vx = 2.0 + _rng.nextDouble() * 2.0;
    p.vy = -(5.0 + _rng.nextDouble() * 4.0);
    p.life = 0;
    p.maxLife = 2.6 + _rng.nextDouble() * 0.8;
    p.size = 0.8 + _rng.nextDouble() * 0.5;
    p.brightness = 0.75;
    p.color = DottoColors.accentMagenta;
    p.phase = _rng.nextDouble() * math.pi * 2;
  }

  void spawnSparkle({required double x, required double y}) {
    final p = _alloc();
    if (p == null) return;
    p.kind = ParticleKind.sparkle;
    p.x = x + (_rng.nextDouble() - 0.5) * 4;
    p.y = y + (_rng.nextDouble() - 0.5) * 4;
    p.vx = (_rng.nextDouble() - 0.5) * 4;
    p.vy = -2.0 - _rng.nextDouble() * 4;
    p.life = 0;
    p.maxLife = 0.6 + _rng.nextDouble() * 0.4;
    p.size = 0.8;
    p.brightness = 1.0;
    p.color = DottoColors.white;
    p.phase = 0;
  }

  void spawnCelebrate({required double x, required double y}) {
    final p = _alloc();
    if (p == null) return;
    p.kind = ParticleKind.celebrate;
    p.x = x + (_rng.nextDouble() - 0.5) * 8;
    p.y = y;
    p.vx = (_rng.nextDouble() - 0.5) * 14;
    p.vy = -(8 + _rng.nextDouble() * 10);
    p.life = 0;
    p.maxLife = 0.9 + _rng.nextDouble() * 0.5;
    p.size = 0.7 + _rng.nextDouble() * 0.4;
    p.brightness = 0.9;
    p.color = _rng.nextBool() ? DottoColors.primaryGreen : DottoColors.accentMagenta;
    p.phase = _rng.nextDouble() * math.pi * 2;
  }

  void burstCelebrate({required double x, required double y, int count = 10}) {
    for (int i = 0; i < count; i++) {
      spawnCelebrate(x: x, y: y);
    }
  }

  void update(double dt) {
    for (final p in _pool) {
      if (!p.active) continue;
      p.life += dt;
      if (p.life >= p.maxLife) {
        p.active = false;
        continue;
      }
      p.phase += dt;
      switch (p.kind) {
        case ParticleKind.heart:
          p.x += p.vx * dt + math.sin(p.phase * 3.0) * 4.0 * dt;
          p.y += p.vy * dt;
          p.vy += 1.5 * dt; // gentle slowdown upward
          break;
        case ParticleKind.tear:
          p.x += p.vx * dt;
          p.y += p.vy * dt;
          p.vy += 8.0 * dt;
          break;
        case ParticleKind.zzz:
          p.x += p.vx * dt + math.sin(p.phase * 2.0) * 2.0 * dt;
          p.y += p.vy * dt;
          break;
        case ParticleKind.sparkle:
          p.x += p.vx * dt;
          p.y += p.vy * dt;
          p.vy += 6.0 * dt;
          break;
        case ParticleKind.celebrate:
          p.x += p.vx * dt;
          p.y += p.vy * dt;
          p.vy += 18.0 * dt;
          break;
      }
    }
  }

  /// Draw particles into the logical LED grid space using square pixels.
  /// [cellSize] is the grid cell size in canvas pixels; [originX/Y] map grid coords.
  void paint(Canvas canvas,
      {required double originX,
      required double originY,
      required double cellSize,
      required double pixelSize}) {
    final paint = _paint;
    for (final p in _pool) {
      if (!p.active) continue;
      final t = (p.life / p.maxLife).clamp(0.0, 1.0);
      final fade = t < 0.15
          ? (t / 0.15)
          : (t > 0.7 ? (1.0 - (t - 0.7) / 0.3) : 1.0);
      final alpha = (p.brightness * fade).clamp(0.0, 1.0);
      if (alpha <= 0.01) continue;
      paint.color = p.color.withValues(alpha: alpha);

      final cx = originX + p.x * cellSize;
      final cy = originY + p.y * cellSize;
      final s = pixelSize * p.size;

      switch (p.kind) {
        case ParticleKind.heart:
          _drawHeart(canvas, paint, cx, cy, s);
          break;
        case ParticleKind.tear:
          // single pixel tear
          canvas.drawRect(Rect.fromLTWH(cx, cy, s, s), paint);
          break;
        case ParticleKind.zzz:
          _drawZ(canvas, paint, cx, cy, s);
          break;
        case ParticleKind.sparkle:
          canvas.drawRect(Rect.fromLTWH(cx, cy, s, s), paint);
          // small cross sparkle
          final hs = s * 0.8;
          canvas.drawRect(Rect.fromLTWH(cx - hs, cy, hs, hs), paint);
          canvas.drawRect(Rect.fromLTWH(cx + s, cy, hs, hs), paint);
          canvas.drawRect(Rect.fromLTWH(cx, cy - hs, hs, hs), paint);
          canvas.drawRect(Rect.fromLTWH(cx, cy + s, hs, hs), paint);
          break;
        case ParticleKind.celebrate:
          canvas.drawRect(Rect.fromLTWH(cx, cy, s, s), paint);
          break;
      }
    }
  }

  final Paint _paint = Paint()..isAntiAlias = false;

  void _drawHeart(Canvas canvas, Paint paint, double cx, double cy, double s) {
    // Pixel heart:
    //  #.#    (two upper lobe pixels)
    //  ###    (three middle)
    //  .#.    (one bottom center)
    // Using s as pixel unit.
    final g = s; // gapless for particle readability
    // top lobes
    canvas.drawRect(Rect.fromLTWH(cx, cy, g, g), paint);
    canvas.drawRect(Rect.fromLTWH(cx + g * 2, cy, g, g), paint);
    // middle row
    canvas.drawRect(Rect.fromLTWH(cx, cy + g, g, g), paint);
    canvas.drawRect(Rect.fromLTWH(cx + g, cy + g, g, g), paint);
    canvas.drawRect(Rect.fromLTWH(cx + g * 2, cy + g, g, g), paint);
    // bottom
    canvas.drawRect(Rect.fromLTWH(cx + g, cy + g * 2, g, g), paint);
  }

  void _drawZ(Canvas canvas, Paint paint, double cx, double cy, double s) {
    // Small pixel Z:
    // ###
    // .#.
    // ###
    final g = s;
    canvas.drawRect(Rect.fromLTWH(cx, cy, g, g), paint);
    canvas.drawRect(Rect.fromLTWH(cx + g, cy, g, g), paint);
    canvas.drawRect(Rect.fromLTWH(cx + g * 2, cy, g, g), paint);
    canvas.drawRect(Rect.fromLTWH(cx + g, cy + g, g, g), paint);
    canvas.drawRect(Rect.fromLTWH(cx, cy + g * 2, g, g), paint);
    canvas.drawRect(Rect.fromLTWH(cx + g, cy + g * 2, g, g), paint);
    canvas.drawRect(Rect.fromLTWH(cx + g * 2, cy + g * 2, g, g), paint);
  }
}
