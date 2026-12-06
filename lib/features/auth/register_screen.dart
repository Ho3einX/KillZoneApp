import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/session.dart';
import '../../core/format/persian.dart';
import '../../core/network/api_exception.dart';
import '../../data/repositories/auth_repository.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/fields.dart';
import 'auth_flow.dart';
import 'auth_layout.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _phone = TextEditingController();
  final _uid = TextEditingController();
  final _username = TextEditingController();
  final _displayName = TextEditingController();
  final _phoneFocus = FocusNode();
  final _uidFocus = FocusNode();
  final _usernameFocus = FocusNode();
  final _displayFocus = FocusNode();
  Map<String, String?> _errors = const {};
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_phone, _uid, _username, _displayName]) {
      c.dispose();
    }
    for (final f in [_phoneFocus, _uidFocus, _usernameFocus, _displayFocus]) {
      f.dispose();
    }
    super.dispose();
  }

  Map<String, String?> _validate() => {
    'phone': AuthValidators.phone(Fa.latinDigits(_phone.text)),
    'codm_uid': AuthValidators.codmUid(Fa.latinDigits(_uid.text)),
    'codm_username': AuthValidators.name(_username.text, 'نام کاربری بازی'),
    'display_name': AuthValidators.name(_displayName.text, 'نام نمایشی'),
  };

  Future<void> _submit() async {
    if (_busy) return;
    final flow = ref.read(authFlowProvider);
    final token = flow.registrationToken;
    if (token == null) {
      context.showInfo('مهلت ثبت‌نام تمام شد. لطفاً دوباره کد تأیید دریافت کنید.');
      context.go('/login');
      return;
    }
    final errors = _validate();
    if (errors.values.any((e) => e != null)) {
      setState(() => _errors = errors);
      final order = {
        'phone': _phoneFocus,
        'codm_uid': _uidFocus,
        'codm_username': _usernameFocus,
        'display_name': _displayFocus,
      };
      order.entries.firstWhere((e) => errors[e.key] != null).value.requestFocus();
      return;
    }
    setState(() {
      _busy = true;
      _errors = const {};
    });
    FocusScope.of(context).unfocus();
    try {
      await ref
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
      setState(() => _errors = {for (final key in e.fieldErrors.keys) key: e.fieldError(key)});
      if (e.fieldErrors.isEmpty) context.showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = ref.watch(authFlowProvider.select((s) => s.email));
    return AuthLayout(
      tabLabel: 'ایجاد حساب',
      title: 'ایجاد حساب',
      subtitle: 'برای تکمیل ثبت‌نام، اطلاعات حساب بازی خود را وارد کنید',
      busy: _busy,
      onSubmit: _submit,
      children: [
        if (email.isNotEmpty) ...[
          Text(email, textAlign: TextAlign.center, textDirection: TextDirection.ltr, style: KzText.small),
          const SizedBox(height: 16),
        ],
        KzTextField(
          controller: _phone,
          focusNode: _phoneFocus,
          label: 'شمارهٔ موبایل',
          hint: '0912 123 4567',
          errorText: _errors['phone'],
          keyboardType: TextInputType.phone,
          autofillHints: const [AutofillHints.telephoneNumber],
          inputFormatters: const [PersianDigitsFormatter()],
          maxLength: 14,
          ltr: true,
          onSubmitted: (_) => _uidFocus.requestFocus(),
        ),
        const SizedBox(height: 14),
        KzTextField(
          controller: _uid,
          focusNode: _uidFocus,
          label: 'شناسهٔ بازی (UID)',
          hint: '6977736820432306177',
          errorText: _errors['codm_uid'],
          keyboardType: TextInputType.number,
          inputFormatters: const [DigitsOnlyFormatter()],
          maxLength: 20,
          ltr: true,
          onSubmitted: (_) => _usernameFocus.requestFocus(),
        ),
        const SizedBox(height: 14),
        KzTextField(
          controller: _username,
          focusNode: _usernameFocus,
          label: 'نام کاربری بازی',
          hint: 'SoloPlayer',
          errorText: _errors['codm_username'],
          maxLength: 32,
          onSubmitted: (_) => _displayFocus.requestFocus(),
        ),
        const SizedBox(height: 14),
        KzTextField(
          controller: _displayName,
          focusNode: _displayFocus,
          label: 'نام نمایشی',
          hint: 'Solo Player',
          errorText: _errors['display_name'],
          maxLength: 32,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: 10),
        Text('UID پس از ثبت‌نام قابل تغییر نیست. نام‌ها ۲ تا ۳۲ نویسه.', style: KzText.caption),
      ],
    );
  }
}
