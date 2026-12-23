
import 'package:flutter/gestures.dart';

/// Gesture classification output.
enum GestureKind { tap, doubleTap, petStart, petMove, petEnd, cancel }

class DottoGesture {
  DottoGesture(this.kind, {this.position = Offset.zero, this.intensity = 0.0});
  final GestureKind kind;
  final Offset position;
  final double intensity;
}

typedef GestureCallback = void Function(DottoGesture gesture);

/// Unified pointer-based gesture recognizer.
/// Distinguishes tap, double-tap, and petting/stroking across the full screen.
class GestureEngine {
  GestureEngine({
    required this.onGesture,
    this.doubleTapSlop = 36.0,
    this.doubleTapWindowMs = 300,
    this.touchSlop = 12.0,
    this.petStrokeMinDistance = 18.0,
  });

  final GestureCallback onGesture;
  final double doubleTapSlop;
  final int doubleTapWindowMs;
  final double touchSlop;
  final double petStrokeMinDistance;

  // Pointer tracking
  int? _activePointer;
  Offset _lastPos = Offset.zero;
  Duration _downTime = Duration.zero;
  double _totalDistance = 0;
  bool _isPetting = false;
  bool _movedPastSlop = false;

  // Double tap detection
  Duration _lastTapUpTime = Duration.zero;
  Offset _lastTapUpPos = Offset.zero;
  bool _waitingForDoubleTap = false;
  DottoGesture? _pendingTap;

  // Petting metrics
  double _petIntensity = 0;
  Duration _lastPetEmitTime = Duration.zero;

  /// Called by the controller/ticker each frame to resolve pending single taps.
  void tick(Duration now) {
    if (_waitingForDoubleTap) {
      final ms = (now - _lastTapUpTime).inMilliseconds;
      if (ms > doubleTapWindowMs) {
        if (_pendingTap != null) {
          final tap = _pendingTap!;
          _pendingTap = null;
          onGesture(tap);
        }
        _waitingForDoubleTap = false;
        _pendingTap = null;
      }
    }
    // Decay pet intensity over time if not moving.
    if (_isPetting) {
      final sinceMoveMs = (now - _lastPetEmitTime).inMilliseconds;
      if (sinceMoveMs > 180) {
        _petIntensity *= 0.92;
        if (_petIntensity < 0.05) _petIntensity = 0.0;
      }
    } else {
      _petIntensity *= 0.9;
      if (_petIntensity < 0.02) _petIntensity = 0;
    }
  }

  bool get isPetting => _isPetting;
  double get petIntensity => _petIntensity;

  /// Returns true if the pointer event should be consumed as a face gesture.
  /// The caller can exclude mute icon rect before forwarding.
  void handlePointerDown(PointerDownEvent event, {bool inExcludedArea = false}) {
    if (inExcludedArea) return;
    // Only track primary pointer.
    if (_activePointer != null) return;
    _activePointer = event.pointer;
    _lastPos = event.localPosition;
    _downTime = event.timeStamp;
    _totalDistance = 0;
    _isPetting = false;
    _movedPastSlop = false;
  }

  void handlePointerMove(PointerMoveEvent event) {
    if (event.pointer != _activePointer) return;
    final pos = event.localPosition;
    final delta = pos - _lastPos;
    final dist = delta.distance;
    _totalDistance += dist;
    _lastPos = pos;

    if (!_movedPastSlop && _totalDistance > touchSlop) {
      _movedPastSlop = true;
    }

    if (_movedPastSlop) {
      // Stroke/petting
      if (!_isPetting) {
        _isPetting = true;
        _petIntensity = 0.2;
        onGesture(DottoGesture(GestureKind.petStart, position: pos, intensity: _petIntensity));
      }
      // Increase intensity based on movement.
      final speed = dist; // per-event distance proxy
      final add = (speed / 40.0).clamp(0.02, 0.25);
      _petIntensity = (_petIntensity + add).clamp(0.0, 1.0);
      _lastPetEmitTime = event.timeStamp;
      onGesture(DottoGesture(GestureKind.petMove, position: pos, intensity: _petIntensity));
    }
  }

  void handlePointerUp(PointerUpEvent event) {
    if (event.pointer != _activePointer) return;
    final pos = event.localPosition;

    if (_isPetting) {
      _isPetting = false;
      final intensity = _petIntensity;
      _petIntensity = 0.0;
      onGesture(DottoGesture(GestureKind.petEnd, position: pos, intensity: intensity));
      _resetPointer();
      return;
    }

    // It was a tap (no significant movement)
    final totalTime = (event.timeStamp - _downTime).inMilliseconds;
    if (_totalDistance <= touchSlop && totalTime < 500) {
      _handleTap(pos, event.timeStamp);
    }
    _resetPointer();
  }

  void handlePointerCancel(PointerCancelEvent event) {
    if (event.pointer != _activePointer) return;
    if (_isPetting) {
      _isPetting = false;
      _petIntensity = 0.0;
      onGesture(DottoGesture(GestureKind.petEnd, position: event.localPosition, intensity: 0));
    }
    _resetPointer();
  }

  void _handleTap(Offset pos, Duration now) {
    final sinceLastTap = (now - _lastTapUpTime).inMilliseconds;
    final distFromLastTap = (pos - _lastTapUpPos).distance;
    if (_waitingForDoubleTap && sinceLastTap <= doubleTapWindowMs && distFromLastTap <= doubleTapSlop) {
      // Double tap confirmed.
      _waitingForDoubleTap = false;
      _pendingTap = null;
      _lastTapUpTime = Duration.zero;
      onGesture(DottoGesture(GestureKind.doubleTap, position: pos));
      return;
    }

    // Emit tap immediately for responsiveness, but keep window open so a
    // second tap can become a double-tap (controller cancels poke follow-up).
    _waitingForDoubleTap = true;
    _lastTapUpTime = now;
    _lastTapUpPos = pos;
    _pendingTap = null;
    onGesture(DottoGesture(GestureKind.tap, position: pos));
  }

  void _resetPointer() {
    _activePointer = null;
    _movedPastSlop = false;
    _totalDistance = 0;
  }

  void reset() {
    _activePointer = null;
    _isPetting = false;
    _movedPastSlop = false;
    _waitingForDoubleTap = false;
    _pendingTap = null;
    _petIntensity = 0;
    _totalDistance = 0;
  }
}
