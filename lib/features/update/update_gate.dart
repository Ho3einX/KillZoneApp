import 'dart:ui' show ImageFilter;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/persian.dart';
import '../../core/update/app_update_models.dart';
import '../../ui/icons.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/media.dart';
import 'update_controller.dart';

/// Wraps the whole app: checks for a new build at launch and whenever the app
/// returns to the foreground, and shows the update panel on top of every
/// screen. A mandatory update covers the app until it is installed; an
/// optional one can be postponed.
class UpdateGate extends ConsumerStatefulWidget {
  const UpdateGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends ConsumerState<UpdateGate> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() => ref.read(updateControllerProvider.notifier).checkForUpdate());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(updateControllerProvider.notifier).onResumed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final update = ref.watch(updateControllerProvider);
    final show = update.showPrompt;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (show && update.mandatory) const Positioned.fill(child: MandatoryUpdateScreen()),
        if (show && !update.mandatory) const Positioned.fill(child: _OptionalUpdateSheet()),
      ],
    );
  }
}

/// Full screen, no way past it but updating.
class MandatoryUpdateScreen extends StatelessWidget {
  const MandatoryUpdateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Material(
      key: const ValueKey('update-mandatory'),
      color: KzColors.background,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.6),
            radius: 0.9,
            colors: [Color(0x550E58FA), Color(0x000E58FA)],
          ),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, pad.top + 28, 20, pad.bottom + 20),
          child: const Column(
            children: [
              KzLogo(size: 84),
              SizedBox(height: 18),
              Expanded(child: UpdatePanelBody(expandNotes: true)),
            ],
          ),
        ),
      ),
    );
  }
}

class _OptionalUpdateSheet extends ConsumerWidget {
  const _OptionalUpdateSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pad = MediaQuery.paddingOf(context);
    final busy = ref.watch(updateControllerProvider.select((s) => s.phase == UpdatePhase.downloading));
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: busy ? null : () => ref.read(updateControllerProvider.notifier).postpone(),
              child: const ColoredBox(color: Color(0x99000000)),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.78, maxWidth: 560),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: Container(
                    key: const ValueKey('update-optional'),
                    padding: EdgeInsets.fromLTRB(20, 10, 20, pad.bottom + 18),
                    decoration: const BoxDecoration(
                      color: Color(0xE6111318),
                      border: Border(top: BorderSide(color: KzColors.edge, width: 0.75)),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(color: KzColors.edge, borderRadius: BorderRadius.circular(2)),
                        ),
                        const Flexible(child: UpdatePanelBody()),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Title, version, release notes and the actions for the current phase.
class UpdatePanelBody extends ConsumerWidget {
  const UpdatePanelBody({super.key, this.expandNotes = false});

  /// Let the notes fill the remaining height (full-screen layout).
  final bool expandNotes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(updateControllerProvider);
    final latest = s.latest;
    if (latest == null) return const SizedBox.shrink();
    final notes = _Notes(release: latest, changelog: s.check?.changelog ?? const []);
    return Column(
      mainAxisSize: expandNotes ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: KzColors.blueGradient),
              child: const Icon(KzIcons.arrowDownToLine, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.mandatory ? 'به‌روزرسانی ضروری' : 'نسخهٔ جدید KILLZONE',
                    style: KzText.title.copyWith(fontSize: 18),
                  ),
                  const SizedBox(height: 2),
                  Text(_subtitle(s, latest), style: KzText.small),
                ],
              ),
            ),
            if (s.mandatory) const _Chip(label: 'اجباری', color: KzColors.redLight),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          s.mandatory
              ? 'برای ادامهٔ استفاده باید برنامه را به‌روز کنید. اطلاعات و ورود شما حفظ می‌شود و نیازی به حذف برنامه نیست.'
              : 'نسخهٔ تازه آماده است. بدون حذف برنامه نصب می‌شود و اطلاعات و ورود شما حفظ می‌شود.',
          style: KzText.bodyRegular,
        ),
        const SizedBox(height: 14),
        if (expandNotes) Expanded(child: notes) else Flexible(child: notes),
        const SizedBox(height: 16),
        _Actions(state: s),
      ],
    );
  }

  static String _subtitle(UpdateState s, AppRelease latest) {
    final parts = <String>['نسخهٔ ${Fa.digits(latest.versionName)}'];
    final size = latest.fileSize;
    if (size != null && size > 0) parts.add(formatMegabytes(size));
    final current = s.installed?.versionName;
    if (current != null && current.isNotEmpty) parts.add('نسخهٔ فعلی ${Fa.digits(current)}');
    return parts.join(' · ');
  }
}

String formatMegabytes(int bytes) {
  final mb = bytes / (1024 * 1024);
  return '${Fa.digits(mb >= 10 ? mb.toStringAsFixed(0) : mb.toStringAsFixed(1))} مگابایت';
}

class _Notes extends StatelessWidget {
  const _Notes({required this.release, required this.changelog});

  final AppRelease release;
  final List<ChangelogEntry> changelog;

  @override
  Widget build(BuildContext context) {
    final entries = changelog.isEmpty
        ? [
            ChangelogEntry(
              versionName: release.versionName,
              buildNumber: release.buildNumber,
              releaseNotes: release.releaseNotes,
              isMandatory: release.isMandatory,
              title: release.title,
              publishedAt: release.publishedAt,
            ),
          ]
        : changelog;
    return Container(
      key: const ValueKey('update-notes'),
      decoration: BoxDecoration(
        color: const Color(0x33000000),
        borderRadius: BorderRadius.circular(KzRadius.card),
        border: Border.all(color: KzColors.edgeSoft, width: 0.75),
      ),
      child: ListView.separated(
        shrinkWrap: true,
        padding: const EdgeInsets.all(14),
        itemCount: entries.length,
        separatorBuilder: (_, _) => const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Divider(height: 1, thickness: 0.75, color: KzColors.edgeSoft),
        ),
        itemBuilder: (context, i) {
          final e = entries[i];
          final date = e.publishedAt;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: 'نسخهٔ ${Fa.digits(e.versionName)}', style: KzText.bodyStrong),
                          if (e.title != null && e.title!.isNotEmpty) TextSpan(text: '  ·  ${e.title}', style: KzText.body),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (date != null) ...[const SizedBox(width: 8), Text(Fa.date(date), style: KzText.caption)],
                ],
              ),
              const SizedBox(height: 6),
              Text(Fa.digits(e.releaseNotes), style: KzText.body.copyWith(color: KzColors.textMuted, height: 1.7)),
            ],
          );
        },
      ),
    );
  }
}

class _Actions extends ConsumerWidget {
  const _Actions({required this.state});

  final UpdateState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.read(updateControllerProvider.notifier);
    final s = state;
    switch (s.phase) {
      case UpdatePhase.downloading:
        final p = s.progress;
        final total = s.total;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                key: const ValueKey('update-progress'),
                value: p,
                minHeight: 6,
                color: KzColors.blue,
                backgroundColor: const Color(0x26FFFFFF),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              p == null
                  ? 'در حال دانلود… ${formatMegabytes(s.received)}'
                  : 'در حال دانلود… ${Fa.digits((p * 100).round())}٪ (${formatMegabytes(s.received)} از ${formatMegabytes(total!)})',
              style: KzText.small,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            KzButton(label: 'لغو دانلود', variant: KzButtonVariant.glass, onPressed: c.cancelDownload),
          ],
        );
      case UpdatePhase.installing:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'نصب‌کنندهٔ اندروید باز شد. «به‌روزرسانی» یا «نصب» را بزنید.',
              style: KzText.small.copyWith(color: KzColors.mint),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            KzButton(label: 'نصب دوباره', icon: KzIcons.arrowDownToLine, onPressed: c.startUpdate),
          ],
        );
      case UpdatePhase.needsPermission:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'برای نصب، در صفحهٔ بازشده گزینهٔ «اجازه از این منبع» را برای KILLZONE روشن کنید و برگردید.',
              style: KzText.small.copyWith(color: KzColors.gold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            KzButton(label: 'باز کردن تنظیمات', icon: KzIcons.settings, onPressed: c.startUpdate),
            if (!s.mandatory) ...[
              const SizedBox(height: 10),
              KzButton(label: 'بعداً', variant: KzButtonVariant.glass, onPressed: c.postpone),
            ],
          ],
        );
      case _:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (s.phase == UpdatePhase.failed && s.error != null) ...[
              Text(
                s.error!,
                key: const ValueKey('update-error'),
                style: KzText.small.copyWith(color: KzColors.redLight),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
            ],
            KzButton(
              key: const ValueKey('update-start'),
              label: s.phase == UpdatePhase.failed ? 'تلاش دوباره' : 'به‌روزرسانی',
              icon: KzIcons.arrowDownToLine,
              loading: s.phase == UpdatePhase.checking,
              onPressed: c.startUpdate,
            ),
            if (!s.mandatory) ...[
              const SizedBox(height: 10),
              KzButton(
                key: const ValueKey('update-later'),
                label: 'بعداً',
                variant: KzButtonVariant.glass,
                onPressed: c.postpone,
              ),
            ],
          ],
        );
    }
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: 0.5), width: 0.75),
    ),
    child: Text(label, style: KzText.small.copyWith(color: color, fontWeight: FontWeight.w700)),
  );
}
