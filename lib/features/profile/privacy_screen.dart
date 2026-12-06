import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/network/api_exception.dart';
import '../../data/models/user.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/states.dart';
import 'profile_providers.dart';

class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider);
    return KzScaffold(
      body: Column(
        children: [
          const KzHeader(title: 'حریم خصوصی'),
          Expanded(
            child: switch (me) {
              AsyncData(:final value) => _PrivacyForm(initial: value.privacy),
              AsyncError(:final error) => Center(
                child: ErrorView(error: error, onRetry: () => ref.invalidate(meProvider)),
              ),
              _ => const LoadingView(),
            },
          ),
        ],
      ),
    );
  }
}

class _PrivacyForm extends ConsumerStatefulWidget {
  const _PrivacyForm({required this.initial});

  final Privacy initial;

  @override
  ConsumerState<_PrivacyForm> createState() => _PrivacyFormState();
}

class _PrivacyFormState extends ConsumerState<_PrivacyForm> {
  late Privacy _value = widget.initial;
  bool _busy = false;

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final res = await ref.read(profileRepositoryProvider).setPrivacy(_value);
      ref.invalidate(meProvider);
      if (mounted) context.showSuccess(res.message);
    } on ApiException catch (e) {
      if (mounted) context.showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = <(String, String, bool, Privacy Function(bool))>[
      (
        'نمایش UID بازی',
        'دیگران شناسهٔ بازی شما را ببینند',
        _value.showCodmUid,
        (v) => _value.copyWith(showCodmUid: v),
      ),
      ('نمایش رده', 'ردهٔ رتبه‌بندی در پروفایل عمومی', _value.showRank, (v) => _value.copyWith(showRank: v)),
      ('نمایش امتیاز', 'امتیاز در پروفایل و جدول رتبه‌بندی', _value.showScore, (v) => _value.copyWith(showScore: v)),
      ('نمایش نشان‌ها', 'دستاوردها در پروفایل عمومی', _value.showBadges, (v) => _value.copyWith(showBadges: v)),
      ('نمایش بازی‌ها', 'تعداد و آخرین بازی‌های تکمیل‌شده', _value.showMatches, (v) => _value.copyWith(showMatches: v)),
      ('نمایش تاریخ عضویت', 'تاریخ پیوستن به KILLZONE', _value.showJoinDate, (v) => _value.copyWith(showJoinDate: v)),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Text('انتخاب کنید کدام اطلاعات در پروفایل عمومی شما دیده شود.', style: KzText.small),
        const SizedBox(height: 12),
        GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) const GlassDivider(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(rows[i].$1, style: KzText.bodyStrong),
                            Text(rows[i].$2, style: KzText.caption),
                          ],
                        ),
                      ),
                      FSwitch(
                        value: rows[i].$3,
                        semanticsLabel: rows[i].$1,
                        onChange: (v) => setState(() => _value = rows[i].$4(v)),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 22),
        KzButton(label: 'ذخیره', loading: _busy, onPressed: _save),
      ],
    );
  }
}
