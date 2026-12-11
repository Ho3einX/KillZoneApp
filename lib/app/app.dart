import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/theme.dart';
import '../features/update/update_gate.dart';
import 'deep_link_controller.dart';
import 'router.dart';

class KillZoneApp extends ConsumerWidget {
  const KillZoneApp({super.key});

  static final _foruiTheme = KzTheme.forui();
  static final _materialTheme = KzTheme.material();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    // Starts listening for deep links and keeps the listener alive.
    ref.listen(deepLinkControllerProvider, (_, _) {});
    return MaterialApp.router(
      title: 'KILLZONE',
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      locale: const Locale('fa', 'IR'),
      supportedLocales: const [Locale('fa', 'IR')],
      localizationsDelegates: FLocalizations.localizationsDelegates,
      theme: _materialTheme,
      themeMode: ThemeMode.dark,
      darkTheme: _materialTheme,
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: FTheme(
          data: _foruiTheme,
          child: FToaster(child: UpdateGate(child: child ?? const SizedBox.shrink())),
        ),
      ),
    );
  }
}
