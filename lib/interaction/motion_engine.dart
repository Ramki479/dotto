import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';

class MotionSample {
  MotionSample({
    required this.tiltX,
    required this.tiltY,
    required this.shakeIntensity,
    required this.isFaceDown,
    required this.isFaceUp,
    required this.extremeTilt,
  });

  final double tiltX; // -1..1 visual offset influence
  final double tiltY; // -1..1
  final double shakeIntensity; // 0..n
  final bool isFaceDown;
  final bool isFaceUp;
  final bool extremeTilt;
}

class MotionEngine {
  MotionEngine({this.onShake, this.onViolentShake, this.onFaceDown, this.onFaceUp, this.onExtremeTilt});

  final void Function(double intensity)? onShake;
  final void Function(double intensity)? onViolentShake;
  final VoidCallback? onFaceDown;
  final VoidCallback? onFaceUp;
  final void Function(double direction)? onExtremeTilt;

  static const MethodChannel _rotationChannel = MethodChannel('dotto/rotation');

  StreamSubscription<AccelerometerEvent>? _accelSub;
  StreamSubscription<UserAccelerometerEvent>? _userAccelSub;

  bool _running = false;
  bool get isRunning => _running;

  // Smoothed gravity/tilt
  double _gX = 0;
  double _gY = 0;
  double _gZ = 9.8;
  bool _hasGravity = false;

  double _tiltX = 0;
  double _tiltY = 0;

  // Shake detection
  double _shakePeak = 0;
  int _lastShakeEventMs = -10000;
  int _lastViolentShakeEventMs = -10000;

  // Face down/up
  int _faceDownMs = 0;
  int _faceUpMs = 0;
  bool _faceDownActive = false;
  bool _faceUpActive = false;
  int _lastFaceDownEventMs = -10000;
  int _lastFaceUpEventMs = -10000;

  // Extreme tilt
  int _extremeTiltMs = 0;
  int _lastExtremeTiltEventMs = -10000;
  bool _extremeTiltArmed = true;

  // Display rotation (Surface.ROTATION_*) 0,1,2,3 => 0,90,180,270
  int _rotation = 0;
  int _rotationPollMs = 0;

  // Config
  static const double _lpAlpha = 0.12; // low-pass for gravity
  static const double _tiltDamping = 0.12;
  static const double _tiltDeadZone = 0.05;
  static const double _tiltMax = 1.0;
  static const double _tiltSensitivity = 0.16; // maps m/s^2 to tilt units

  static const double _shakeThreshold = 11.0;
  static const double _violentShakeThreshold = 18.0;
  static const int _shakeCooldownMs = 900;
  static const int _violentShakeCooldownMs = 2200;

  static const double _faceDownZ = -6.5;
  static const double _faceUpZ = 6.5;
  static const int _faceHoldMs = 650;

  static const double _extremeTiltThreshold = 7.5; // in mapped axis units
  static const int _extremeTiltHoldMs = 450;
  static const int _extremeTiltCooldownMs = 2500;

  MotionSample get currentSample => MotionSample(
        tiltX: _tiltX,
        tiltY: _tiltY,
        shakeIntensity: _shakePeak,
        isFaceDown: _faceDownActive,
        isFaceUp: _faceUpActive,
        extremeTilt: _extremeTiltMs >= _extremeTiltHoldMs,
      );

  Future<void> start() async {
    if (_running) return;
    _running = true;
    await _refreshRotation();
    _rotationPollMs = 0;
    _resetFilters();

    try {
      _accelSub = accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval)
          .listen(_onAccel, onError: (_) {});
    } catch (_) {
      // Sensors unavailable; keep app alive.
    }
    try {
      _userAccelSub = userAccelerometerEventStream(samplingPeriod: SensorInterval.gameInterval)
          .listen(_onUserAccel, onError: (_) {});
    } catch (_) {}
  }

  Future<void> stop() async {
    _running = false;
    await _accelSub?.cancel();
    await _userAccelSub?.cancel();
    _accelSub = null;
    _userAccelSub = null;
  }

  void resetFilters() => _resetFilters();

  void _resetFilters() {
    _hasGravity = false;
    _gX = 0;
    _gY = 0;
    _gZ = 9.8;
    _tiltX = 0;
    _tiltY = 0;
    _shakePeak = 0;
    _faceDownMs = 0;
    _faceUpMs = 0;
    _faceDownActive = false;
    _faceUpActive = false;
    _extremeTiltMs = 0;
    _extremeTiltArmed = true;
  }

  Future<void> _refreshRotation() async {
    try {
      final value = await _rotationChannel.invokeMethod<int>('getRotation');
      if (value != null) _rotation = value;
    } catch (_) {
      // Fallback: assume landscape-left/rotation 1 or keep last.
    }
  }

  /// Map raw sensor axes to display-aligned axes based on Android display rotation.
  /// rotation: 0=ROTATION_0 (portrait), 1=ROTATION_90, 2=ROTATION_180, 3=ROTATION_270
  static Point2 mapToDisplay(double x, double y, int rotation) {
    switch (rotation) {
      case 0: // portrait natural
        return Point2(x, y);
      case 1: // landscape (90deg)
        // Display X aligns with -sensorY, Display Y aligns with sensorX
        return Point2(-y, x);
      case 2: // reverse portrait
        return Point2(-x, -y);
      case 3: // reverse landscape (270deg)
        return Point2(y, -x);
      default:
        return Point2(-y, x);
    }
  }

  void _onAccel(AccelerometerEvent event) {
    if (!_running) return;
    // Low-pass to isolate gravity.
    if (!_hasGravity) {
      _gX = event.x;
      _gY = event.y;
      _gZ = event.z;
      _hasGravity = true;
    } else {
      _gX = _gX + _lpAlpha * (event.x - _gX);
      _gY = _gY + _lpAlpha * (event.y - _gY);
      _gZ = _gZ + _lpAlpha * (event.z - _gZ);
    }

    final mapped = mapToDisplay(_gX, _gY, _rotation);
    // In landscape, tilting left/right should move face horizontally.
    // Mapped X gives horizontal gravity component in display coords.
    var tx = (mapped.x * _tiltSensitivity).clamp(-_tiltMax, _tiltMax);
    var ty = (-mapped.y * _tiltSensitivity * 0.35).clamp(-_tiltMax, _tiltMax);
    if (tx.abs() < _tiltDeadZone) tx = 0;
    if (ty.abs() < _tiltDeadZone) ty = 0;
    // Damped follow
    _tiltX += (tx - _tiltX) * _tiltDamping;
    _tiltY += (ty - _tiltY) * _tiltDamping;

    final nowMs = DateTime.now().millisecondsSinceEpoch;

    // Poll rotation occasionally (cheap, infrequent).
    _rotationPollMs += 16;
    if (_rotationPollMs >= 1000) {
      _rotationPollMs = 0;
      _refreshRotation();
    }

    // Face down/up using Z.
    if (_gZ < _faceDownZ) {
      _faceDownMs += 16;
      _faceUpMs = 0;
    } else if (_gZ > _faceUpZ) {
      _faceUpMs += 16;
      _faceDownMs = 0;
    } else {
      // hysteresis: decay counters slowly
      _faceDownMs = math.max(0, _faceDownMs - 32);
      _faceUpMs = math.max(0, _faceUpMs - 32);
    }

    if (!_faceDownActive && _faceDownMs >= _faceHoldMs && (nowMs - _lastFaceDownEventMs) > 1500) {
      _faceDownActive = true;
      _faceUpActive = false;
      _lastFaceDownEventMs = nowMs;
      onFaceDown?.call();
    }
    if (_faceDownActive && _gZ > -2.0) {
      _faceDownActive = false; // released
    }

    if (!_faceUpActive && _faceUpMs >= _faceHoldMs && (nowMs - _lastFaceUpEventMs) > 1500) {
      _faceUpActive = true;
      _faceDownActive = false;
      _lastFaceUpEventMs = nowMs;
      onFaceUp?.call();
    }
    if (_faceUpActive && _gZ < 2.0) {
      _faceUpActive = false;
    }

    // Extreme tilt
    final absTiltAxis = mapped.x.abs();
    if (absTiltAxis > _extremeTiltThreshold && _extremeTiltArmed) {
      _extremeTiltMs += 16;
      if (_extremeTiltMs >= _extremeTiltHoldMs && (nowMs - _lastExtremeTiltEventMs) > _extremeTiltCooldownMs) {
        _lastExtremeTiltEventMs = nowMs;
        _extremeTiltArmed = false;
        onExtremeTilt?.call(mapped.x.sign);
      }
    } else {
      _extremeTiltMs = math.max(0, _extremeTiltMs - 16);
      if (absTiltAxis < 3.0) {
        _extremeTiltArmed = true;
      }
    }
  }

  void _onUserAccel(UserAccelerometerEvent event) {
    if (!_running) return;
    // Use gravity-removed magnitude for shake.
    final mag = math.sqrt(event.x * event.x + event.y * event.y + event.z * event.z);
    if (mag > _shakePeak) {
      _shakePeak = mag;
    } else {
      _shakePeak *= 0.92; // decay
    }
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (mag > _violentShakeThreshold && (nowMs - _lastViolentShakeEventMs) > _violentShakeCooldownMs) {
      _lastViolentShakeEventMs = nowMs;
      _lastShakeEventMs = nowMs; // suppress normal shake
      onViolentShake?.call(mag);
    } else if (mag > _shakeThreshold && (nowMs - _lastShakeEventMs) > _shakeCooldownMs) {
      _lastShakeEventMs = nowMs;
      onShake?.call(mag);
    }
  }
}

class Point2 {
  const Point2(this.x, this.y);
  final double x;
  final double y;
}
