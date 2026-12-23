import 'package:flutter_test/flutter_test.dart';
import 'package:dotto/rendering/pixel_patterns.dart';
import 'package:dotto/rendering/led_grid.dart';

void main() {
  test('all 12 expressions exist and are distinct', () {
    final patterns = PixelPatterns.buildAll();
    expect(patterns.keys.toSet(), {
      'neutral', 'loved', 'happy', 'laugh', 'wink', 'surprised',
      'sad', 'angry', 'dizzy', 'sleepy', 'scared', 'ko',
    });

    String sig(ExpressionPattern p) {
      final b = StringBuffer();
      void add(List<PatternPixel> pxs) {
        final list = pxs.map((e) => '${e.dx},${e.dy},${e.color.toARGB32()},${e.brightness}').toList()..sort();
        b.write(list.join('|'));
        b.write(';;');
      }
      add(p.leftEye);
      add(p.rightEye);
      add(p.mouth);
      add(p.extras);
      b.write(p.faceColor.toARGB32());
      b.write(p.dimFactor);
      return b.toString();
    }

    final sigs = <String, String>{};
    patterns.forEach((name, p) {
      final s = sig(p);
      expect(sigs.containsValue(s), isFalse, reason: 'Expression $name duplicates another');
      sigs[name] = s;
    });
    expect(sigs.length, 12);
  });

  test('grid applies pattern and interpolates', () {
    final grid = LedGrid();
    final patterns = PixelPatterns.buildAll();
    final loved = patterns['loved']!;
    grid.applyExpression(loved);
    expect(grid.targetBrightness.any((v) => v > 0), isTrue);
    // before step current is zero
    expect(grid.currentBrightness.any((v) => v > 0), isFalse);
    grid.step(1 / 60);
    expect(grid.currentBrightness.any((v) => v > 0), isTrue);
  });

  test('loved expression has squint eyes and omega mouth pixels', () {
    final patterns = PixelPatterns.buildAll();
    final loved = patterns['loved']!;
    // 7 pixels in stepped pattern for left eye (per spec approx 7) - our pattern has 7 lit.
    expect(loved.leftEye.length, 7);
    expect(loved.rightEye.length, 7);
    // mouth has vertical columns and bottom pixels; non-empty
    expect(loved.mouth.isNotEmpty, isTrue);
  });
}
