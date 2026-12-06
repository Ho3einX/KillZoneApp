import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/session.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/states.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(sessionProvider.notifier).bootstrap());
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final status = session.status;
    return KzScaffold(
      body: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.2),
                  radius: 0.8,
                  colors: [Color(0x660E58FA), Color(0x000E58FA)],
                ),
              ),
            ),
          ),
          Column(
            children: [
              const Spacer(flex: 3),
              const Icon(FLucideIcons.crosshair, size: 64, color: KzColors.blueSky),
              const SizedBox(height: 24),
              Text(
                'KILLZONE',
                textDirection: TextDirection.ltr,
                style: KzText.display.copyWith(fontSize: 32, letterSpacing: 6),
              ),
              const SizedBox(height: 10),
              Text('مسابقات حرفه‌ای کالاف دیوتی موبایل', style: KzText.label),
              const Spacer(flex: 2),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 40),
                child: switch (status) {
                  SessionStatus.offline => ErrorView(
                    error: session.error ?? 'error',
                    onRetry: () => ref.read(sessionProvider.notifier).bootstrap(),
                  ),
                  SessionStatus.maintenance => Column(
                    children: [
                      const MessageView(
                        icon: FLucideIcons.serverCrash,
                        title: 'در حال به‌روزرسانی',
                        message: 'سامانه در حال به‌روزرسانی است. لطفاً بعداً مراجعه کنید.',
                      ),
                      KzButton(
                        label: 'بررسی دوباره',
                        variant: KzButtonVariant.glass,
                        onPressed: () => ref.read(sessionProvider.notifier).bootstrap(),
                      ),
                    ],
                  ),
                  SessionStatus.misconfigured => MessageView(
                    icon: FLucideIcons.circleAlert,
                    iconColor: KzColors.redLight,
                    title: 'پیکربندی ناقص',
                    message: session.notice,
                  ),
                  _ => const _BootProgress(),
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BootProgress extends StatelessWidget {
  const _BootProgress();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'در حال بارگذاری',
      child: SizedBox(
        width: 120,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: const LinearProgressIndicator(
            minHeight: 4,
            color: KzColors.blue,
            backgroundColor: Color(0x26FFFFFF),
          ),
        ),
      ),
    );
  }
}
