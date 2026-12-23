import 'dart:math' as math;
import 'package:flutter/animation.dart';
import 'package:flutter/rendering.dart';

import '../core/dotto_controller.dart';
import 'dotto_colors.dart';
import 'led_grid.dart';
import 'pixel_font.dart';

class DottoPainter extends CustomPainter {
  DottoPainter({required this.controller}) : super(repaint: controller.clock.listenable);

  final DottoController controller;

  // Reusable paints
  final Paint _bgPaint = Paint();
  final Paint _dotPaint = Paint()..isAntiAlias = false;
  final Paint _glowPaint = Paint()..isAntiAlias = false;
  final Paint _pixelPaint = Paint()..isAntiAlias = false;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = controller.grid;
    grid.layout(size);

    // Background
    _bgPaint.color = DottoColors.navy;
    canvas.drawRect(Offset.zero & size, _bgPaint);

    _drawBackgroundDots(canvas, size, grid);

    // Main face pixels (glow pass then crisp pass)
    _drawLedPixels(canvas, grid);

    // Particles (draw in same logical grid space)
    controller.particles.paint(
      canvas,
      originX: grid.originX,
      originY: grid.originY,
      cellSize: grid.cellSize,
      pixelSize: grid.pixelSize,
    );

    // Boot overlay text
    if (!controller.booted) {
      _drawCenteredPixelText(canvas, grid, 'TAP TO WAKE', row: 21, brightness: 0.85);
    }

    // Mute icon (top-right) - only after boot? spec says "only visible control is tiny sound mute/unmute icon" - show always.
    _drawMuteIcon(canvas, size, grid);

    // Subtle screen vignette? no - spec says no unnecessary decoration.
  }

  void _drawBackgroundDots(Canvas canvas, Size size, LedGrid grid) {
    _dotPaint.color = DottoColors.unlitLed;
    // Draw a dim dot for every cell (subtle LED matrix)
    final dotSize = math.max(1.0, grid.pixelSize * 0.28);
    final inset = (grid.pixelSize - dotSize) / 2;
    for (int i = 0; i < grid.cellCount; i++) {
      final left = grid.cellLeft[i] + inset;
      final top = grid.cellTop[i] + inset;
      canvas.drawRect(Rect.fromLTWH(left, top, dotSize, dotSize), _dotPaint);
    }
  }

  void _drawLedPixels(Canvas canvas, LedGrid grid) {
    // Pass 1: glow
    _glowPaint.maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0);
    _glowPaint.isAntiAlias = true;
    for (int i = 0; i < grid.cellCount; i++) {
      final b = grid.currentBrightness[i];
      if (b <= 0.02) continue;
      final left = grid.cellLeft[i];
      final top = grid.cellTop[i];
      final s = grid.pixelSize;
      final a = (b * 0.35).clamp(0.0, 1.0);
      _glowPaint.color = Color.fromARGB(
        (a * 255).round(),
        ((grid.currentR[i] * 255).round()).clamp(0, 255).toInt(),
        ((grid.currentG[i] * 255).round()).clamp(0, 255).toInt(),
        ((grid.currentB[i] * 255).round()).clamp(0, 255).toInt(),
      );
      canvas.drawRect(Rect.fromLTWH(left - 1, top - 1, s + 2, s + 2), _glowPaint);
    }

    // Pass 2: crisp squares
    _pixelPaint.maskFilter = null;
    _pixelPaint.isAntiAlias = false;
    for (int i = 0; i < grid.cellCount; i++) {
      final b = grid.currentBrightness[i];
      if (b <= 0.01) continue;
      final left = grid.cellLeft[i];
      final top = grid.cellTop[i];
      final s = grid.pixelSize;
      // Slight brightness shaping for "natural brightness variation" feel
      final shaped = _shapeBrightness(b);
      _pixelPaint.color = Color.fromARGB(
        (shaped.clamp(0.0, 1.0) * 255).round(),
        ((grid.currentR[i] * 255).round()).clamp(0, 255).toInt(),
        ((grid.currentG[i] * 255).round()).clamp(0, 255).toInt(),
        ((grid.currentB[i] * 255).round()).clamp(0, 255).toInt(),
      );
      canvas.drawRect(Rect.fromLTWH(left, top, s, s), _pixelPaint);
    }
  }

  double _shapeBrightness(double b) {
    // Keep crisp but with a little punch.
    if (b >= 0.99) return 1.0;
    return (0.15 + b * 0.85).clamp(0.0, 1.0);
  }

  void _drawCenteredPixelText(Canvas canvas, LedGrid grid, String text,
      {required int row, double brightness = 0.8}) {
    final w = PixelFont.textWidth(text);
    final x = ((grid.cols - w) / 2).round();
    final pixels = PixelFont.render(text, x, row, brightness: brightness);
    final paint = Paint()..isAntiAlias = false;
    for (final p in pixels) {
      final col = p.dx;
      final r = p.dy;
      if (!grid.inBounds(col, r)) continue;
      final i = grid.index(col, r);
      final left = grid.cellLeft[i];
      final top = grid.cellTop[i];
      final s = grid.pixelSize;
      paint.color = DottoColors.primaryGreen.withValues(alpha: p.brightness);
      // glow
      _glowPaint.maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0);
      _glowPaint.color = DottoColors.primaryGreen.withValues(alpha: (p.brightness * 0.25).clamp(0.0,1.0));
      canvas.drawRect(Rect.fromLTWH(left - 1, top - 1, s + 2, s + 2), _glowPaint);
      canvas.drawRect(Rect.fromLTWH(left, top, s, s), paint);
    }
  }

  void _drawMuteIcon(Canvas canvas, Size size, LedGrid grid) {
    // Tiny speaker icon in top-right safe area. Draw as pixel-art squares.
    // We'll draw directly in canvas coords (small, fixed logical size).
    const padding = 16.0;
    const iconSize = 18.0;
    final x = size.width - padding - iconSize - 8;
    const y = padding + 8;
    final muted = controller.muted;

    final color = muted
        ? DottoColors.unlitLed.withValues(alpha: 0.9)
        : DottoColors.primaryGreen.withValues(alpha: 0.55);
    final paint = Paint()..color = color..isAntiAlias = false;

    // Pixel speaker: simple 5x5 pixel icon scaled
    const px = iconSize / 6;
    // speaker body
    void p(int cx, int cy) {
      canvas.drawRect(Rect.fromLTWH(x + cx * px, y + cy * px, px - 0.5, px - 0.5), paint);
    }
    // body
    p(0, 2); p(0, 3);
    p(1, 1); p(1, 2); p(1, 3); p(1, 4);
    p(2, 0); p(2, 1); p(2, 2); p(2, 3); p(2, 4); p(2, 5);

    if (!muted) {
      // sound waves
      p(4, 2); p(4, 3);
      p(5, 1); p(5, 4);
    } else {
      // diagonal slash
      final slash = Paint()
        ..color = DottoColors.angryRed.withValues(alpha: 0.7)
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke
        ..isAntiAlias = false;
      canvas.drawLine(Offset(x + iconSize, y - 2), Offset(x - 2, y + iconSize + 2), slash);
    }
  }

  @override
  bool shouldRepaint(covariant DottoPainter oldDelegate) => false;
}

class PortraitGatePainter extends CustomPainter {
  PortraitGatePainter({required this.animation}) : super(repaint: animation);
  final Animation<double> animation;

  final Paint _bg = Paint();
  final Paint _px = Paint()..isAntiAlias = false;
  final Paint _glow = Paint()..isAntiAlias = true;

  @override
  void paint(Canvas canvas, Size size) {
    _bg.color = DottoColors.navy;
    canvas.drawRect(Offset.zero & size, _bg);

    // background dots
    final dotPaint = Paint()..color = DottoColors.unlitLed..isAntiAlias = false;
    const spacing = 14.0;
    for (double y = 0; y < size.height; y += spacing) {
      for (double x = 0; x < size.width; x += spacing) {
        canvas.drawRect(Rect.fromLTWH(x, y, 2, 2), dotPaint);
      }
    }

    // Animated phone icon in center
    final center = Offset(size.width / 2, size.height / 2 - 30);
    final angle = math.sin(animation.value * math.pi * 2) * 0.35;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);

    // Phone outline (pixel-art style rectangles)
    const phoneW = 56.0;
    const phoneH = 96.0;
    final r = Rect.fromCenter(center: Offset.zero, width: phoneW, height: phoneH);
    final outline = Paint()
      ..color = DottoColors.primaryGreen.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawRect(r, outline);
    // screen
    final screen = Paint()..color = DottoColors.primaryGreen.withValues(alpha: 0.12);
    canvas.drawRect(r.deflate(6), screen);
    // home notch
    canvas.drawRect(Rect.fromCenter(center: const Offset(0, phoneH / 2 - 10), width: 14, height: 3),
        Paint()..color = const Color(0x994EF08A));

    // arrow indicating rotation
    final arrow = Paint()..color = DottoColors.accentMagenta.withValues(alpha: 0.8)..style = PaintingStyle.stroke..strokeWidth = 2.5;
    canvas.drawArc(Rect.fromCenter(center: Offset.zero, width: phoneW + 40, height: phoneH + 40),
        -math.pi * 0.8, math.pi * 1.1, false, arrow);

    canvas.restore();

    // Text
    _drawPixelText(canvas, size, 'ROTATE YOUR PHONE', Offset(size.width / 2, size.height / 2 + 70));
  }

  void _drawPixelText(Canvas canvas, Size size, String text, Offset center) {
    final w = PixelFont.textWidth(text, spacing: 1);
    const scale = 3.0;
    final totalW = w * scale;
    final startX = center.dx - totalW / 2;
    final startY = center.dy;
    final pixels = PixelFont.render(text, 0, 0, brightness: 0.9);
    for (final p in pixels) {
      final rect = Rect.fromLTWH(startX + p.dx * scale, startY + p.dy * scale, scale - 0.5, scale - 0.5);
      _glow.color = DottoColors.primaryGreen.withValues(alpha: 0.18);
      _glow.maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
      canvas.drawRect(rect.inflate(1.5), _glow);
      _px.color = DottoColors.primaryGreen.withValues(alpha: 0.9);
      _px.maskFilter = null;
      canvas.drawRect(rect, _px);
    }
  }

  @override
  bool shouldRepaint(covariant PortraitGatePainter oldDelegate) => false;
}
