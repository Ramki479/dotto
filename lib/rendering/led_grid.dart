import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'pixel_patterns.dart';

/// Logical LED matrix with current/target brightness and per-cell color.
/// Uses typed buffers for performance.
class LedGrid {
  LedGrid({this.cols = DottoLayout.cols, this.rows = DottoLayout.rows})
      : cellCount = cols * rows,
        currentBrightness = Float32List(cols * rows),
        targetBrightness = Float32List(cols * rows),
        currentR = Float32List(cols * rows),
        currentG = Float32List(cols * rows),
        currentB = Float32List(cols * rows),
        targetR = Float32List(cols * rows),
        targetG = Float32List(cols * rows),
        targetB = Float32List(cols * rows);

  final int cols;
  final int rows;
  final int cellCount;

  final Float32List currentBrightness;
  final Float32List targetBrightness;
  final Float32List currentR;
  final Float32List currentG;
  final Float32List currentB;
  final Float32List targetR;
  final Float32List targetG;
  final Float32List targetB;

  // Precomputed geometry
  Float32List cellLeft = Float32List(0);
  Float32List cellTop = Float32List(0);
  double cellSize = 0;
  double cellGap = 0;
  double pixelSize = 0;
  double originX = 0;
  double originY = 0;
  double gridWidth = 0;
  double gridHeight = 0;
  Size lastSize = Size.zero;

  int index(int col, int row) => row * cols + col;

  bool inBounds(int col, int row) =>
      col >= 0 && col < cols && row >= 0 && row < rows;

  void clearTargets() {
    targetBrightness.fillRange(0, cellCount, 0.0);
  }

  void setTarget(int col, int row, double brightness, Color color) {
    if (!inBounds(col, row)) return;
    final i = index(col, row);
    if (brightness > targetBrightness[i] || targetBrightness[i] <= 0.001) {
      targetBrightness[i] = brightness;
      targetR[i] = color.r;
      targetG[i] = color.g;
      targetB[i] = color.b;
    }
  }

  void setTargetForce(int col, int row, double brightness, Color color) {
    if (!inBounds(col, row)) return;
    final i = index(col, row);
    targetBrightness[i] = brightness;
    targetR[i] = color.r;
    targetG[i] = color.g;
    targetB[i] = color.b;
  }

  void applyPattern(
    List<PatternPixel> pixels, {
    int dx = 0,
    int dy = 0,
    double scaleBrightness = 1.0,
    Color? overrideColor,
  }) {
    for (final p in pixels) {
      final c = p.dx + dx;
      final r = p.dy + dy;
      if (!inBounds(c, r)) continue;
      final color = overrideColor ?? p.color;
      setTarget(c, r, (p.brightness * scaleBrightness).clamp(0.0, 1.0), color);
    }
  }

  void applyExpression(
    ExpressionPattern pattern, {
    int dx = 0,
    int dy = 0,
    double scaleBrightness = 1.0,
    bool useFaceColor = false,
  }) {
    final override = useFaceColor ? pattern.faceColor : null;
    applyPattern(pattern.leftEye,
        dx: dx,
        dy: dy,
        scaleBrightness: scaleBrightness * pattern.dimFactor,
        overrideColor: override);
    applyPattern(pattern.rightEye,
        dx: dx,
        dy: dy,
        scaleBrightness: scaleBrightness * pattern.dimFactor,
        overrideColor: override);
    applyPattern(pattern.mouth,
        dx: dx,
        dy: dy,
        scaleBrightness: scaleBrightness * pattern.dimFactor,
        overrideColor: override);
    applyPattern(pattern.extras,
        dx: dx, dy: dy, scaleBrightness: scaleBrightness, overrideColor: null);
  }

  /// Recompute cell geometry when canvas size changes.
  void layout(Size size) {
    if (size == lastSize && cellLeft.length == cellCount) return;
    lastSize = size;
    final paddingX = size.width * 0.04;
    final paddingY = size.height * 0.06;
    final availW = size.width - paddingX * 2;
    final availH = size.height - paddingY * 2;
    final cellW = availW / cols;
    final cellH = availH / rows;
    cellSize = cellW < cellH ? cellW : cellH;
    cellGap = (cellSize * 0.18).clamp(0.5, 2.0);
    pixelSize = cellSize - cellGap;
    if (pixelSize < 1.0) pixelSize = 1.0;
    gridWidth = cols * cellSize;
    gridHeight = rows * cellSize;
    originX = (size.width - gridWidth) / 2;
    originY = (size.height - gridHeight) / 2;

    cellLeft = Float32List(cellCount);
    cellTop = Float32List(cellCount);
    for (int r = 0; r < rows; r++) {
      final top = originY + r * cellSize + cellGap / 2;
      for (int c = 0; c < cols; c++) {
        final i = index(c, r);
        cellLeft[i] = originX + c * cellSize + cellGap / 2;
        cellTop[i] = top;
      }
    }
  }

  /// Frame-rate-independent interpolation toward targets.
  void step(double dt, {double brightnessSpeed = 10.0, double colorSpeed = 8.0}) {
    final a = 1.0 - math.exp(-brightnessSpeed * dt);
    final ac = 1.0 - math.exp(-colorSpeed * dt);
    for (int i = 0; i < cellCount; i++) {
      final tb = targetBrightness[i];
      final cb = currentBrightness[i];
      final db = tb - cb;
      if (db.abs() < 0.0015) {
        currentBrightness[i] = tb;
      } else {
        currentBrightness[i] = cb + db * a;
      }

      final dr = targetR[i] - currentR[i];
      final dg = targetG[i] - currentG[i];
      final dbi = targetB[i] - currentB[i];
      if (dr.abs() < 0.002 && dg.abs() < 0.002 && dbi.abs() < 0.002) {
        currentR[i] = targetR[i];
        currentG[i] = targetG[i];
        currentB[i] = targetB[i];
      } else {
        currentR[i] += dr * ac;
        currentG[i] += dg * ac;
        currentB[i] += dbi * ac;
      }
    }
  }

  void snapToTargets() {
    for (int i = 0; i < cellCount; i++) {
      currentBrightness[i] = targetBrightness[i];
      currentR[i] = targetR[i];
      currentG[i] = targetG[i];
      currentB[i] = targetB[i];
    }
  }

  void dimAll(double factor) {
    for (int i = 0; i < cellCount; i++) {
      currentBrightness[i] *= factor;
      targetBrightness[i] *= factor;
    }
  }
}
