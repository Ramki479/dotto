import 'package:flutter/widgets.dart';

import 'app/dotto_app.dart';

Future<void> main() async {
  await bootstrapDottoApp();
  runApp(const DottoApp());
}
