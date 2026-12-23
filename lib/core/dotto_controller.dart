import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../audio/dotto_audio_engine.dart';
import '../effects/particle_engine.dart';
import '../interaction/gesture_engine.dart';
import '../interaction/motion_engine.dart';
import '../rendering/led_grid.dart';
import 'animation_clock.dart';
import 'dotto_state.dart';
import 'expression_manager.dart';
import 'personality_engine.dart';

/// Central coordinator. Owns state, engines, and arbitration.
class DottoController {
  DottoController() {
    grid = LedGrid();
    particles = ParticleEngine(capacity: 90);
    expression = ExpressionManager(grid: grid);
    personality = PersonalityEngine();
    audio = DottoAudioEngine();
    motion = MotionEngine(
      onShake: _onShake,
      onViolentShake: _onViolentShake,
      onFaceDown: _onFaceDown,
      onFaceUp: _onFaceUp,
      onExtremeTilt: _onExtremeTilt,
    );
    gesture = GestureEngine(onGesture: _onGesture);
    clock = AnimationClock(onTick: _tick);
  }

  late final LedGrid grid;
  late final ParticleEngine particles;
  late final ExpressionManager expression;
  late final PersonalityEngine personality;
  late final DottoAudioEngine audio;
  late final MotionEngine motion;
  late final GestureEngine gesture;
  late final AnimationClock clock;

  final ValueNotifier<int> repaint = ValueNotifier<int>(0);

  DottoState _state = DottoState.boot;
  DottoState get state => _state;
  DottoExpression get currentExpression => expression.current;

  bool _booted = false;
  bool get booted => _booted;

  bool _muted = false;
  bool get muted => _muted;

  // Timers/counters in seconds (driven by tick)
  double _stateTime = 0;
  double _loveHoldRemaining = 0;
  double _pokeReactionDelay = -1;
  double _surprisedHold = 0;
  double _koTimer = 0;
  bool _koRebooting = false;

  // Petting
  bool _pettingActive = false;
  double _petHeartAccumulator = 0;

  // Motion visuals
  double _bounceY = 0;
  double _wobbleX = 0;
  double _wobblePhase = 0;
  double _globalDim = 1.0;

  // Burn-in drift already in expression manager; keep face offset from motion
  double _tiltX = 0;
  double _tiltY = 0;

  // Pending random reaction hold
  double _randomHold = 0;

  // Sleep/wake
  double _sleepZAccumulator = 0;

  // Boot blink
  double _bootBlink = 0;

  // Suspend
  bool _suspended = false;

  final math.Random _rng = math.Random();

  // Public API

  void start() {
    clock.start();
  }

  void dispose() {
    clock.dispose();
    motion.stop();
    audio.dispose();
  }

  void setMuted(bool value) {
    _muted = value;
    audio.setEnabled(!value);
  }

  void toggleMute() {
    setMuted(!_muted);
  }

  Rect muteHitRect(Size size) {
    // Top-right corner: 48x48 logical touch target.
    const double touch = 48;
    const double pad = 8;
    return Rect.fromLTWH(size.width - touch - pad, pad, touch, touch);
  }

  void handlePointerDown(PointerDownEvent e, Size canvasSize) {
    if (_suspended) return;
    final inMute = muteHitRect(canvasSize).contains(e.localPosition);
    if (inMute) return;
    if (!_booted) {
      _boot();
      return;
    }
    _wakeIfSleeping(fromTouch: true);
    gesture.handlePointerDown(e, inExcludedArea: false);
  }

  void handlePointerMove(PointerMoveEvent e, Size canvasSize) {
    if (_suspended || !_booted) return;
    if (muteHitRect(canvasSize).contains(e.localPosition) && !gesture.isPetting) return;
    gesture.handlePointerMove(e);
  }

  void handlePointerUp(PointerUpEvent e, Size canvasSize) {
    if (_suspended || !_booted) return;
    gesture.handlePointerUp(e);
  }

  void handlePointerCancel(PointerCancelEvent e) {
    if (_suspended || !_booted) return;
    gesture.handlePointerCancel(e);
  }

  Future<void> onAppPaused() async {
    _suspended = true;
    await motion.stop();
    await audio.suspend();
    gesture.reset();
    _pettingActive = false;
  }

  Future<void> onAppResumed() async {
    _suspended = false;
    clock.resetDelta();
    motion.resetFilters();
    if (_booted) {
      await motion.start();
      // wakelock handled by app layer
    }
  }

  // Boot

  Future<void> _boot() async {
    if (_booted) return;
    _booted = true;
    _state = DottoState.neutral;
    expression.setExpression(DottoExpression.neutral, force: true);
    personality.wake();
    await audio.init();
    await audio.playBoot();
    await motion.start();
  }

  // Gesture handling

  void _onGesture(DottoGesture g) {
    if (!_booted || _suspended) return;
    switch (g.kind) {
      case GestureKind.tap:
        _onPoke(g.position);
        break;
      case GestureKind.doubleTap:
        _onDoubleTapLove(g.position);
        break;
      case GestureKind.petStart:
        _onPetStart(g.position);
        break;
      case GestureKind.petMove:
        _onPetMove(g.position, g.intensity);
        break;
      case GestureKind.petEnd:
        _onPetEnd();
        break;
      case GestureKind.cancel:
        _onPetEnd();
        break;
    }
  }

  void _onPoke(Offset pos) {
    if (_state == DottoState.ko) return;
    if (_state == DottoState.sleepy) {
      _wakeIfSleeping(fromTouch: true);
    }
    personality.resetIdle();
    _setState(DottoState.surprised, expression: DottoExpression.surprised, priority: DottoPriority.poke);
    _surprisedHold = 0.55;
    _bounceY = -1.2;
    audio.playPoke();
    _safeHapticMedium();
    // Schedule random follow-up after double-tap window; cancelled by double tap.
    _pokeReactionDelay = 0.35;
  }

  void _onDoubleTapLove(Offset pos) {
    if (_state == DottoState.ko) return;
    _wakeIfSleeping(fromTouch: true);
    personality.resetIdle();
    _pokeReactionDelay = -1;
    _setState(DottoState.loved, expression: DottoExpression.loved, priority: DottoPriority.doubleTapLove);
    _loveHoldRemaining = 2.2;
    particles.burstHearts(x: 32, y: 20, count: 10);
    audio.playLove();
    _globalDim = 1.0;
  }

  void _onPetStart(Offset pos) {
    if (_state == DottoState.ko) return;
    _wakeIfSleeping(fromTouch: true);
    personality.resetIdle();
    _pettingActive = true;
    _pokeReactionDelay = -1;
    _setState(DottoState.loved, expression: DottoExpression.loved, priority: DottoPriority.activePetting);
    _loveHoldRemaining = 1.2;
    audio.startPurr();
    _spawnPetHeart(intensity: 0.4);
  }

  void _onPetMove(Offset pos, double intensity) {
    if (!_pettingActive) return;
    personality.resetIdle();
    _petHeartAccumulator += intensity * 0.8;
    if (_petHeartAccumulator >= 1.0) {
      _petHeartAccumulator = 0;
      _spawnPetHeart(intensity: intensity);
      _safeHapticSelection();
    }
    _loveHoldRemaining = 1.0; // keep loved while petting
  }

  void _onPetEnd() {
    if (!_pettingActive) return;
    _pettingActive = false;
    audio.stopPurr();
    // Keep loved briefly then return naturally.
    _loveHoldRemaining = math.max(_loveHoldRemaining, 0.9);
  }

  void _spawnPetHeart({required double intensity}) {
    // Spawn around lower face in logical grid coords.
    final x = 26.0 + _rng.nextDouble() * 12.0;
    final y = 18.0 + _rng.nextDouble() * 6.0;
    particles.spawnHeart(x: x, y: y, intensity: intensity);
  }

  // Motion handling

  void _onShake(double intensity) {
    if (!_booted || _suspended) return;
    if (_state == DottoState.ko || _state == DottoState.sleepy || _pettingActive) return;
    personality.resetIdle();
    _setState(DottoState.dizzy, expression: DottoExpression.dizzy, priority: DottoPriority.shake);
    _wobbleX = 1.2;
    _wobblePhase = 0;
    _randomHold = 1.6;
    audio.playDizzy();
  }

  void _onViolentShake(double intensity) {
    if (!_booted || _suspended) return;
    if (_state == DottoState.ko) return;
    personality.resetIdle();
    _triggerKo();
  }

  void _triggerKo() {
    _pokeReactionDelay = -1;
    _pettingActive = false;
    audio.stopPurr();
    _setState(DottoState.ko, expression: DottoExpression.ko, priority: DottoPriority.ko);
    _koTimer = 0;
    _koRebooting = false;
    audio.playKo();
    _safeHapticHeavy();
  }

  void _onFaceDown() {
    if (!_booted || _suspended) return;
    if (_state == DottoState.ko) return;
    _pettingActive = false;
    audio.stopPurr();
    personality.forceSleep();
    _setState(DottoState.sleepy, expression: DottoExpression.sleepy, priority: DottoPriority.faceDownSleep);
    _globalDim = 0.55;
  }

  void _onFaceUp() {
    if (!_booted || _suspended) return;
    if (_state == DottoState.ko) return;
    if (_state == DottoState.sleepy || personality.isSleeping) {
      _wakeIfSleeping(fromTouch: false);
      _setState(DottoState.happy, expression: DottoExpression.happy, priority: DottoPriority.faceDownSleep);
      _randomHold = 1.8;
      audio.playWake();
      _globalDim = 1.0;
    }
  }

  void _onExtremeTilt(double direction) {
    if (!_booted || _suspended) return;
    if (_state == DottoState.ko || _state == DottoState.sleepy || _pettingActive) return;
    if (_state == DottoState.loved && _loveHoldRemaining > 0) return;
    personality.resetIdle();
    _setState(DottoState.surprised, expression: DottoExpression.surprised, priority: DottoPriority.tiltReaction);
    _surprisedHold = 0.8;
    _bounceY = -0.6;
  }

  void _wakeIfSleeping({required bool fromTouch}) {
    if (_state == DottoState.sleepy || personality.isSleeping) {
      personality.wake();
      _globalDim = 1.0;
      if (fromTouch) {
        // Waking from sleep is a face-down-level transition (explicit wake).
        _setState(DottoState.neutral,
            expression: DottoExpression.neutral, priority: DottoPriority.faceDownSleep);
      }
    }
  }

  // State management

  bool _canOverride(DottoPriority incoming) {
    // Higher priority value? We defined enum in increasing visual priority order? Check:
    // suspend(0) highest in our list semantics? No - we want suspend highest.
    // We'll map manually.
    return priorityRank(incoming) <= priorityRank(_currentPriorityForState(_state));
  }

  static int priorityRank(DottoPriority p) {
    // Lower number = higher priority.
    switch (p) {
      case DottoPriority.suspend:
        return 0;
      case DottoPriority.ko:
        return 1;
      case DottoPriority.faceDownSleep:
        return 2;
      case DottoPriority.activePetting:
        return 3;
      case DottoPriority.doubleTapLove:
        return 4;
      case DottoPriority.shake:
        return 5;
      case DottoPriority.poke:
        return 6;
      case DottoPriority.tiltReaction:
        return 7;
      case DottoPriority.randomIdle:
        return 8;
      case DottoPriority.ambient:
        return 9;
    }
  }

  DottoPriority _currentPriorityForState(DottoState s) {
    switch (s) {
      case DottoState.boot:
        return DottoPriority.ambient;
      case DottoState.ko:
        return DottoPriority.ko;
      case DottoState.sleepy:
        return DottoPriority.faceDownSleep;
      case DottoState.loved:
        return _pettingActive ? DottoPriority.activePetting : DottoPriority.doubleTapLove;
      case DottoState.surprised:
        return DottoPriority.poke;
      case DottoState.dizzy:
        return DottoPriority.shake;
      case DottoState.happy:
      case DottoState.neutral:
        return DottoPriority.randomIdle;
    }
  }

  void _setState(
    DottoState newState, {
    DottoExpression? expression,
    required DottoPriority priority,
    bool force = false,
  }) {
    if (_state == DottoState.ko && newState != DottoState.neutral && newState != DottoState.ko) {
      // KO can only exit via reboot to neutral.
      return;
    }
    if (!force) {
      if (_state == DottoState.sleepy &&
          newState != DottoState.sleepy &&
          priorityRank(priority) > priorityRank(DottoPriority.faceDownSleep)) {
        return;
      }
      if (!_canOverride(priority) && _state != newState) return;
    }
    _state = newState;
    _stateTime = 0;
    if (expression != null) {
      this.expression.setExpression(expression);
    } else {
      this.expression.setExpression(newState.defaultExpression);
    }
  }

  // Tick

  void _tick(Duration elapsed, double dt) {
    if (_suspended) return;
    _stateTime += dt;

    // Update gesture pending-tap resolution
    gesture.tick(elapsed);

    // Motion sample
    final motionSample = motion.currentSample;
    _tiltX += ((motionSample.tiltX * 2.2) - _tiltX) * (1 - math.exp(-8 * dt));
    _tiltY += ((motionSample.tiltY * 1.2) - _tiltY) * (1 - math.exp(-8 * dt));

    // Bounce decay
    if (_bounceY.abs() > 0.01) {
      _bounceY += (0 - _bounceY) * (1 - math.exp(-10 * dt));
    } else {
      _bounceY = 0;
    }
    // Wobble decay
    if (_wobbleX.abs() > 0.01) {
      _wobblePhase += dt * 10;
      _wobbleX += (0 - _wobbleX) * (1 - math.exp(-2.5 * dt));
    } else {
      _wobbleX = 0;
    }

    // Boot idle animation
    if (!_booted) {
      _bootBlink += dt;
      _updateBootTargets();
      grid.step(dt, brightnessSpeed: 8.0, colorSpeed: 6.0);
      repaint.value++;
      return;
    }

    // KO handling
    if (_state == DottoState.ko) {
      _koTimer += dt;
      if (!_koRebooting && _koTimer > 1.8) {
        _koRebooting = true;
        // start reboot flicker then neutral
      }
      if (_koRebooting) {
        // Flicker effect
        final flicker = (math.sin(_koTimer * 30) > 0) ? 1.0 : 0.2;
        _globalDim = 0.3 + 0.3 * flicker;
        if (_koTimer > 2.8) {
          _koRebooting = false;
          _globalDim = 1.0;
          _state = DottoState.neutral;
          expression.setExpression(DottoExpression.neutral, force: true);
          personality.wake();
        }
      }
    }

    // Surprised hold
    if (_state == DottoState.surprised && _surprisedHold > 0) {
      _surprisedHold -= dt;
      if (_surprisedHold <= 0 && _pokeReactionDelay < 0) {
        // return to neutral if not waiting for poke follow-up
        if (!_pettingActive) {
          _setState(DottoState.neutral, expression: DottoExpression.neutral, priority: DottoPriority.ambient, force: true);
        }
      }
    }

    // Poke delayed random reaction (after double-tap window)
    if (_pokeReactionDelay >= 0) {
      _pokeReactionDelay -= dt;
      if (_pokeReactionDelay < 0) {
        // no double tap came; pick a random appropriate reaction
        if (_state == DottoState.surprised) {
          final next = _pickPostPokeReaction();
          _setState(_stateForExpression(next), expression: next, priority: DottoPriority.randomIdle, force: true);
          _randomHold = 1.4 + _rng.nextDouble() * 0.8;
          if (next == DottoExpression.loved) {
            particles.burstHearts(x: 32, y: 20, count: 4);
          }
        }
      }
    }

    // Loved hold / petting
    if (_state == DottoState.loved) {
      if (_pettingActive) {
        _loveHoldRemaining = 1.0;
        // gentle ambient heart trickle
        _petHeartAccumulator += dt * 0.8;
        if (_petHeartAccumulator >= 1.0) {
          _petHeartAccumulator = 0;
          _spawnPetHeart(intensity: math.max(0.25, gesture.petIntensity));
        }
      } else {
        _loveHoldRemaining -= dt;
        if (_loveHoldRemaining <= 0) {
          _setState(DottoState.neutral, expression: DottoExpression.neutral, priority: DottoPriority.ambient, force: true);
        }
      }
    }

    // Random reaction hold
    if (_randomHold > 0) {
      _randomHold -= dt;
      if (_randomHold <= 0 && !_pettingActive && _state != DottoState.ko && _state != DottoState.sleepy && _state != DottoState.dizzy) {
        if (_state != DottoState.loved || _loveHoldRemaining <= 0) {
          _setState(DottoState.neutral, expression: DottoExpression.neutral, priority: DottoPriority.ambient, force: true);
        }
      }
    }

    // Dizzy auto-recovery
    if (_state == DottoState.dizzy && _stateTime > 2.2) {
      _setState(DottoState.neutral, expression: DottoExpression.neutral, priority: DottoPriority.ambient, force: true);
      _wobbleX = 0;
    }

    // Personality (idle/random/sleep)
    final blocked = _pettingActive ||
        _state == DottoState.ko ||
        _state == DottoState.sleepy ||
        _state == DottoState.surprised ||
        _state == DottoState.dizzy ||
        (_state == DottoState.loved && _loveHoldRemaining > 0) ||
        _pokeReactionDelay >= 0;
    final personalityEvent = personality.update(dt, state: _state, blocked: blocked);
    if (personalityEvent == DottoEvent.idleTimeout) {
      _onIdleSleep();
    } else if (personalityEvent == DottoEvent.randomReaction) {
      _onRandomReaction();
    }

    // Sleep Z particles
    if (_state == DottoState.sleepy) {
      _sleepZAccumulator += dt;
      if (_sleepZAccumulator > 1.2) {
        _sleepZAccumulator = 0;
        particles.spawnZ(x: 42 + _rng.nextDouble() * 6, y: 10 + _rng.nextDouble() * 3);
      }
      _globalDim = math.max(0.35, _globalDim - dt * 0.15);
    } else {
      _sleepZAccumulator = 0;
      _globalDim = math.min(1.0, _globalDim + dt * 0.8);
    }

    // Surprise sparkles
    if (_state == DottoState.surprised && _stateTime < 0.5) {
      if (_rng.nextDouble() < dt * 8) {
        particles.spawnSparkle(x: 18 + _rng.nextDouble() * 28, y: 6 + _rng.nextDouble() * 10);
      }
    }

    // Laugh celebration
    if (expression.current == DottoExpression.laugh && _stateTime < 0.6) {
      if (_rng.nextDouble() < dt * 10) {
        particles.spawnCelebrate(x: 30 + _rng.nextDouble() * 6, y: 12);
      }
    }

    // Tear for sad
    if (expression.current == DottoExpression.sad && _stateTime > 0.4 && _stateTime < 2.0) {
      if (_rng.nextDouble() < dt * 0.8) {
        // tear near right eye
        particles.spawnTear(x: 44, y: 13);
      }
    }

    // Update particles
    particles.update(dt);

    // Update expression targets
    expression.update(
      dt,
      state: _state,
      tiltX: _state == DottoState.sleepy ? 0 : _tiltX,
      tiltY: _state == DottoState.sleepy ? 0 : _tiltY,
      bounceY: _bounceY,
      wobbleX: _wobbleX,
      wobblePhase: _wobblePhase,
      globalDim: _globalDim,
      allowBlink: _state != DottoState.ko && _state != DottoState.sleepy,
      allowGlance: _state != DottoState.ko && _state != DottoState.sleepy && !_pettingActive,
    );

    // Step grid interpolation
    final speed = _state == DottoState.sleepy ? 4.0 : 10.0;
    grid.step(dt, brightnessSpeed: speed, colorSpeed: 8.0);

    repaint.value++;
  }

  void _onIdleSleep() {
    if (_state == DottoState.ko || _pettingActive) return;
    _pettingActive = false;
    audio.stopPurr();
    _setState(DottoState.sleepy, expression: DottoExpression.sleepy, priority: DottoPriority.faceDownSleep);
  }

  void _onRandomReaction() {
    if (_state != DottoState.neutral) return;
    final next = personality.pickRandomReaction();
    _setState(_stateForExpression(next), expression: next, priority: DottoPriority.randomIdle);
    _randomHold = personality.randomReactionDuration().inMilliseconds / 1000.0;
    if (next == DottoExpression.loved) {
      particles.burstHearts(x: 32, y: 20, count: 5);
      audio.playLove();
    } else if (next == DottoExpression.happy) {
      // subtle
    } else if (next == DottoExpression.surprised) {
      audio.playPoke();
    }
  }

  DottoExpression _pickPostPokeReaction() {
    final roll = _rng.nextDouble();
    if (roll < 0.30) return DottoExpression.happy;
    if (roll < 0.50) return DottoExpression.laugh;
    if (roll < 0.65) return DottoExpression.wink;
    if (roll < 0.80) return DottoExpression.loved;
    if (roll < 0.90) return DottoExpression.neutral;
    return DottoExpression.surprised;
  }

  DottoState _stateForExpression(DottoExpression e) {
    switch (e) {
      case DottoExpression.loved:
        return DottoState.loved;
      case DottoExpression.happy:
      case DottoExpression.laugh:
      case DottoExpression.wink:
        return DottoState.happy;
      case DottoExpression.surprised:
      case DottoExpression.scared:
        return DottoState.surprised;
      case DottoExpression.dizzy:
        return DottoState.dizzy;
      case DottoExpression.sleepy:
        return DottoState.sleepy;
      case DottoExpression.ko:
        return DottoState.ko;
      case DottoExpression.neutral:
      case DottoExpression.sad:
      case DottoExpression.angry:
        return DottoState.neutral;
    }
  }

  void _updateBootTargets() {
    grid.clearTargets();
    // Two blinking green pixel eyes.
    final blink = (math.sin(_bootBlink * 2.2) > 0.85);
    const eyeY = 10;
    const leftX = 22;
    const rightX = 38;
    if (!blink) {
      // 3x5 eyes
      for (int dy = 0; dy < 5; dy++) {
        for (int dx = 0; dx < 3; dx++) {
          grid.setTarget(leftX + dx, eyeY + dy, 0.9, const Color(0xFF4EF08A));
          grid.setTarget(rightX + dx, eyeY + dy, 0.9, const Color(0xFF4EF08A));
        }
      }
    } else {
      // closed lines
      for (int dx = 0; dx < 3; dx++) {
        grid.setTarget(leftX + dx, eyeY + 2, 0.9, const Color(0xFF4EF08A));
        grid.setTarget(rightX + dx, eyeY + 2, 0.9, const Color(0xFF4EF08A));
      }
    }

    // TAP TO WAKE (pixel font rendered by painter overlay; keep grid minimal)
  }

  // Haptics (safe)
  void _safeHapticMedium() {
    try {
      HapticFeedback.mediumImpact();
    } catch (_) {}
  }

  void _safeHapticSelection() {
    try {
      // throttle: only when accumulator triggered (caller already throttles)
      HapticFeedback.selectionClick();
    } catch (_) {}
  }

  void _safeHapticHeavy() {
    try {
      HapticFeedback.heavyImpact();
    } catch (_) {}
  }
}
