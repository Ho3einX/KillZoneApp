import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/session.dart';
import '../../core/network/api_exception.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/fields.dart';
import 'auth_flow.dart';
import 'auth_layout.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  late final TextEditingController _email;
  final _focus = FocusNode();
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _email = TextEditingController(text: ref.read(authFlowProvider).email);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final notice = ref.read(sessionProvider).notice;
      if (notice != null && mounted) {
        context.showInfo(notice);
        ref.read(sessionProvider.notifier).consumeNotice();
      }
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final email = _email.text.trim().toLowerCase();
    final error = AuthValidators.email(email);
    if (error != null) {
      setState(() => _error = error);
      _focus.requestFocus();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    FocusScope.of(context).unfocus();
    try {
      final wait = await ref.read(authRepositoryProvider).requestOtp(email);
      ref.read(authFlowProvider.notifier).otpSent(email, wait);
      if (!mounted) return;
      await context.push('/otp?email=${Uri.encodeQueryComponent(email)}');
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.retryAfter != null && (e.code == 'otp_cooldown' || e.code == 'otp_email_limit')) {
        ref.read(authFlowProvider.notifier).otpSent(email, e.retryAfter!);
        context.showInfo(e.message.replaceAll(':seconds', '${e.retryAfter!.inSeconds}'));
        await context.push('/otp?email=${Uri.encodeQueryComponent(email)}');
        return;
      }
      setState(() => _error = e.fieldError('email') ?? (e.kind == ApiErrorKind.validation ? e.message : null));
      if (_error == null) context.showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      tabLabel: 'ورود / ثبت‌نام',
      title: 'ورود',
      subtitle: 'برای ادامه، نشانی ایمیل خود را وارد کنید',
      showLogo: true,
      busy: _busy,
      onSubmit: _submit,
      children: [
        KzTextField(
          controller: _email,
          focusNode: _focus,
          label: 'ایمیل',
          hint: 'name@example.com',
          errorText: _error,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.email],
          inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
          onSubmitted: (_) => _submit(),
          ltr: true,
        ),
        const SizedBox(height: 14),
        Text(
          'کد ۶ رقمی ورود به این ایمیل ارسال می‌شود. اگر حساب ندارید، پس از تأیید کد پروفایل خود را کامل می‌کنید.',
          style: KzText.small,
        ),
      ],
    );
  }
}
