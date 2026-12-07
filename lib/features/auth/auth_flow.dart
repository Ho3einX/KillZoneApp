import 'package:flutter_riverpod/flutter_riverpod.dart';

class AuthFlowState {
  const AuthFlowState({this.email = '', this.registrationToken, this.registrationExpiresAt, this.resendAvailableAt});

  final String email;
  final String? registrationToken;
  final DateTime? registrationExpiresAt;
  final DateTime? resendAvailableAt;
}

final authFlowProvider = NotifierProvider<AuthFlowController, AuthFlowState>(AuthFlowController.new);

class AuthFlowController extends Notifier<AuthFlowState> {
  @override
  AuthFlowState build() => const AuthFlowState();

  void otpSent(String email, Duration resendAfter) =>
      state = AuthFlowState(email: email, resendAvailableAt: DateTime.now().add(resendAfter));

  void cooldown(Duration wait) => state = AuthFlowState(
    email: state.email,
    registrationToken: state.registrationToken,
    registrationExpiresAt: state.registrationExpiresAt,
    resendAvailableAt: DateTime.now().add(wait),
  );

  void registrationRequired(String token, DateTime? expiresAt) =>
      state = AuthFlowState(email: state.email, registrationToken: token, registrationExpiresAt: expiresAt);

  void reset() => state = const AuthFlowState();
}

abstract final class AuthValidators {
  static const otpLength = 5;
  static final _email = RegExp(
    r"^[a-z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)+$",
  );
  static final _mobile = RegExp(r'^(\+98|0098|98|0)?9\d{9}$');

  static String? email(String value) {
    final v = value.trim().toLowerCase();
    if (v.isEmpty) return 'نشانی ایمیل را وارد کنید.';
    if (v.length > 254 || !_email.hasMatch(v) || v.contains('..')) {
      return 'نشانی ایمیل معتبر نیست (مثل name@example.com).';
    }
    return null;
  }

  static String? phone(String value) {
    final v = value.replaceAll(RegExp(r'[\s-]'), '');
    if (v.isEmpty) return 'شمارهٔ موبایل را وارد کنید.';
    if (!_mobile.hasMatch(v)) return 'شمارهٔ موبایل ایران معتبر نیست (مثل ۰۹۱۲۱۲۳۴۵۶۷).';
    return null;
  }

  static String? codmUid(String value) {
    final v = value.trim();
    if (v.isEmpty) return 'شناسهٔ بازی (UID) را وارد کنید.';
    if (!RegExp(r'^\d{5,20}$').hasMatch(v)) return 'UID باید بین ۵ تا ۲۰ رقم باشد.';
    return null;
  }

  static String? name(String value, String field) {
    final v = value.trim();
    if (v.isEmpty) return '$field را وارد کنید.';
    if (v.length < 2 || v.length > 32) return '$field باید بین ۲ تا ۳۲ نویسه باشد.';
    return null;
  }
}
