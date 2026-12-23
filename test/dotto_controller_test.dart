import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dotto/core/dotto_controller.dart';
import 'package:dotto/core/dotto_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const size = Size(800, 400);

  void stubChannels() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') return null;
      return null;
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('dotto/rotation'), (call) async => 1);
  }

  PointerDownEvent down(int pointer, Offset pos, Duration t) =>
      PointerDownEvent(pointer: pointer, position: pos, timeStamp: t);
  PointerUpEvent up(int pointer, Offset pos, Duration t) =>
      PointerUpEvent(pointer: pointer, position: pos, timeStamp: t);

  testWidgets('poke reaction resolves and loved state recovers to neutral', (tester) async {
    stubChannels();
    final controller = DottoController();
    addTearDown(controller.dispose);
    controller.start();

    // Boot on first tap.
    controller.handlePointerDown(down(1, const Offset(400, 200), Duration.zero), size);
    expect(controller.booted, isTrue);
    expect(controller.state, DottoState.neutral);
    await tester.pump();

    // Single poke.
    controller.handlePointerDown(down(2, const Offset(300, 200), const Duration(milliseconds: 100)), size);
    controller.handlePointerUp(up(2, const Offset(300, 200), const Duration(milliseconds: 120)), size);
    expect(controller.state, DottoState.surprised);

    // After the double-tap window, the surprised state must resolve.
    // Pump frame-by-frame so dt is not clamped by the ticker's 50ms guard.
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(controller.state, isNot(DottoState.surprised));

    // Double tap -> loved.
    controller.handlePointerDown(down(3, const Offset(300, 200), const Duration(milliseconds: 1500)), size);
    controller.handlePointerUp(up(3, const Offset(300, 200), const Duration(milliseconds: 1520)), size);
    controller.handlePointerDown(down(4, const Offset(302, 201), const Duration(milliseconds: 1580)), size);
    controller.handlePointerUp(up(4, const Offset(302, 201), const Duration(milliseconds: 1600)), size);
    expect(controller.state, DottoState.loved);

    // Loved hold expires and must return to neutral (or an idle reaction).
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (controller.state == DottoState.neutral) break;
    }
    expect(controller.state, DottoState.neutral);
  });
}
