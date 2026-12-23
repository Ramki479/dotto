import 'pixel_patterns.dart';

/// Tiny 3x5 pixel font for boot/portrait messages.
/// Each glyph is a list of strings (rows) using '#' for lit pixels.
class PixelFont {
  PixelFont._();

  static const Map<String, List<String>> _glyphs = {
    'A': [
      '.#.',
      '#.#',
      '###',
      '#.#',
      '#.#',
    ],
    'B': [
      '##.',
      '#.#',
      '##.',
      '#.#',
      '##.',
    ],
    'C': [
      '.##',
      '#..',
      '#..',
      '#..',
      '.##',
    ],
    'D': [
      '##.',
      '#.#',
      '#.#',
      '#.#',
      '##.',
    ],
    'E': [
      '###',
      '#..',
      '##.',
      '#..',
      '###',
    ],
    'F': [
      '###',
      '#..',
      '##.',
      '#..',
      '#..',
    ],
    'G': [
      '.##',
      '#..',
      '#.#',
      '#.#',
      '.##',
    ],
    'H': [
      '#.#',
      '#.#',
      '###',
      '#.#',
      '#.#',
    ],
    'I': [
      '###',
      '.#.',
      '.#.',
      '.#.',
      '###',
    ],
    'K': [
      '#.#',
      '#.#',
      '##.',
      '#.#',
      '#.#',
    ],
    'L': [
      '#..',
      '#..',
      '#..',
      '#..',
      '###',
    ],
    'M': [
      '#.#',
      '###',
      '###',
      '#.#',
      '#.#',
    ],
    'N': [
      '#.#',
      '###',
      '###',
      '###',
      '#.#',
    ],
    'O': [
      '.#.',
      '#.#',
      '#.#',
      '#.#',
      '.#.',
    ],
    'P': [
      '##.',
      '#.#',
      '##.',
      '#..',
      '#..',
    ],
    'R': [
      '##.',
      '#.#',
      '##.',
      '#.#',
      '#.#',
    ],
    'S': [
      '.##',
      '#..',
      '.#.',
      '..#',
      '##.',
    ],
    'T': [
      '###',
      '.#.',
      '.#.',
      '.#.',
      '.#.',
    ],
    'U': [
      '#.#',
      '#.#',
      '#.#',
      '#.#',
      '.#.',
    ],
    'V': [
      '#.#',
      '#.#',
      '#.#',
      '#.#',
      '.#.',
    ],
    'W': [
      '#.#',
      '#.#',
      '###',
      '###',
      '#.#',
    ],
    'Y': [
      '#.#',
      '#.#',
      '.#.',
      '.#.',
      '.#.',
    ],
    ' ': [
      '...',
      '...',
      '...',
      '...',
      '...',
    ],
    '0': [
      '.#.',
      '#.#',
      '#.#',
      '#.#',
      '.#.',
    ],
    '1': [
      '.#.',
      '##.',
      '.#.',
      '.#.',
      '###',
    ],
    '2': [
      '##.',
      '..#',
      '.#.',
      '#..',
      '###',
    ],
    '3': [
      '##.',
      '..#',
      '.#.',
      '..#',
      '##.',
    ],
    '4': [
      '#.#',
      '#.#',
      '###',
      '..#',
      '..#',
    ],
    '5': [
      '###',
      '#..',
      '##.',
      '..#',
      '##.',
    ],
    '6': [
      '.##',
      '#..',
      '##.',
      '#.#',
      '.#.',
    ],
    '7': [
      '###',
      '..#',
      '.#.',
      '.#.',
      '.#.',
    ],
    '8': [
      '.#.',
      '#.#',
      '.#.',
      '#.#',
      '.#.',
    ],
    '9': [
      '.#.',
      '#.#',
      '.##',
      '..#',
      '##.',
    ],
  };

  /// Render text as pattern pixels at grid position (x,y).
  static List<PatternPixel> render(
    String text,
    int x,
    int y, {
    double brightness = 0.9,
    int spacing = 1,
  }) {
    final out = <PatternPixel>[];
    var cursorX = x;
    for (final ch in text.toUpperCase().split('')) {
      final glyph = _glyphs[ch] ?? _glyphs[' '];
      if (glyph == null) {
        cursorX += 3 + spacing;
        continue;
      }
      for (int ry = 0; ry < glyph.length; ry++) {
        final row = glyph[ry];
        for (int rx = 0; rx < row.length; rx++) {
          if (row[rx] == '#') {
            out.add(PatternPixel(cursorX + rx, y + ry, brightness: brightness));
          }
        }
      }
      cursorX += 3 + spacing;
    }
    return out;
  }

  static int textWidth(String text, {int spacing = 1}) {
    if (text.isEmpty) return 0;
    return text.length * 3 + (text.length - 1) * spacing;
  }
}
