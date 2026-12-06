import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final ofl = await rootBundle.loadString('assets/fonts/vazirmatn/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Vazirmatn'], ofl);
  });
  unawaited(SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]));
  runApp(ProviderScope(retry: (_, _) => null, child: const KillZoneApp()));
}
