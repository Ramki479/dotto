import 'dart:math' as math;

import 'dotto_state.dart';

class PersonalityEngine {
  PersonalityEngine();

  final math.Random _rng = math.Random();

  double _idleSeconds = 0;
  double _nextRandomReactionIn = 6.0;
  bool _sleeping = false;

  static const double idleSleepSeconds = 35.0;

  bool get isSleeping => _sleeping;

  void resetIdle() {
    _idleSeconds = 0;
  }

  void wake() {
    _sleeping = false;
    _idleSeconds = 0;
    _scheduleNextRandom();
  }

  void forceSleep() {
    _sleeping = true;
  }

  void _scheduleNextRandom() {
    _nextRandomReactionIn = 5.0 + _rng.nextDouble() * 9.0;
  }

  /// Returns an event to emit, or null.
  DottoEvent? update(double dt, {required DottoState state, required bool blocked}) {
    if (blocked) {
      // Don't accumulate idle toward sleep/random while blocked (petting/KO/etc).
      _idleSeconds = 0;
      return null;
    }

    _idleSeconds += dt;

    if (!_sleeping && _idleSeconds >= idleSleepSeconds) {
      _sleeping = true;
      return DottoEvent.idleTimeout;
    }

    if (_sleeping) return null;

    _nextRandomReactionIn -= dt;
    if (_nextRandomReactionIn <= 0) {
      _scheduleNextRandom();
      return DottoEvent.randomReaction;
    }
    return null;
  }

  /// Weighted random expression for idle reactions.
  DottoExpression pickRandomReaction() {
    final roll = _rng.nextDouble();
    if (roll < 0.35) return DottoExpression.happy;
    if (roll < 0.55) return DottoExpression.wink;
    if (roll < 0.72) return DottoExpression.surprised;
    if (roll < 0.86) return DottoExpression.loved;
    if (roll < 0.94) return DottoExpression.laugh;
    return DottoExpression.neutral;
  }

  Duration randomReactionDuration() {
    return Duration(milliseconds: 1400 + _rng.nextInt(1400));
  }
}
