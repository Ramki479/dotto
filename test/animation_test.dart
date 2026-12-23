import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:dotto/rendering/led_grid.dart';
import 'package:dotto/rendering/pixel_patterns.dart';

void main() {
  test('brightness interpolation is frame-rate independent-ish', () {
    final a = LedGrid();
    final b = LedGrid();
    final pat = PixelPatterns.buildAll()['neutral']!;
    a.applyExpression(pat);
    b.applyExpression(pat);

    // step a with two half steps
    a.step(1 / 120);
    a.step(1 / 120);
    // step b with one full step
    b.step(1 / 60);

    // Should be close (not necessarily identical due to exponential)
    double diff = 0;
    for (int i = 0; i < a.cellCount; i++) {
      diff += (a.currentBrightness[i] - b.currentBrightness[i]).abs();
    }
    final avg = diff / a.cellCount;
    expect(avg, lessThan(0.01));
  });

  test('grid layout computes cell geometry', () {
    final grid = LedGrid();
    grid.layout(const Size(800, 360));
    expect(grid.cellSize, greaterThan(0));
    expect(grid.pixelSize, greaterThan(0));
    expect(grid.pixelSize, lessThan(grid.cellSize));
    expect(grid.originX, greaterThanOrEqualTo(0));
    expect(grid.originY, greaterThanOrEqualTo(0));
  });
}
