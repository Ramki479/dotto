import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dotto/interaction/gesture_engine.dart';

void main() {
  test('single tap emits immediately (responsive) and no duplicate after window', () {
    final events = <GestureKind>[];
    final engine = GestureEngine(onGesture: (g) => events.add(g.kind), doubleTapWindowMs: 300, touchSlop: 12);
    const down = PointerDownEvent(pointer: 1, position: Offset(100, 100), timeStamp: Duration(milliseconds: 0));
    const up = PointerUpEvent(pointer: 1, position: Offset(101, 101), timeStamp: Duration(milliseconds: 50));
    engine.handlePointerDown(down);
    engine.handlePointerUp(up);
    expect(events, [GestureKind.tap]); // immediate for responsiveness
    engine.tick(const Duration(milliseconds: 400));
    expect(events, [GestureKind.tap]); // no duplicate
  });

  test('double tap emits immediate tap then doubleTap, with no trailing tap', () {
    final events = <GestureKind>[];
    final engine = GestureEngine(onGesture: (g) => events.add(g.kind), doubleTapWindowMs: 300, touchSlop: 12);
    engine.handlePointerDown(const PointerDownEvent(pointer: 1, position: Offset(100, 100), timeStamp: Duration(milliseconds: 0)));
    engine.handlePointerUp(const PointerUpEvent(pointer: 1, position: Offset(100, 100), timeStamp: Duration(milliseconds: 40)));
    engine.tick(const Duration(milliseconds: 100));
    engine.handlePointerDown(const PointerDownEvent(pointer: 2, position: Offset(102, 101), timeStamp: Duration(milliseconds: 120)));
    engine.handlePointerUp(const PointerUpEvent(pointer: 2, position: Offset(102, 101), timeStamp: Duration(milliseconds: 160)));
    engine.tick(const Duration(milliseconds: 500));
    expect(events, [GestureKind.tap, GestureKind.doubleTap]);
  });

  test('movement becomes petting, not tap', () {
    final events = <GestureKind>[];
    final engine = GestureEngine(onGesture: (g) => events.add(g.kind), doubleTapWindowMs: 300, touchSlop: 12);
    engine.handlePointerDown(const PointerDownEvent(pointer: 1, position: Offset(100, 100), timeStamp: Duration(milliseconds: 0)));
    engine.handlePointerMove(const PointerMoveEvent(pointer: 1, position: Offset(130, 110), timeStamp: Duration(milliseconds: 30)));
    engine.handlePointerMove(const PointerMoveEvent(pointer: 1, position: Offset(160, 120), timeStamp: Duration(milliseconds: 60)));
    engine.handlePointerUp(const PointerUpEvent(pointer: 1, position: Offset(160, 120), timeStamp: Duration(milliseconds: 90)));
    engine.tick(const Duration(milliseconds: 500));
    expect(events.contains(GestureKind.petStart), isTrue);
    expect(events.contains(GestureKind.petMove), isTrue);
    expect(events.contains(GestureKind.petEnd), isTrue);
    expect(events.contains(GestureKind.tap), isFalse);
  });
}
