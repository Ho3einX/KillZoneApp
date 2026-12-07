import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/session.dart';
import '../../core/format/persian.dart';
import '../../core/network/api_exception.dart';
import '../../data/repositories/auth_repository.dart';
import '../../ui/icons.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/fields.dart';
import '../../ui/widgets/glass.dart';
import '../../ui/widgets/header.dart';
import '../../ui/widgets/media.dart';
import '../profile/edit_profile_screen.dart' show avatarKeysProvider;
import 'auth_flow.dart';

enum ProfileStep { avatar, names, game, phone }

extension on ProfileStep {
  String get title => switch (this) {
    ProfileStep.avatar => 'آواتارت را انتخاب کن',
    ProfileStep.names => 'چه صدایت کنیم؟',
    ProfileStep.game => 'شناسهٔ بازی',
    ProfileStep.phone => 'شمارهٔ موبایل',
  };

  String get subtitle => switch (this) {
    ProfileStep.avatar => 'چهره‌ات در لابی‌ها، رتبه‌بندی و تیم‌ها. بعداً هم می‌توانی عوضش کنی.',
    ProfileStep.names => 'نام نمایشی در KILLZONE دیده می‌شود و نام کاربری همان اسم داخل بازی است.',
    ProfileStep.game => 'UID حساب کالاف دیوتی موبایل برای ورود به روم‌ها و ثبت نتایج لازم است.',
    ProfileStep.phone => 'برای پشتیبانی و تسویهٔ جایزه‌ها؛ به کسی نمایش داده نمی‌شود.',
  };
}

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _displayName = TextEditingController();
  final _username = TextEditingController();
  final _uid = TextEditingController();
  final _phone = TextEditingController();
  final _displayFocus = FocusNode();
  final _usernameFocus = FocusNode();
  final _uidFocus = FocusNode();
  final _phoneFocus = FocusNode();
  final Set<String> _touched = {};
  Map<String, String?> _serverErrors = const {};
  ProfileStep _step = ProfileStep.avatar;
  String? _avatar;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    for (final c in [_displayName, _username, _uid, _phone]) {
      c.addListener(_onEdit);
    }
  }

  @override
  void dispose() {
    for (final c in [_displayName, _username, _uid, _phone]) {
      c.dispose();
    }
    for (final f in [_displayFocus, _usernameFocus, _uidFocus, _phoneFocus]) {
      f.dispose();
    }
    super.dispose();
  }

  void _onEdit() {
    if (_serverErrors.isNotEmpty) _serverErrors = const {};
    setState(() {});
  }

  String? _validate(String field) => switch (field) {
    'display_name' => AuthValidators.name(_displayName.text, 'نام نمایشی'),
    'codm_username' => AuthValidators.name(_username.text, 'نام کاربری بازی'),
    'codm_uid' => AuthValidators.codmUid(Fa.latinDigits(_uid.text)),
    'phone' => AuthValidators.phone(Fa.latinDigits(_phone.text)),
    _ => null,
  };

  String? _errorFor(String field) =>
      _serverErrors[field] ?? (_touched.contains(field) && _hasInput(field) ? _validate(field) : null);

  bool _hasInput(String field) => switch (field) {
    'display_name' => _displayName.text.isNotEmpty,
    'codm_username' => _username.text.isNotEmpty,
    'codm_uid' => _uid.text.isNotEmpty,
    'phone' => _phone.text.isNotEmpty,
    _ => false,
  };

  List<String> _fieldsOf(ProfileStep step) => switch (step) {
    ProfileStep.avatar => const [],
    ProfileStep.names => const ['display_name', 'codm_username'],
    ProfileStep.game => const ['codm_uid'],
    ProfileStep.phone => const ['phone'],
  };

  bool _stepValid(ProfileStep step) => switch (step) {
    ProfileStep.avatar => _avatar != null,
    _ => _fieldsOf(step).every((f) => _validate(f) == null),
  };

  FocusNode? _firstFocus(ProfileStep step) => switch (step) {
    ProfileStep.avatar => null,
    ProfileStep.names => _displayFocus,
    ProfileStep.game => _uidFocus,
    ProfileStep.phone => _phoneFocus,
  };

  void _goTo(ProfileStep step) {
    setState(() => _step = step);
    final focus = _firstFocus(step);
    if (focus == null) {
      FocusScope.of(context).unfocus();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) focus.requestFocus();
      });
    }
  }

  void _next() {
    if (_busy) return;
    final fields = _fieldsOf(_step);
    setState(() => _touched.addAll(fields));
    if (!_stepValid(_step)) {
      final bad = fields.where((f) => _validate(f) != null).firstOrNull;
      if (bad != null) _focusOf(bad)?.requestFocus();
      if (_step == ProfileStep.avatar) context.showInfo('یک آواتار انتخاب کنید.');
      HapticFeedback.lightImpact();
      return;
    }
    if (_step == ProfileStep.phone) {
      _submit();
    } else {
      _goTo(ProfileStep.values[_step.index + 1]);
    }
  }

  void _back() {
    if (_busy) return;
    if (_step == ProfileStep.avatar) {
      ref.read(authFlowProvider.notifier).reset();
      context.go('/login');
    } else {
      _goTo(ProfileStep.values[_step.index - 1]);
    }
  }

  FocusNode? _focusOf(String field) => switch (field) {
    'display_name' => _displayFocus,
    'codm_username' => _usernameFocus,
    'codm_uid' => _uidFocus,
    'phone' => _phoneFocus,
    _ => null,
  };

  Future<void> _submit() async {
    final token = ref.read(authFlowProvider).registrationToken;
    if (token == null) {
      context.showInfo('مهلت تکمیل پروفایل تمام شد. لطفاً دوباره کد تأیید دریافت کنید.');
      context.go('/login');
      return;
    }
    setState(() => _busy = true);
    FocusScope.of(context).unfocus();
    try {
      final me = await ref
          .read(authRepositoryProvider)
          .register(
            RegistrationInput(
              registrationToken: token,
              codmUid: Fa.latinDigits(_uid.text.trim()),
              codmUsername: _username.text.trim(),
              phone: Fa.latinDigits(_phone.text.trim()),
              displayName: _displayName.text.trim(),
            ),
          );
      final avatar = _avatar;
      if (avatar != null && avatar != me.avatar) {
        try {
          await ref.read(profileRepositoryProvider).setAvatar(avatar);
        } on ApiException {
          if (mounted) context.showInfo('حساب ساخته شد؛ آواتار را بعداً از ویرایش پروفایل تنظیم کنید.');
        }
      }
      if (!mounted) return;
      ref.read(authFlowProvider.notifier).reset();
      ref.read(sessionProvider.notifier).signedIn();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'registration_token_invalid') {
        ref.read(authFlowProvider.notifier).reset();
        context.showError(e);
        context.go('/login');
        return;
      }
      final errors = {for (final key in e.fieldErrors.keys) key: e.fieldError(key)};
      setState(() => _serverErrors = errors);
      final first = ProfileStep.values.where((s) => _fieldsOf(s).any(errors.containsKey)).firstOrNull;
      if (first != null) {
        _goTo(first);
        final field = _fieldsOf(first).firstWhere(errors.containsKey);
        WidgetsBinding.instance.addPostFrameCallback((_) => _focusOf(field)?.requestFocus());
      } else {
        context.showError(e);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = ref.watch(authFlowProvider.select((s) => s.email));
    final last = _step == ProfileStep.phone;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: KzScaffold(
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                children: [
                  KzBackButton(onPressed: _back),
                  const SizedBox(width: 12),
                  Expanded(child: Text('تکمیل پروفایل', style: KzText.headline)),
                  Text(
                    '${Fa.digits(_step.index + 1)} از ${Fa.digits(ProfileStep.values.length)}',
                    style: KzText.small.copyWith(color: KzColors.text, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: StepProgress(current: _step.index, total: ProfileStep.values.length),
            ),
            Expanded(
              child: SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
                padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOut,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(animation),
                      child: child,
                    ),
                  ),
                  child: KeyedSubtree(
                    key: ValueKey(_step),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(_step.title, style: KzText.display.copyWith(fontSize: 26)),
                        const SizedBox(height: 8),
                        Text(_step.subtitle, style: KzText.label),
                        const SizedBox(height: 24),
                        ..._stepBody(email),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: KzButton(
                label: last ? 'ساخت حساب' : 'ادامه',
                icon: last ? KzIcons.check : null,
                loading: _busy,
                onPressed: _stepValid(_step) ? _next : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _stepBody(String email) => switch (_step) {
    ProfileStep.avatar => [
      Center(child: FramedAvatar(avatarKey: _avatar ?? 'avatar_01', size: 128)),
      const SizedBox(height: 22),
      AvatarGrid(selected: _avatar, onSelect: (key) => setState(() => _avatar = key)),
      if (email.isNotEmpty) ...[
        const SizedBox(height: 18),
        Text(email, textAlign: TextAlign.center, textDirection: TextDirection.ltr, style: KzText.caption),
      ],
    ],
    ProfileStep.names => [
      KzTextField(
        controller: _displayName,
        focusNode: _displayFocus,
        label: 'نام نمایشی',
        hint: 'Solo Player',
        errorText: _errorFor('display_name'),
        description: '${Fa.digits(_displayName.text.trim().length)} از ۳۲ نویسه',
        maxLength: 32,
        autofillHints: const [AutofillHints.nickname],
        onChanged: (_) => _touched.add('display_name'),
        onSubmitted: (_) => _usernameFocus.requestFocus(),
      ),
      const SizedBox(height: 16),
      KzTextField(
        controller: _username,
        focusNode: _usernameFocus,
        label: 'نام کاربری داخل بازی',
        hint: 'SoloPlayer',
        errorText: _errorFor('codm_username'),
        maxLength: 32,
        ltr: true,
        textInputAction: TextInputAction.next,
        onChanged: (_) => _touched.add('codm_username'),
        onSubmitted: (_) => _next(),
      ),
    ],
    ProfileStep.game => [
      KzTextField(
        controller: _uid,
        focusNode: _uidFocus,
        label: 'شناسهٔ بازی (UID)',
        hint: '6977736820432306177',
        errorText: _errorFor('codm_uid'),
        description: 'بین ۵ تا ۲۰ رقم · پس از ثبت قابل تغییر نیست',
        keyboardType: TextInputType.number,
        inputFormatters: const [DigitsOnlyFormatter()],
        maxLength: 20,
        ltr: true,
        onChanged: (_) => _touched.add('codm_uid'),
        onSubmitted: (_) => _next(),
      ),
      const SizedBox(height: 14),
      const _Hint(icon: KzIcons.info, text: 'در بازی: پروفایل ← بالای صفحه، عدد کنار UID را کپی کنید.'),
    ],
    ProfileStep.phone => [
      KzTextField(
        controller: _phone,
        focusNode: _phoneFocus,
        label: 'شمارهٔ موبایل',
        hint: '0912 123 4567',
        errorText: _errorFor('phone'),
        keyboardType: TextInputType.phone,
        autofillHints: const [AutofillHints.telephoneNumber],
        inputFormatters: const [PersianDigitsFormatter()],
        maxLength: 14,
        ltr: true,
        textInputAction: TextInputAction.done,
        onChanged: (_) => _touched.add('phone'),
        onSubmitted: (_) => _next(),
      ),
      const SizedBox(height: 18),
      _Summary(
        avatar: _avatar,
        displayName: _displayName.text.trim(),
        username: _username.text.trim(),
        uid: Fa.latinDigits(_uid.text.trim()),
        onEdit: _goTo,
      ),
    ],
  };
}

class StepProgress extends StatelessWidget {
  const StepProgress({super.key, required this.current, required this.total});

  final int current;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'مرحلهٔ ${current + 1} از $total',
      child: Row(
        children: [
          for (var i = 0; i < total; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                height: 5,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  gradient: i <= current ? KzColors.blueGradient : null,
                  color: i <= current ? null : const Color(0x1FFFFFFF),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class AvatarGrid extends ConsumerWidget {
  const AvatarGrid({super.key, required this.selected, required this.onSelect});

  final String? selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final keys = ref.watch(avatarKeysProvider);
    final list = switch (keys) {
      AsyncData(:final value) when value.isNotEmpty => value,
      _ => const ['avatar_01', 'avatar_02', 'avatar_03', 'avatar_04'],
    };
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 14,
      runSpacing: 14,
      children: [
        for (final key in list)
          Semantics(
            button: true,
            selected: key == selected,
            label: 'آواتار $key',
            child: GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                onSelect(key);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: key == selected ? KzColors.blueSky : KzColors.edgeSoft, width: 2),
                  boxShadow: key == selected ? const [BoxShadow(color: Color(0x660E58FA), blurRadius: 14)] : null,
                ),
                child: KzAvatar(avatarKey: key, size: 64, ring: false),
              ),
            ),
          ),
      ],
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: KzColors.link),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: KzText.small)),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.avatar,
    required this.displayName,
    required this.username,
    required this.uid,
    required this.onEdit,
  });

  final String? avatar;
  final String displayName;
  final String username;
  final String uid;
  final ValueChanged<ProfileStep> onEdit;

  @override
  Widget build(BuildContext context) {
    Widget row(String label, String value, ProfileStep step, {bool ltr = false}) => InkWell(
      onTap: () => onEdit(step),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Text(label, style: KzText.small),
            const Spacer(),
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: ltr ? TextDirection.ltr : null,
                style: KzText.bodyStrong,
              ),
            ),
            const SizedBox(width: 6),
            const Icon(KzIcons.pencil, size: 14, color: KzColors.textMuted),
          ],
        ),
      ),
    );
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              KzAvatar(avatarKey: avatar ?? 'avatar_01', size: 40),
              const SizedBox(width: 10),
              Expanded(child: Text('مرور پروفایل', style: KzText.bodyStrong)),
            ],
          ),
          const SizedBox(height: 8),
          row('نام نمایشی', displayName, ProfileStep.names),
          row('نام کاربری بازی', username, ProfileStep.names, ltr: true),
          row('UID', uid, ProfileStep.game, ltr: true),
        ],
      ),
    );
  }
}
