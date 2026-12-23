import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/rendering.dart';

/// Owns the single ticker that drives the whole app.
/// The ticker is exposed as a [Listenable] for [CustomPainter.repaint].
class AnimationClock {
  AnimationClock({required this.onTick});

  final void Function(Duration elapsed, double dtSeconds) onTick;
  Ticker? _ticker;
  Duration _lastElapsed = Duration.zero;
  bool _running = false;

  Listenable get listenable => _tickNotifier;
  final _TickNotifier _tickNotifier = _TickNotifier();

  bool get isRunning => _running;

  void start() {
    if (_running) return;
    _ticker ??= Ticker(_handleTick);
    _lastElapsed = Duration.zero;
    _running = true;
    _ticker!.start();
  }

  void stop() {
    _running = false;
    _ticker?.stop();
    _lastElapsed = Duration.zero;
  }

  void dispose() {
    stop();
    _ticker?.dispose();
    _ticker = null;
  }

  /// Clamp large deltas (e.g. after resume) to avoid animation jumps.
  void resetDelta() {
    _lastElapsed = Duration.zero;
  }

  void _handleTick(Duration elapsed) {
    if (!_running) return;
    double dt;
    if (_lastElapsed == Duration.zero) {
      dt = 1 / 60;
    } else {
      dt = (elapsed - _lastElapsed).inMicroseconds / 1000000.0;
    }
    _lastElapsed = elapsed;
    // Clamp: avoid huge jumps after pause/resume; also avoid zero/negative.
    if (dt <= 0) dt = 1 / 60;
    if (dt > 0.05) dt = 0.05;
    onTick(elapsed, dt);
    _tickNotifier.notify();
  }
}

class _TickNotifier extends ChangeNotifier {
  void notify() => notifyListeners();
}
