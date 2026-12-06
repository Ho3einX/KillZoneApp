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
    testWidgets('rejects an empty and a non-Gmail address without calling the API', (tester) async {
      final adapter = AsyncFakeAdapter((_) async => jsonBody(200, ok({'resend_hint_seconds': 60})));
      await pumpRoutes(tester, routes: _routes(), initialLocation: '/login', overrides: apiOverrides(adapter));

      await tester.tap(_submit);
      await pumpFor(tester);
      expect(find.text('نشانی ایمیل را وارد کنید.'), findsOneWidget);

      await tester.enterText(find.byType(EditableText), 'player@yahoo.com');
      await tester.tap(_submit);
      await pumpFor(tester);
      expect(find.text('فقط نشانی Gmail (@gmail.com) پذیرفته می‌شود.'), findsOneWidget);
      expect(adapter.requests, isEmpty);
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
    testWidgets('requires six digits before verifying', (tester) async {
      final adapter = AsyncFakeAdapter((_) async => jsonBody(200, ok(_tokens())));
      await pumpRoutes(
        tester,
        routes: _routes(),
        initialLocation: '/otp?email=$_email',
        overrides: apiOverrides(adapter),
      );

      await tester.enterText(find.byType(EditableText), '12a3');
      await tester.pump();
      await tester.tap(_submit);
      await pumpFor(tester);

      expect(find.text('کد ۶ رقمی را کامل وارد کنید.'), findsOneWidget);
      expect(adapter.requests, isEmpty);
    });

    testWidgets('verifies once when the sixth digit and the button race', (tester) async {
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

      await tester.enterText(find.byType(EditableText), '123456');
      await tester.pump();
      await tester.tap(_submit, warnIfMissed: false);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await pumpFor(tester);

      expect(adapter.count('/auth/otp/verify'), 1);
      final body = adapter.requests.single.data as Map<String, Object?>;
      expect(body['email'], _email);
      expect(body['code'], '123456');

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

      await tester.enterText(find.byType(EditableText), '654321');
      await pumpFor(tester);

      expect(find.text('کد واردشده نادرست است.'), findsOneWidget);
      final field = tester.widget<EditableText>(find.byType(EditableText));
      expect(field.controller.text, isEmpty);
      expect(adapter.count('/auth/otp/verify'), 1);
    });
  });
}
