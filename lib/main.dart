import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/network/certificate_pinning.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final pinning = PinningConfig.fromEnvironment();
  // Pin every dart:io HttpClient (network images too), not only the API client.
  if (pinning.isActive) HttpOverrides.global = PinningHttpOverrides(pinning);
  LicenseRegistry.addLicense(() async* {
    final ofl = await rootBundle.loadString('assets/fonts/vazirmatn/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Vazirmatn'], ofl);
  });
  unawaited(SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]));
  runApp(ProviderScope(retry: (_, _) => null, child: const KillZoneApp()));
}
