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
import '../../ui/icons.dart';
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
    if (_controller.text.length == AuthValidators.otpLength && !_busy) _verify();
  }

  Future<void> _verify() async {
    final code = _controller.text;
    if (code.length != AuthValidators.otpLength) {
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

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final code = extractOtp(data?.text);
    if (!mounted) return;
    if (code == null) {
      context.showInfo('کد ۶ رقمی در حافظهٔ کپی پیدا نشد.');
      return;
    }
    _controller.value = TextEditingValue(
      text: code,
      selection: TextSelection.collapsed(offset: code.length),
    );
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
        const SizedBox(height: 6),
        Center(
          child: TextButton.icon(
            onPressed: _busy ? null : _paste,
            icon: const Icon(KzIcons.copy, size: 16, color: KzColors.link),
            label: Text('چسباندن کد', style: KzText.small.copyWith(color: KzColors.link)),
          ),
        ),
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
    this.length = AuthValidators.otpLength,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool hasError;
  final VoidCallback onSubmitted;
  final int length;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'کد تأیید ${Fa.digits(length)} رقمی',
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
                enableInteractiveSelection: true,
                inputFormatters: [OtpPasteFormatter(length)],
                onSubmitted: (_) => onSubmitted(),
                decoration: const InputDecoration(counterText: '', border: InputBorder.none),
              ),
            ),
          ),
          IgnorePointer(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.center,
                  child: ListenableBuilder(
                    listenable: Listenable.merge([controller, focusNode]),
                    builder: (context, _) {
                      final text = controller.text;
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < length; i++) ...[
                            if (i > 0) const SizedBox(width: 10),
                            _OtpBox(
                              char: i < text.length ? Fa.digits(text[i]) : '',
                              active: focusNode.hasFocus && i == text.length.clamp(0, length - 1),
                              error: hasError,
                            ),
                          ],
                        ],
                      );
                    },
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

String? extractOtp(String? text, [int length = AuthValidators.otpLength]) {
  if (text == null) return null;
  final match = RegExp('(?<!\\d)\\d{$length}(?!\\d)').firstMatch(Fa.latinDigits(text));
  return match?.group(0);
}

class OtpPasteFormatter extends TextInputFormatter {
  const OtpPasteFormatter(this.length);

  final int length;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final latin = Fa.latinDigits(newValue.text);
    final pasted = latin.length - oldValue.text.length > 1 ? extractOtp(latin, length) : null;
    var digits = pasted ?? latin.replaceAll(RegExp(r'\D'), '');
    if (digits.length > length) digits = digits.substring(0, length);
    return TextEditingValue(
      text: digits,
      selection: TextSelection.collapsed(offset: digits.length),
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
      width: 52,
      height: 62,
      margin: const EdgeInsets.symmetric(horizontal: 5),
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
