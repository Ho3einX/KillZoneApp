import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/session.dart';
import '../../core/config/app_config.dart';
import '../../core/format/persian.dart';
import '../../core/network/api_exception.dart';
import '../../data/models/misc.dart';
import '../../data/models/user.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/states.dart';
import '../home/brand_bar.dart';
import '../update/update_controller.dart';
import '../../ui/icons.dart';

final sessionsProvider = FutureProvider.autoDispose<SessionList>(
  (ref) => ref.watch(profileRepositoryProvider).sessions(),
);

final restrictionsProvider = FutureProvider.autoDispose<List<Restriction>>(
  (ref) => ref.watch(profileRepositoryProvider).restrictions(),
);

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final Set<String> _revoking = {};
  bool _revokingOthers = false;
  bool _loggingOut = false;

  Future<void> _refresh() async {
    ref.invalidate(sessionsProvider);
    ref.invalidate(restrictionsProvider);
    await Future.wait([
      ref.read(sessionsProvider.future).then((_) {}, onError: (_) {}),
      ref.read(restrictionsProvider.future).then((_) {}, onError: (_) {}),
    ]);
  }

  Future<void> _revoke(DeviceSession session) async {
    if (_revoking.contains(session.id)) return;
    final ok = await confirmAction(
      context,
      title: 'خروج از دستگاه',
      message: 'نشست «${session.title}» پایان می‌یابد و آن دستگاه باید دوباره وارد شود.',
      confirmLabel: 'خروج',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _revoking.add(session.id));
    try {
      final message = await ref.read(profileRepositoryProvider).revokeSession(session.id);
      ref.invalidate(sessionsProvider);
      if (mounted) context.showSuccess(message);
    } on ApiException catch (e) {
      if (mounted) context.showError(e);
    } finally {
      if (mounted) setState(() => _revoking.remove(session.id));
    }
  }

  Future<void> _revokeOthers() async {
    if (_revokingOthers) return;
    final ok = await confirmAction(
      context,
      title: 'پایان نشست‌های دیگر',
      message: 'همهٔ دستگاه‌ها به‌جز همین دستگاه از حساب شما خارج می‌شوند.',
      confirmLabel: 'پایان نشست‌ها',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _revokingOthers = true);
    try {
      final message = await ref.read(profileRepositoryProvider).revokeOtherSessions();
      ref.invalidate(sessionsProvider);
      if (mounted) context.showSuccess(message);
    } on ApiException catch (e) {
      if (mounted) context.showError(e);
    } finally {
      if (mounted) setState(() => _revokingOthers = false);
    }
  }

  Future<void> _checkForUpdate() async {
    final controller = ref.read(updateControllerProvider.notifier);
    await controller.checkForUpdate(manual: true);
    if (!mounted) return;
    final s = ref.read(updateControllerProvider);
    if (s.phase == UpdatePhase.upToDate) context.showSuccess('شما آخرین نسخه را دارید.');
    if (s.phase == UpdatePhase.failed && s.error != null) context.showError(s.error!);
    if (s.phase == UpdatePhase.idle) context.showError('به‌روزرسانی درون‌برنامه‌ای فقط در اندروید در دسترس است.');
  }

  Future<void> _logout() async {
    if (_loggingOut) return;
    final ok = await confirmAction(
      context,
      title: 'خروج از حساب',
      message: 'از حساب کاربری خود در این دستگاه خارج می‌شوید.',
      confirmLabel: 'خروج',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _loggingOut = true);
    await ref.read(sessionProvider.notifier).logout();
  }

  Future<void> _logoutAll() async {
    if (_loggingOut) return;
    final ok = await confirmAction(
      context,
      title: 'خروج از همهٔ دستگاه‌ها',
      message: 'همهٔ نشست‌های شما، از جمله همین دستگاه، پایان می‌یابد.',
      confirmLabel: 'خروج از همه',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _loggingOut = true);
    try {
      final message = await ref.read(authRepositoryProvider).logoutAll();
      ref.read(sessionProvider.notifier).signedOutEverywhere(message);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _loggingOut = false);
      context.showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final update = ref.watch(updateControllerProvider);
    final sessions = ref.watch(sessionsProvider);
    final restrictions = ref.watch(restrictionsProvider);
    final host = Uri.tryParse(AppConfig.normalizedBaseUrl)?.host ?? '';
    return KzScaffold(
      body: Column(
        children: [
          const KzHeader(title: 'تنظیمات'),
          Expanded(
            child: KzRefresh(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                children: [
                  const SectionTitle('دستگاه‌ها و نشست‌های فعال', padding: EdgeInsets.fromLTRB(0, 8, 0, 10)),
                  switch (sessions) {
                    AsyncData(:final value) => _SessionsSection(
                      list: value,
                      revoking: _revoking,
                      revokingOthers: _revokingOthers,
                      onRevoke: _revoke,
                      onRevokeOthers: _revokeOthers,
                    ),
                    AsyncError(:final error) => ErrorView(
                      error: error,
                      onRetry: () => ref.invalidate(sessionsProvider),
                    ),
                    _ => const LoadingView(padding: EdgeInsets.all(24)),
                  },
                  const SectionTitle('محدودیت‌های حساب', padding: EdgeInsets.fromLTRB(0, 20, 0, 10)),
                  switch (restrictions) {
                    AsyncData(:final value) => _RestrictionsSection(items: value),
                    AsyncError(:final error) => ErrorView(
                      error: error,
                      onRetry: () => ref.invalidate(restrictionsProvider),
                    ),
                    _ => const LoadingView(padding: EdgeInsets.all(24)),
                  },
                  const SizedBox(height: 20),
                  MenuGroup(
                    items: [
                      MenuItem(icon: KzIcons.shield, label: 'حریم خصوصی', onTap: () => context.push('/privacy')),
                      MenuItem(icon: KzIcons.lifeBuoy, label: 'پشتیبانی', onTap: () => context.push('/support')),
                      MenuItem(
                        icon: KzIcons.refreshCw,
                        label: 'بررسی به‌روزرسانی',
                        badge: update.updateAvailable ? 1 : 0,
                        trailing: switch (update.phase) {
                          UpdatePhase.checking => 'در حال بررسی…',
                          UpdatePhase.upToDate => 'به‌روز است',
                          _ when update.updateAvailable => 'نسخهٔ ${Fa.digits(update.latest!.versionName)}',
                          _ => null,
                        },
                        onTap: update.busy ? null : _checkForUpdate,
                      ),
                      MenuItem(
                        icon: KzIcons.circleQuestionMark,
                        label: 'دربارهٔ KILLZONE',
                        trailing: Fa.digits(update.installed?.versionName ?? AppConfig.appVersion),
                        onTap: null,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  KzButton(
                    label: 'خروج از حساب',
                    variant: KzButtonVariant.glass,
                    loading: _loggingOut,
                    onPressed: _logout,
                  ),
                  const SizedBox(height: 14),
                  KzButton(
                    label: 'خروج از همهٔ دستگاه‌ها',
                    variant: KzButtonVariant.danger,
                    onPressed: _loggingOut ? null : _logoutAll,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    host.isEmpty ? 'KILLZONE ${AppConfig.appVersion}' : 'KILLZONE ${AppConfig.appVersion} | $host',
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.ltr,
                    style: KzText.caption,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionsSection extends StatelessWidget {
  const _SessionsSection({
    required this.list,
    required this.revoking,
    required this.revokingOthers,
    required this.onRevoke,
    required this.onRevokeOthers,
  });

  final SessionList list;
  final Set<String> revoking;
  final bool revokingOthers;
  final ValueChanged<DeviceSession> onRevoke;
  final VoidCallback onRevokeOthers;

  @override
  Widget build(BuildContext context) {
    final sorted = [...list.items]..sort((a, b) => a.current == b.current ? 0 : (a.current ? -1 : 1));
    final others = sorted.where((s) => !s.current).length;
    final allowedAt = list.canRevokeOthersAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final session in sorted)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _SessionTile(
              session: session,
              canRevoke: list.canRevokeOthers,
              busy: revoking.contains(session.id),
              onRevoke: () => onRevoke(session),
            ),
          ),
        if (others > 0 && !list.canRevokeOthers && allowedAt != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              'پایان دادن به نشست‌های دیگر از ${Fa.dateTime(allowedAt)} امکان‌پذیر است.',
              style: KzText.small,
            ),
          ),
        if (others > 1)
          KzButton(
            label: 'پایان همهٔ نشست‌های دیگر',
            variant: KzButtonVariant.glass,
            size: KzButtonSize.small,
            loading: revokingOthers,
            onPressed: list.canRevokeOthers ? onRevokeOthers : null,
          ),
      ],
    );
  }
}

class _SessionTile extends StatelessWidget {
  const _SessionTile({required this.session, required this.canRevoke, required this.busy, required this.onRevoke});

  final DeviceSession session;
  final bool canRevoke;
  final bool busy;
  final VoidCallback onRevoke;

  @override
  Widget build(BuildContext context) {
    final subtitle = session.current
        ? 'همین دستگاه'
        : 'آخرین فعالیت: ${Fa.relative(session.lastActiveAt ?? session.loginAt)}';
    return GlassCard(
      borderColor: session.current ? const Color(0x8016B46B) : null,
      tint: session.current ? GlassTint.green : GlassTint.none,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        children: [
          const Icon(KzIcons.tabletSmartphone, size: 20, color: KzColors.blueSky),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(session.title, style: KzText.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(subtitle, style: KzText.small.copyWith(color: session.current ? KzColors.greenLight : null)),
              ],
            ),
          ),
          if (!session.current)
            KzButton(
              label: 'خروج',
              variant: KzButtonVariant.glass,
              size: KzButtonSize.small,
              expand: false,
              loading: busy,
              onPressed: canRevoke ? onRevoke : null,
            ),
        ],
      ),
    );
  }
}

class _RestrictionsSection extends StatelessWidget {
  const _RestrictionsSection({required this.items});

  final List<Restriction> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return GlassCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          children: [
            const Icon(KzIcons.circleCheck, size: 20, color: KzColors.greenLight),
            const SizedBox(width: 12),
            Expanded(child: Text('محدودیت فعالی برای حساب شما ثبت نشده است.', style: KzText.body)),
          ],
        ),
      );
    }
    return Column(
      children: [
        for (final r in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: GlassCard(
              tint: GlassTint.red,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(KzIcons.ban, size: 20, color: KzColors.redLight),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r.typeLabel, style: KzText.bodyStrong),
                        if (r.reason != null && r.reason!.isNotEmpty) Text(r.reason!, style: KzText.small),
                        Text(
                          r.endsAt == null ? 'بدون تاریخ پایان' : 'تا ${Fa.dateTime(r.endsAt)}',
                          style: KzText.caption,
                        ),
                      ],
                    ),
                  ),
                  Text(r.statusLabel, style: KzText.caption.copyWith(color: KzColors.redLight)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
