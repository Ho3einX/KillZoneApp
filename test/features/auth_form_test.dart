import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/app/session.dart';
import 'package:killzone/features/auth/auth_layout.dart';
import 'package:killzone/features/auth/login_screen.dart';
import 'package:killzone/features/auth/otp_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_adapter.dart';
import '../support/test_app.dart';

const _email = 'player.one@gmail.com';

Map<String, Object?> _tokens() => {
  'status': 'authenticated',
  'tokens': {
    'access_token': 'access-1',
    'token_type': 'Bearer',
    'expires_in': 900,
    'access_expires_at': DateTime.now().toUtc().add(const Duration(minutes: 15)).toIso8601String(),
    'refresh_token': 'refresh-1',
    'session_id': 'session-1',
  },
};

List<RouteBase> _routes() => [
  GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
  GoRoute(
    path: '/otp',
    builder: (_, state) => OtpScreen(email: state.uri.queryParameters['email'] ?? _email),
  ),
];

Finder get _submit => find.byType(SubmitFab);

void main() {
  setUpAll(loadKzFonts);

  group('Login form', () {
    testWidgets('rejects an empty and a malformed address without calling the API', (tester) async {
      final adapter = AsyncFakeAdapter((_) async => jsonBody(200, ok({'resend_hint_seconds': 60})));
      await pumpRoutes(tester, routes: _routes(), initialLocation: '/login', overrides: apiOverrides(adapter));

      await tester.tap(_submit);
      await pumpFor(tester);
      expect(find.text('نشانی ایمیل را وارد کنید.'), findsOneWidget);

      await tester.enterText(find.byType(EditableText), 'player@yahoo');
      await tester.tap(_submit);
      await pumpFor(tester);
      expect(find.text('نشانی ایمیل معتبر نیست (مثل name@example.com).'), findsOneWidget);
      expect(adapter.requests, isEmpty);
    });

    testWidgets('accepts any email domain, not only Gmail', (tester) async {
      final adapter = AsyncFakeAdapter((_) async => jsonBody(200, ok({'resend_hint_seconds': 60})));
      await pumpRoutes(tester, routes: _routes(), initialLocation: '/login', overrides: apiOverrides(adapter));

      await tester.enterText(find.byType(EditableText), 'Sara.K@Outlook.com');
      await tester.tap(_submit);
      await pumpFor(tester);

      expect(adapter.count('/auth/otp/request'), 1);
      expect(adapter.requests.single.data, {'email': 'sara.k@outlook.com'});
      expect(find.byType(OtpScreen), findsOneWidget);
    });

    testWidgets('submits once while the request is in flight, then opens the OTP step', (tester) async {
      final release = Completer<void>();
      final adapter = AsyncFakeAdapter((options) async {
        await release.future;
        return jsonBody(200, ok({'resend_hint_seconds': 60}, message: 'کد ارسال شد.'));
      });
      await pumpRoutes(tester, routes: _routes(), initialLocation: '/login', overrides: apiOverrides(adapter));

      await tester.enterText(find.byType(EditableText), ' Player.One@gmail.com ');
      await tester.tap(_submit);
      await tester.pump();
      await tester.tap(_submit, warnIfMissed: false);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await pumpFor(tester);

      expect(adapter.count('/auth/otp/request'), 1);
      expect(adapter.requests.single.data, {'email': _email});

      release.complete();
      await pumpFor(tester);
      expect(find.byType(OtpScreen), findsOneWidget);
      expect(find.text(_email), findsOneWidget);
    });

    testWidgets('shows the server validation message on the field', (tester) async {
      final adapter = AsyncFakeAdapter(
        (_) async => jsonBody(
          422,
          failure(
            'validation_failed',
            'اطلاعات ارسال‌شده معتبر نیست.',
            errors: {
              'email': ['این ایمیل مجاز نیست.'],
            },
          ),
        ),
      );
      await pumpRoutes(tester, routes: _routes(), initialLocation: '/login', overrides: apiOverrides(adapter));

      await tester.enterText(find.byType(EditableText), _email);
      await tester.tap(_submit);
      await pumpFor(tester);
      expect(find.text('این ایمیل مجاز نیست.'), findsOneWidget);
      expect(find.byType(LoginScreen), findsOneWidget);
    });
  });

  group('OTP form', () {
    testWidgets('shows five boxes and requires five digits before verifying', (tester) async {
      final adapter = AsyncFakeAdapter((_) async => jsonBody(200, ok(_tokens())));
      await pumpRoutes(
        tester,
        routes: _routes(),
        initialLocation: '/otp?email=$_email',
        overrides: apiOverrides(adapter),
      );

      final input = tester.widget<OtpInput>(find.byType(OtpInput));
      expect(input.length, 5);
      await tester.enterText(find.byType(EditableText), '12a3');
      await tester.pump();
      await tester.tap(_submit);
      await pumpFor(tester);

      expect(find.text('کد ۵ رقمی را کامل وارد کنید.'), findsOneWidget);
      expect(adapter.requests, isEmpty);
    });

    testWidgets('verifies once when the fifth digit and the button race', (tester) async {
      final release = Completer<void>();
      final adapter = AsyncFakeAdapter((options) async {
        await release.future;
        return jsonBody(200, ok(_tokens()));
      });
      final store = MemorySessionStore();
      final container = await pumpRoutes(
        tester,
        routes: _routes(),
        initialLocation: '/otp?email=$_email',
        overrides: apiOverrides(adapter, store: store),
      );

      await tester.enterText(find.byType(EditableText), '12345');
      await tester.pump();
      await tester.tap(_submit, warnIfMissed: false);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await pumpFor(tester);

      expect(adapter.count('/auth/otp/verify'), 1);
      final body = adapter.requests.single.data as Map<String, Object?>;
      expect(body['email'], _email);
      expect(body['code'], '12345');

      release.complete();
      await pumpFor(tester);
      expect(store.tokens?.accessToken, 'access-1');
      expect(container.read(sessionProvider).status, SessionStatus.authenticated);
    });

    testWidgets('clears the code and shows the error from a rejected code', (tester) async {
      final adapter = AsyncFakeAdapter((_) async => jsonBody(422, failure('otp_invalid', 'کد واردشده نادرست است.')));
      await pumpRoutes(
        tester,
        routes: _routes(),
        initialLocation: '/otp?email=$_email',
        overrides: apiOverrides(adapter),
      );

      await tester.enterText(find.byType(EditableText), '65432');
      await pumpFor(tester);

      expect(find.text('کد واردشده نادرست است.'), findsOneWidget);
      final field = tester.widget<EditableText>(find.byType(EditableText));
      expect(field.controller.text, isEmpty);
      expect(adapter.count('/auth/otp/verify'), 1);
    });
  });

  group('OTP paste', () {
    test('extracts a five-digit code from pasted text with Persian digits', () {
      expect(extractOtp('کد ورود شما به KILLZONE: ۴۸۲۱۷'), '48217');
      expect(extractOtp('code 12345 valid for 5 minutes'), '12345');
      expect(extractOtp('123456'), isNull);
      expect(extractOtp(null), isNull);
    });

    test('the paste formatter keeps only the code from a pasted message', () {
      const formatter = OtpPasteFormatter(5);
      final pasted = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: 'Your KILLZONE code: 90817. Valid 5 min'),
      );
      expect(pasted.text, '90817');
      final typed = formatter.formatEditUpdate(const TextEditingValue(text: '90'), const TextEditingValue(text: '90۸'));
      expect(typed.text, '908');
      final tooLong = formatter.formatEditUpdate(
        const TextEditingValue(text: '9081'),
        const TextEditingValue(text: '908172'),
      );
      expect(tooLong.text, '90817');
    });

    testWidgets('pasting a full code verifies automatically', (tester) async {
      final adapter = AsyncFakeAdapter((_) async => jsonBody(200, ok(_tokens())));
      await pumpRoutes(
        tester,
        routes: _routes(),
        initialLocation: '/otp?email=$_email',
        overrides: apiOverrides(adapter),
      );
      await tester.enterText(find.byType(EditableText), 'KILLZONE: 24680');
      await pumpFor(tester);
      expect(adapter.count('/auth/otp/verify'), 1);
      expect((adapter.requests.single.data as Map<String, Object?>)['code'], '24680');
    });
  });
}
