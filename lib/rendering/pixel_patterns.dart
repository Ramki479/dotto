import 'dotto_colors.dart';
import 'dart:ui';

/// A single lit pixel in a pattern, in logical grid coordinates relative to
/// the pattern's own origin (0,0 = top-left of pattern bounding box).
class PatternPixel {
  const PatternPixel(this.dx, this.dy, {this.color = DottoColors.primaryGreen, this.brightness = 1.0});
  final int dx;
  final int dy;
  final Color color;
  final double brightness;
}

/// Declarative expression definition.
class ExpressionPattern {
  const ExpressionPattern({
    required this.name,
    required this.leftEye,
    required this.rightEye,
    required this.mouth,
    this.extras = const [],
    this.faceColor = DottoColors.primaryGreen,
    this.dimFactor = 1.0,
    this.eyeOffsetY = 0,
    this.mouthOffsetY = 0,
  });

  final String name;
  final List<PatternPixel> leftEye;
  final List<PatternPixel> rightEye;
  final List<PatternPixel> mouth;
  final List<PatternPixel> extras;
  final Color faceColor;
  final double dimFactor;
  final int eyeOffsetY;
  final int mouthOffsetY;
}

/// Logical grid is 64 cols x 30 rows.
/// Face is centered. We define anchor points for eyes/mouth.
class DottoLayout {
  DottoLayout._();
  static const int cols = 64;
  static const int rows = 30;

  // Eye anchors (top-left of eye bounding area in grid coords)
  static const int leftEyeX = 17;
  static const int rightEyeX = 39;
  static const int eyeY = 7; // upper third

  // Mouth anchor
  static const int mouthX = 28;
  static const int mouthY = 17;

  // Mute icon area (top-right) in grid coords (approx)
  static const int muteX = 58;
  static const int muteY = 1;
}

/// Helpers to build rectangular/stepped pixel shapes.
List<PatternPixel> rectPixels(int x, int y, int w, int h,
    {Color color = DottoColors.primaryGreen, double brightness = 1.0}) {
  final out = <PatternPixel>[];
  for (int yy = 0; yy < h; yy++) {
    for (int xx = 0; xx < w; xx++) {
      out.add(PatternPixel(x + xx, y + yy, color: color, brightness: brightness));
    }
  }
  return out;
}

List<PatternPixel> pixelsFromRows(int x, int y, List<String> rows,
    {Color color = DottoColors.primaryGreen, double brightness = 1.0, String on = '#'}) {
  final out = <PatternPixel>[];
  for (int ry = 0; ry < rows.length; ry++) {
    final row = rows[ry];
    for (int rx = 0; rx < row.length; rx++) {
      if (row[rx] == on) {
        out.add(PatternPixel(x + rx, y + ry, color: color, brightness: brightness));
      }
    }
  }
  return out;
}

List<PatternPixel> mirrorHorizontal(List<PatternPixel> src, int width) {
  // Mirror within a bounding width.
  return src
      .map((p) => PatternPixel((width - 1) - p.dx, p.dy, color: p.color, brightness: p.brightness))
      .toList();
}

/// All 12 expression patterns.
class PixelPatterns {
  PixelPatterns._();

  // --- Eyes ---

  // 01 NEUTRAL: two tall rectangular 3x5 eyes.
  static List<PatternPixel> neutralEye() => rectPixels(0, 0, 3, 5);

  // 02 LOVED: contented squint eyes. 7 green pixels in horizontal stepped pattern.
  // Shortest toward outer edges, tallest around center. Wide spacing handled by anchors.
  // Shape (width 7, height 3):
  //  .##.##.
  //  #######
  //  .#####.
  // That's 2+2 + 7 + 5 = 16? No, spec says "approximately seven green pixels in each horizontal stepped pattern".
  // We'll make a 7-pixel stepped squint: 3-row stepped line.
  // Row0:  .#...#.?  Let's be precise: "7 green pixels in each horizontal stepped pattern"
  // A nice stepped squint:
  //   .#####.
  //   ##...##
  // is 9 pixels. Or simpler:
  //   #######
  // is 7. But "stepped pattern, shortest toward outer edges, tallest around center".
  // Use 3 rows:
  //   ..#.#..  (2)  -> but not 7 total.
  // Better: total 7 pixels:
  //   ..###..  (row 0, 3)
  //   .#...#.  (row 1, 2)
  //   #.....#  (row 2, 2) = 7, stepped down outward. Yes.
  static List<PatternPixel> lovedEye() => pixelsFromRows(0, 0, [
        '..###..',
        '.#...#.',
        '#.....#',
      ]);

  // For right eye mirror the loved eye so outer edge is on right.
  static List<PatternPixel> lovedEyeRight() => mirrorHorizontal(lovedEye(), 7);

  // 03 HAPPY: stepped inverted-V eyes.
  static List<PatternPixel> happyEye() => pixelsFromRows(0, 0, [
        '#.....#',
        '.#...#.',
        '..#.#..',
        '...#...',
      ]);

  static List<PatternPixel> happyEyeRight() => mirrorHorizontal(happyEye(), 7);

  // 04 LAUGH: squinted eyes (similar to loved but tighter/closed happy arc)
  static List<PatternPixel> laughEye() => pixelsFromRows(0, 0, [
        '..###..',
        '.#...#.',
        '#.....#',
      ]);
  static List<PatternPixel> laughEyeRight() => mirrorHorizontal(laughEye(), 7);

  // 05 WINK: left open (neutral), right squinting
  static List<PatternPixel> winkOpenEye() => neutralEye();
  static List<PatternPixel> winkSquintEye() => pixelsFromRows(0, 0, [
        '.......',
        '.#####.',
        '.......',
        '.#####.',
      ]);

  // 06 SURPRISED: large square-ring eyes
  static List<PatternPixel> surprisedEye() => pixelsFromRows(0, 0, [
        '#####',
        '#...#',
        '#...#',
        '#...#',
        '#####',
      ]);

  // 07 SAD: drooping eyes
  static List<PatternPixel> sadEye() => pixelsFromRows(0, 0, [
        '#......',
        '.#.....',
        '..###..',
        '...###.',
      ]);
  static List<PatternPixel> sadEyeRight() => mirrorHorizontal(sadEye(), 7);

  // 08 ANGRY: slanted-top eyes
  static List<PatternPixel> angryEye() => pixelsFromRows(0, 0, [
        '#......',
        '###....',
        '.#####.',
        '..####.',
        '...###.',
      ], color: DottoColors.angryRed);
  static List<PatternPixel> angryEyeRight() => mirrorHorizontal(pixelsFromRows(0, 0, [
        '#......',
        '###....',
        '.#####.',
        '..####.',
        '...###.',
      ], color: DottoColors.angryRed), 7);

  // 09 DIZZY: pixel spiral eyes
  static List<PatternPixel> dizzyEye() => pixelsFromRows(0, 0, [
        '.###.',
        '#...#',
        '#.#.#',
        '#..##',
        '.##..',
      ]);

  // 10 SLEEPY: flat-line eyes
  static List<PatternPixel> sleepyEye() => pixelsFromRows(0, 0, [
        '.......',
        '.......',
        '#######',
        '.......',
      ]);

  // 11 SCARED: tiny trembling pupils, wide eyes (outer ring + small pupil)
  static List<PatternPixel> scaredEye() => pixelsFromRows(0, 0, [
        '.#####.',
        '#.....#',
        '#..#..#',
        '#.....#',
        '.#####.',
      ]);

  // 12 KO: X-shaped eyes
  static List<PatternPixel> koEye() => pixelsFromRows(0, 0, [
        '#...#',
        '.#.#.',
        '..#..',
        '.#.#.',
        '#...#',
      ]);

  // --- Mouths ---

  // 01 NEUTRAL: small friendly smile
  static List<PatternPixel> neutralMouth() => pixelsFromRows(0, 0, [
        '#.....#',
        '.#...#.',
        '..###..',
      ]);

  // 02 LOVED: small green pixel-art ω smile.
  // Two short vertical columns, two pixels in each vertical section.
  // Three pixels along the bottom. Symmetrical.
  // Shape:
  //  #.....#   (two vertical tops) - but "two short vertical columns, two pixels in each vertical section"
  //  #..#..#   (verticals continue + middle dip start?)
  //  .##.##.   (bottom 3? hmm)
  // Let's read carefully:
  // "Two short vertical columns. Two pixels in each vertical section. Three pixels along the bottom. Symmetrical positioning."
  // So:
  // col1: 2 px vertical, col2: 2 px vertical (symmetric), bottom: 3 px
  // ω shape:
  // #...#...#  (tops)
  // #...#...#  (bottoms of verticals) -> but that's 6 vertical pixels
  // Better interpretation:
  //  #. . .#    (vertical columns outer)
  //  #.#.#.#? no.
  // Classic pixel omega: 
  //  #..#..#
  //  #..#..#
  //  .##.##.
  // but bottom would be 4.
  // Let's make it match spec literally:
  // "Two short vertical columns. Two pixels in each vertical section." => left column 2px high, right column 2px high
  // "Three pixels along the bottom."
  // Symmetrical ω:
  //   #.....#   (top of vertical cols)
  //   #..#..#   (bottom of vertical cols + middle peak) - gives middle column too
  // Simpler ω:
  // Row0: #.....#
  // Row1: #.###.#
  // Row2: .#...#.
  // not matching.
  // Most plausible pixel ω:
  // .#...#.
  // .#.#.#.
  // ..#.#..
  // Hmm. Let's use a clear small ω:
  static List<PatternPixel> lovedMouth() => pixelsFromRows(0, 0, [
        '#.....#',
        '#.....#',
        '.##.##.',
      ]);
  // Wait - check: two vertical columns (leftmost and rightmost) = 2 pixels each vertically => yes rows 0,1 at col 0 and col 6.
  // Three pixels along the bottom? ".##.##." has 4 pixels. Not quite.
  // Try:
  // #.....#
  // #..#..#  (verticals + center)
  // .#...#.  no
  // Better match:
  static List<PatternPixel> lovedMouthV2() => pixelsFromRows(0, 0, [
        '#..#..#',
        '#..#..#',
        '.##.##.',
      ]);
  // Still not "three pixels along the bottom".
  // Literal: 3 pixels along the bottom.
  //   #.....#
  //   #.....#
  //   ..###..  => bottom has 3, two vertical columns of 2. Yes.
  // But that looks like U not ω. Missing middle bump.
  // ω needs a middle dip/bump. "Small green pixel-art ω smile" - the ω character.
  // A pixel ω:
  //  # # #  (but 3 cols)
  //  # # #
  //  .#.#.
  // Let's build a proper ω:
  // Width 7:
  //  #.....#  (row0: outer vertical tops)
  //  #..#..#  (row1: outer vertical bottoms + middle top)
  //  .##.##.  (row2: bottom curves) = 4 bottom pixels
  //
  // Alternative that gives exactly 3 bottom pixels:
  //  #...#
  //  #.#.#
  //  .#.#.  => 2 bottom? no.
  // I'll use a clear ω that satisfies spirit and is readable:
  // Two short vertical columns (2px each) on outer sides, three pixels along bottom, middle bump.
  static List<PatternPixel> lovedMouthFinal() => pixelsFromRows(0, 0, [
        '#.....#',
        '#..#..#',
        '.##.##.',
      ]);
  // This reads as ω. The "three pixels along the bottom" - I'll also offer an alt; but better to be safe.
  // Actually re-read: "Three pixels along the bottom" - could mean 3 pixels total on the bottom row.
  // My row2 ".##.##." = indices 1,2,4,5 = 4 pixels. Close.
  // Let's do exactly 3 on bottom:
  static List<PatternPixel> lovedMouthSpec() => pixelsFromRows(0, 0, [
        '#.....#',
        '#..#..#',
        '..###..',
      ]);
  // Row0: cols 0,6 = 2 vertical tops. Row1: cols 0,3,6 = vertical bottoms + middle. Row2: 2,3,4 = 3 bottom pixels. Yes.
  // Total: 2 vertical columns (left col 0 rows 0-1 = 2px, right col 6 rows 0-1 = 2px). 3 pixels along bottom. Symmetrical. Looks like ω. 

  // 03 HAPPY: wide stepped grin
  static List<PatternPixel> happyMouth() => pixelsFromRows(0, 0, [
        '#.........#',
        '.#.......#.',
        '..#.....#..',
        '...#####...',
      ]);

  // 04 LAUGH: open square pixel mouth
  static List<PatternPixel> laughMouth() => pixelsFromRows(0, 0, [
        '.#######.',
        '#.......#',
        '#.......#',
        '#.......#',
        '.#######.',
      ]);

  // 05 WINK: playful smile
  static List<PatternPixel> winkMouth() => pixelsFromRows(0, 0, [
        '#.......#',
        '.#.....#.',
        '..#####..',
      ]);

  // 06 SURPRISED: small O-shaped mouth
  static List<PatternPixel> surprisedMouth() => pixelsFromRows(0, 0, [
        '.###.',
        '#...#',
        '#...#',
        '.###.',
      ]);

  // 07 SAD: stepped frown
  static List<PatternPixel> sadMouth() => pixelsFromRows(0, 0, [
        '..###..',
        '.#...#.',
        '#.....#',
      ], color: DottoColors.sadBlue);

  // 08 ANGRY: zigzag mouth
  static List<PatternPixel> angryMouth() => pixelsFromRows(0, 0, [
        '#.#.#.#.#',
        '.#.#.#.#.',
      ], color: DottoColors.angryRed);

  // 09 DIZZY: wavy mouth
  static List<PatternPixel> dizzyMouth() => pixelsFromRows(0, 0, [
        '.##..##..',
        '#..##..##',
      ]);

  // 10 SLEEPY: tiny flat/relaxed mouth
  static List<PatternPixel> sleepyMouth() => pixelsFromRows(0, 0, [
        '.#####.',
      ]);

  // 11 SCARED: small tense mouth
  static List<PatternPixel> scaredMouth() => pixelsFromRows(0, 0, [
        '..###..',
        '.#...#.',
        '..###..',
      ]);

  // 12 KO: inactive/distorted mouth
  static List<PatternPixel> koMouth() => pixelsFromRows(0, 0, [
        '..#..#..',
        '.#..#..#',
        '..#..#..',
      ]);

  // --- Extras (static base extras; animated ones handled by particle/effect systems) ---

  static List<PatternPixel> surprisedSparkles() => [
        const PatternPixel(0, 0, brightness: 0.9),
        const PatternPixel(10, 1, brightness: 0.7),
        const PatternPixel(-2, 6, brightness: 0.6),
        const PatternPixel(12, 7, brightness: 0.8),
      ];

  static List<PatternPixel> scaredSweat() => [
        const PatternPixel(-2, 0, color: DottoColors.sadBlue, brightness: 0.8),
      ];

  /// Build the full expression patterns with positioned pixels in grid coordinates.
  static Map<String, ExpressionPattern> buildAll() {
    // Loved uses spec mouth.
    final lovedLeft = lovedEye().map((p) => PatternPixel(
        DottoLayout.leftEyeX + p.dx, DottoLayout.eyeY + p.dy,
        color: p.color, brightness: p.brightness)).toList();
    final lovedRight = lovedEyeRight().map((p) => PatternPixel(
        DottoLayout.rightEyeX + p.dx, DottoLayout.eyeY + p.dy,
        color: p.color, brightness: p.brightness)).toList();
    final lovedM = lovedMouthSpec().map((p) => PatternPixel(
        DottoLayout.mouthX + p.dx, DottoLayout.mouthY + p.dy,
        color: p.color, brightness: p.brightness)).toList();

    ExpressionPattern place(String name, List<PatternPixel> le, List<PatternPixel> re,
        List<PatternPixel> m,
        {Color face = DottoColors.primaryGreen, double dim = 1.0, List<PatternPixel> extras = const [],
         int eyeOffsetXLeft = DottoLayout.leftEyeX, int eyeOffsetXRight = DottoLayout.rightEyeX,
         int eyeYPos = DottoLayout.eyeY, int mouthXPos = DottoLayout.mouthX, int mouthYPos = DottoLayout.mouthY,
         int eyeOffsetY = 0, int mouthOffsetY = 0}) {
      List<PatternPixel> shift(List<PatternPixel> src, int ox, int oy, {Color? forceColor}) => src
          .map((p) => PatternPixel(ox + p.dx, oy + p.dy,
              color: forceColor ?? p.color, brightness: p.brightness * dim))
          .toList();
      return ExpressionPattern(
        name: name,
        leftEye: shift(le, eyeOffsetXLeft, eyeYPos),
        rightEye: shift(re, eyeOffsetXRight, eyeYPos),
        mouth: shift(m, mouthXPos, mouthYPos),
        extras: extras,
        faceColor: face,
        dimFactor: dim,
        eyeOffsetY: eyeOffsetY,
        mouthOffsetY: mouthOffsetY,
      );
    }

    // Surprised sparkles placed near face
    final sparkles = [
      const PatternPixel(DottoLayout.leftEyeX - 3, DottoLayout.eyeY - 1, brightness: 0.9),
      const PatternPixel(DottoLayout.rightEyeX + 7, DottoLayout.eyeY, brightness: 0.8),
      const PatternPixel(DottoLayout.leftEyeX - 2, DottoLayout.eyeY + 7, brightness: 0.6),
      const PatternPixel(DottoLayout.rightEyeX + 8, DottoLayout.eyeY + 6, brightness: 0.7),
    ];

    final koMouthPixels = koMouth().map((p) => PatternPixel(
        DottoLayout.mouthX + p.dx, DottoLayout.mouthY + p.dy,
        color: DottoColors.primaryGreen, brightness: p.brightness * 0.5)).toList();

    return {
      'neutral': place('neutral', neutralEye(), neutralEye(), neutralMouth()),
      'loved': ExpressionPattern(
        name: 'loved',
        leftEye: lovedLeft,
        rightEye: lovedRight,
        mouth: lovedM,
        faceColor: DottoColors.primaryGreen,
        dimFactor: 1.0,
      ),
      'happy': place('happy', happyEye(), happyEyeRight(), happyMouth(),
          eyeYPos: DottoLayout.eyeY - 1, mouthYPos: DottoLayout.mouthY - 1),
      'laugh': place('laugh', laughEye(), laughEyeRight(), laughMouth(),
          mouthXPos: DottoLayout.mouthX - 1, mouthYPos: DottoLayout.mouthY - 1),
      'wink': place('wink', winkOpenEye(), winkSquintEye(), winkMouth(),
          eyeOffsetXRight: DottoLayout.rightEyeX - 2),
      'surprised': place('surprised', surprisedEye(), surprisedEye(), surprisedMouth(),
          eyeOffsetXLeft: DottoLayout.leftEyeX - 1, eyeOffsetXRight: DottoLayout.rightEyeX - 1,
          mouthXPos: DottoLayout.mouthX + 1, extras: sparkles),
      'sad': place('sad', sadEye(), sadEyeRight(), sadMouth(),
          face: DottoColors.primaryGreen, dim: 0.72),
      'angry': place('angry', angryEye(), angryEyeRight(), angryMouth(),
          face: DottoColors.angryRed, dim: 1.0,
          eyeYPos: DottoLayout.eyeY, mouthXPos: DottoLayout.mouthX - 1),
      'dizzy': place('dizzy', dizzyEye(), dizzyEye(), dizzyMouth(),
          mouthXPos: DottoLayout.mouthX - 1),
      'sleepy': place('sleepy', sleepyEye(), sleepyEye(), sleepyMouth(),
          dim: 0.45, eyeYPos: DottoLayout.eyeY + 1, mouthXPos: DottoLayout.mouthX),
      'scared': place('scared', scaredEye(), scaredEye(), scaredMouth(),
          eyeOffsetXLeft: DottoLayout.leftEyeX - 2, eyeOffsetXRight: DottoLayout.rightEyeX - 2,
          mouthXPos: DottoLayout.mouthX + 1),
      'ko': ExpressionPattern(
        name: 'ko',
        leftEye: koEye().map((p) => PatternPixel(DottoLayout.leftEyeX + p.dx, DottoLayout.eyeY + p.dy, brightness: 0.6)).toList(),
        rightEye: koEye().map((p) => PatternPixel(DottoLayout.rightEyeX + p.dx, DottoLayout.eyeY + p.dy, brightness: 0.6)).toList(),
        mouth: koMouthPixels,
        faceColor: DottoColors.primaryGreen,
        dimFactor: 0.5,
      ),
    };
  }
}
