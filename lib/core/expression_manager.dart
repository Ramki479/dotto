import 'dart:math' as math;

import '../rendering/led_grid.dart';
import '../rendering/pixel_patterns.dart';
import 'dotto_state.dart';

/// Manages which expression is shown, blinking, glances, and transitions.
class ExpressionManager {
  ExpressionManager({required this.grid}) {
    _patterns = PixelPatterns.buildAll();
    _current = DottoExpression.neutral;
  }

  final LedGrid grid;
  late final Map<String, ExpressionPattern> _patterns;

  DottoExpression _current = DottoExpression.neutral;
  DottoExpression get current => _current;

  // Blink state
  double _blinkTimer = 2.5;
  double _blinkProgress = -1; // -1 = not blinking
  double _blinkDuration = 0.18;

  // Glance
  double _glanceTimer = 4.0;
  double _glanceDx = 0;
  double _glanceTargetDx = 0;

  // Breathing/bob
  double _breathPhase = 0;

  // Expression-specific anim time
  double _exprTime = 0;

  // Wink animation
  double _winkProgress = 0;
  bool _winkActive = false;

  // Surprise pop
  double _surprisePop = 0;

  // KO flicker/darken
  double _koDarken = 0;

  // Sleepy eyelid droop amount (0..1)
  double _sleepyDroop = 0;

  // Angry vibration
  double _angryPhase = 0;

  // Dizzy phase
  double _dizzyPhase = 0;

  final math.Random _rng = math.Random();

  ExpressionPattern get _pattern => _patterns[_current.name] ?? _patterns['neutral']!;

  void setExpression(DottoExpression expr, {bool force = false}) {
    if (!force && _current == expr) return;
    _current = expr;
    _exprTime = 0;
    _winkActive = expr == DottoExpression.wink;
    _winkProgress = 0;
    if (expr == DottoExpression.surprised) {
      _surprisePop = 1.0;
    }
    if (expr == DottoExpression.ko) {
      _koDarken = 0;
    }
    if (expr == DottoExpression.sleepy) {
      _sleepyDroop = 0;
    }
  }

  void triggerBlink() {
    if (_current == DottoExpression.ko) return;
    if (_current == DottoExpression.sleepy) return;
    if (_blinkProgress >= 0) return;
    _blinkProgress = 0;
    _blinkDuration = 0.14 + _rng.nextDouble() * 0.08;
  }

  void nudgeGlance() {
    final choices = [-2.0, -1.0, 0.0, 1.0, 2.0];
    _glanceTargetDx = choices[_rng.nextInt(choices.length)];
    _glanceTimer = 2.5 + _rng.nextDouble() * 3.5;
  }

  /// Called every frame before grid.step().
  void update(double dt, {
    required DottoState state,
    double tiltX = 0,
    double tiltY = 0,
    double bounceY = 0,
    double wobbleX = 0,
    double wobblePhase = 0,
    double globalDim = 1.0,
    bool allowBlink = true,
    bool allowGlance = true,
  }) {
    _exprTime += dt;
    _breathPhase += dt;

    // Blink timing
    if (allowBlink && _current != DottoExpression.ko && _current != DottoExpression.sleepy) {
      _blinkTimer -= dt;
      if (_blinkTimer <= 0 && _blinkProgress < 0) {
        triggerBlink();
        _blinkTimer = 2.0 + _rng.nextDouble() * 3.0;
      }
    }

    // Blink progress
    double blinkAmount = 0.0;
    if (_blinkProgress >= 0) {
      _blinkProgress += dt / _blinkDuration;
      if (_blinkProgress < 0.45) {
        blinkAmount = (_blinkProgress / 0.45).clamp(0.0, 1.0);
      } else if (_blinkProgress < 0.65) {
        blinkAmount = 1.0; // hold closed
      } else if (_blinkProgress < 1.0) {
        blinkAmount = (1.0 - ((_blinkProgress - 0.65) / 0.35)).clamp(0.0, 1.0);
      } else {
        blinkAmount = 0.0;
        _blinkProgress = -1;
      }
    }

    // Glance timing
    if (allowGlance) {
      _glanceTimer -= dt;
      if (_glanceTimer <= 0) {
        nudgeGlance();
      }
      // ease glance
      _glanceDx += (_glanceTargetDx - _glanceDx) * (1 - math.exp(-6.0 * dt));
      if ((_glanceTargetDx - _glanceDx).abs() < 0.05 && _glanceTargetDx != 0) {
        // return to center after a bit
        if (_glanceTimer > 1.0) _glanceTimer = 0.8;
        _glanceTargetDx = 0;
      }
    } else {
      _glanceTargetDx = 0;
      _glanceDx += (0 - _glanceDx) * (1 - math.exp(-6.0 * dt));
    }

    // Breathing bob (very subtle)
    final breath = math.sin(_breathPhase * 1.6) * 0.25;
    final microDriftX = math.sin(_breathPhase * 0.07) * 0.35; // burn-in protection
    final microDriftY = math.sin(_breathPhase * 0.05 + 1.0) * 0.20;

    // Wink
    double winkClose = 0.0;
    if (_winkActive) {
      _winkProgress += dt;
      // close, hold, open
      if (_winkProgress < 0.12) {
        winkClose = _winkProgress / 0.12;
      } else if (_winkProgress < 0.55) {
        winkClose = 1.0;
      } else if (_winkProgress < 0.75) {
        winkClose = 1.0 - ((_winkProgress - 0.55) / 0.20);
      } else {
        winkClose = 0.0;
        _winkActive = false;
      }
    }

    // Surprise pop decay
    if (_surprisePop > 0) {
      _surprisePop = math.max(0.0, _surprisePop - dt * 2.5);
    }

    // Angry vibration
    if (_current == DottoExpression.angry) {
      _angryPhase += dt * 30.0;
    }

    // Dizzy
    if (_current == DottoExpression.dizzy) {
      _dizzyPhase += dt * 6.0;
    }

    // KO darken
    if (_current == DottoExpression.ko) {
      _koDarken = math.min(1.0, _koDarken + dt * 0.25);
    } else {
      _koDarken = math.max(0.0, _koDarken - dt * 1.5);
    }

    // Sleepy droop
    if (_current == DottoExpression.sleepy) {
      _sleepyDroop = math.min(1.0, _sleepyDroop + dt * 0.6);
    } else {
      _sleepyDroop = math.max(0.0, _sleepyDroop - dt * 2.0);
    }

    // Compose offsets
    double dx = tiltX + _glanceDx + microDriftX;
    double dy = tiltY + breath + bounceY + microDriftY;

    if (_current == DottoExpression.angry) {
      dx += math.sin(_angryPhase) * 0.35;
    }
    if (_current == DottoExpression.scared) {
      dx += math.sin(_exprTime * 40.0) * 0.25;
      dy += math.cos(_exprTime * 35.0) * 0.15;
    }
    if (_current == DottoExpression.dizzy) {
      dx += math.sin(_dizzyPhase) * 0.6;
    }
    if (_current == DottoExpression.laugh) {
      dy += math.sin(_exprTime * 10.0) * 0.6;
    }
    if (_current == DottoExpression.happy) {
      dy += math.sin(_exprTime * 5.0) * 0.35 - 0.3;
    }
    if (_current == DottoExpression.surprised) {
      final pop = _surprisePop;
      dy += -pop * 0.8;
    }

    // Wobble (from shake)
    dx += wobbleX;
    dy += math.sin(wobblePhase * 2.0) * wobbleX * 0.2;

    // Render target into grid
    grid.clearTargets();
    final pat = _pattern;

    final baseScale = globalDim * (1.0 - _koDarken * 0.75);
    final sleepyDim = _current == DottoExpression.sleepy ? (1.0 - _sleepyDroop * 0.55) : 1.0;
    final scale = baseScale * sleepyDim;

    // Draw eyes/mouth with blink/wink handling.
    _drawEye(pat.leftEye, dx, dy, blinkAmount, scale,
        squint: _winkActive && _isLeftWinkEye() ? winkClose : 0.0,
        extraDrop: _current == DottoExpression.sleepy ? _sleepyDroop * 0.5 : 0.0);
    _drawEye(pat.rightEye, dx, dy, blinkAmount, scale,
        squint: _winkActive && _isRightWinkEye() ? winkClose : 0.0,
        extraDrop: _current == DottoExpression.sleepy ? _sleepyDroop * 0.5 : 0.0);

    // Mouth
    grid.applyPattern(pat.mouth, dx: dx.round(), dy: dy.round(), scaleBrightness: scale);

    // Extras (static sparkles etc)
    grid.applyPattern(pat.extras, dx: dx.round(), dy: dy.round(), scaleBrightness: scale);
  }

  bool _isLeftWinkEye() => false; // our wink pattern uses open left, squint right
  bool _isRightWinkEye() => true;

  void _drawEye(List<PatternPixel> eyePixels, double dx, double dy, double blinkAmount, double scale,
      {double squint = 0.0, double extraDrop = 0.0}) {
    if (eyePixels.isEmpty) return;
    // Compute eye bounds for blink/squint.
    int minY = 999, maxY = -999;
    for (final p in eyePixels) {
      if (p.dy < minY) minY = p.dy;
      if (p.dy > maxY) maxY = p.dy;
    }
    final height = (maxY - minY + 1);
    final centerY = minY + height / 2.0;

    for (final p in eyePixels) {
      var brightness = p.brightness * scale;
      var py = p.dy.toDouble();

      // Blink: collapse toward center line.
      if (blinkAmount > 0.001) {
        final dist = py - centerY;
        py = centerY + dist * (1.0 - blinkAmount * 0.95);
        // At full blink, only center row survives dimly
        if (blinkAmount > 0.85 && (py - centerY).abs() > 0.3) {
          brightness *= (1.0 - (blinkAmount - 0.85) / 0.15) * 0.2;
        }
      }

      // Wink squint on right eye
      if (squint > 0.001) {
        final dist = py - centerY;
        py = centerY + dist * (1.0 - squint * 0.92);
        if (squint > 0.8 && (py - centerY).abs() > 0.35) {
          brightness *= 0.05;
        }
      }

      // Sleepy droop (compress upper part)
      if (extraDrop > 0.001) {
        final dist = py - centerY;
        py = centerY + dist * (1.0 - extraDrop * 0.5);
      }

      final gx = (p.dx + dx).round();
      final gy = (py + dy).round();
      grid.setTarget(gx, gy, brightness.clamp(0.0, 1.0), p.color);
    }
  }
}
