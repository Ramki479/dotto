import 'package:flutter_test/flutter_test.dart';
import 'package:dotto/interaction/motion_engine.dart';

void main() {
  group('MotionEngine.mapToDisplay', () {
    test('rotation 0 keeps axes', () {
      final p = MotionEngine.mapToDisplay(3.0, 4.0, 0);
      expect(p.x, 3.0);
      expect(p.y, 4.0);
    });

    test('rotation 90 (landscape) maps correctly', () {
      final p = MotionEngine.mapToDisplay(3.0, 4.0, 1);
      expect(p.x, -4.0);
      expect(p.y, 3.0);
    });

    test('rotation 180 maps correctly', () {
      final p = MotionEngine.mapToDisplay(3.0, 4.0, 2);
      expect(p.x, -3.0);
      expect(p.y, -4.0);
    });

    test('rotation 270 maps correctly', () {
      final p = MotionEngine.mapToDisplay(3.0, 4.0, 3);
      expect(p.x, 4.0);
      expect(p.y, -3.0);
    });

    test('landscape left/right produce opposite horizontal tilt', () {
      // Same physical gravity vector yields opposite display X for 90 vs 270.
      final r90 = MotionEngine.mapToDisplay(0.0, 5.0, 1);
      final r270 = MotionEngine.mapToDisplay(0.0, 5.0, 3);
      expect(r90.x, -r270.x);
      expect(r90.x, -5.0);
      expect(r270.x, 5.0);
    });
  });
}
