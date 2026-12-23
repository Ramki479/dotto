import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dotto/rendering/pixel_patterns.dart';
import 'package:dotto/rendering/dotto_colors.dart';

void main() {
  testWidgets('App shell constants and patterns are usable in widget context', (tester) async {
    // Smoke test that avoids platform plugins (sensors/audio/wakelock).
    final patterns = PixelPatterns.buildAll();
    await tester.pumpWidget(WidgetsApp(
      color: DottoColors.navy,
      builder: (context, _) => ColoredBox(
        color: DottoColors.navy,
        child: Text('${patterns.length}', textDirection: TextDirection.ltr),
      ),
    ));
    expect(find.text('12'), findsOneWidget);
  });
}
