import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/session.dart';
import '../../core/format/persian.dart';
import '../../core/network/api_exception.dart';
import '../../data/repositories/auth_repository.dart';
import '../../ui/theme.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/feedback.dart';
import '../../ui/widgets/fields.dart';
import 'auth_flow.dart';
import 'auth_layout.dart';

class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({super.key, required this.email});

  final String email;

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  Timer? _ticker;
  Duration _remaining = Duration.zero;
  bool _busy = false;
  bool _resending = false;
  String? _error;

  String get _email => widget.email.isNotEmpty ? widget.email : ref.read(authFlowProvider).email;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onChanged);
    _startTicker();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _controller
      ..removeListener(_onChanged)
      ..dispose();
    _focus.dispose();
    super.dispose();
  }

  void _startTicker() {
    _ticker?.cancel();
    _tick();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    final at = ref.read(authFlowProvider).resendAvailableAt;
    final left = at == null ? Duration.zero : at.difference(DateTime.now());
    final next = left.isNegative ? Duration.zero : left;
    if (next.inSeconds != _remaining.inSeconds && mounted) setState(() => _remaining = next);
    if (next == Duration.zero) _ticker?.cancel();
  }

  void _onChanged() {
    if (_error != null) setState(() => _error = null);
    if (_controller.text.length == 6 && !_busy) _verify();
  }

  Future<void> _verify() async {
    final code = _controller.text;
    if (code.length != 6) {
      setState(() => _error = 'کد ۶ رقمی را کامل وارد کنید.');
      return;
    }
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await ref.read(authRepositoryProvider).verifyOtp(_email, code);
      if (!mounted) return;
      switch (result) {
        case OtpAuthenticated():
          FocusScope.of(context).unfocus();
          ref.read(authFlowProvider.notifier).reset();
          ref.read(sessionProvider.notifier).signedIn();
        case OtpRegistrationRequired(:final registrationToken, :final expiresAt):
          ref.read(authFlowProvider.notifier).registrationRequired(registrationToken, expiresAt);
          context.go('/register');
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      _controller.clear();
      setState(() => _error = e.fieldError('code') ?? e.message);
      _focus.requestFocus();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    if (_resending || _remaining > Duration.zero) return;
    setState(() => _resending = true);
    try {
      final wait = await ref.read(authRepositoryProvider).requestOtp(_email);
      ref.read(authFlowProvider.notifier).otpSent(_email, wait);
      if (mounted) context.showSuccess('کد جدید ارسال شد.');
    } on ApiException catch (e) {
      if (e.retryAfter != null) ref.read(authFlowProvider.notifier).cooldown(e.retryAfter!);
      if (mounted) context.showError(e);
    } finally {
      if (mounted) {
        setState(() => _resending = false);
        _startTicker();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      showBack: true,
      centered: true,
      title: 'احراز هویت',
      subtitle: 'کد ارسال‌شده به ایمیل زیر را وارد کنید',
      busy: _busy,
      onSubmit: _verify,
      children: [
        Text(_email, textAlign: TextAlign.center, textDirection: TextDirection.ltr, style: KzText.body),
        Center(
          child: KzTextLink(label: 'ویرایش ایمیل', onPressed: () => context.pop()),
        ),
        const SizedBox(height: 18),
        OtpInput(controller: _controller, focusNode: _focus, hasError: _error != null, onSubmitted: _verify),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: KzText.small.copyWith(color: KzColors.redLight),
          ),
        ],
        const SizedBox(height: 18),
        Center(
          child: _remaining > Duration.zero
              ? Text('ارسال مجدد کد (${Fa.duration(_remaining)})', style: KzText.label)
              : KzTextLink(
                  label: _resending ? 'در حال ارسال…' : 'ارسال مجدد کد',
                  onPressed: _resending ? null : _resend,
                ),
        ),
        const SizedBox(height: 10),
        Text('کد ۵ دقیقه اعتبار دارد · حداکثر ۵ بار تلاش', textAlign: TextAlign.center, style: KzText.caption),
      ],
    );
  }
}

class OtpInput extends StatelessWidget {
  const OtpInput({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hasError,
    required this.onSubmitted,
    this.length = 6,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool hasError;
  final VoidCallback onSubmitted;
  final int length;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'کد تأیید ۶ رقمی',
      textField: true,
      child: Stack(
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: 0,
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                autofocus: true,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.oneTimeCode],
                maxLength: length,
                showCursor: false,
                enableInteractiveSelection: false,
                inputFormatters: [const DigitsOnlyFormatter(), LengthLimitingTextInputFormatter(length)],
                onSubmitted: (_) => onSubmitted(),
                decoration: const InputDecoration(counterText: '', border: InputBorder.none),
              ),
            ),
          ),
          IgnorePointer(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: ListenableBuilder(
                listenable: Listenable.merge([controller, focusNode]),
                builder: (context, _) {
                  final text = controller.text;
                  return FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < length; i++)
                          _OtpBox(
                            char: i < text.length ? Fa.digits(text[i]) : '',
                            active: focusNode.hasFocus && i == text.length.clamp(0, length - 1),
                            error: hasError,
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OtpBox extends StatelessWidget {
  const _OtpBox({required this.char, required this.active, required this.error});

  final String char;
  final bool active;
  final bool error;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      width: 46,
      height: 58,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: KzColors.glassGradient,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: error ? KzColors.redLight : (active ? KzColors.blueSky : KzColors.edge),
          width: active || error ? 1.5 : 0.75,
        ),
      ),
      child: char.isEmpty && active
          ? Container(width: 2, height: 24, color: KzColors.blueSky)
          : Text(char, style: KzText.headline.copyWith(fontSize: 22)),
    );
  }
}
