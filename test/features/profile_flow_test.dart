import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/features/auth/auth_flow.dart';
import 'package:killzone/features/auth/register_screen.dart';
import 'package:killzone/ui/widgets/buttons.dart';
import 'package:killzone/ui/widgets/header.dart';
import 'package:killzone/ui/widgets/media.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_adapter.dart';
import '../support/test_app.dart';

Map<String, Object?> _user(String avatar) => {
  'id': '9d6f3a1e-2b4c-4d8e-9f00-1a2b3c4d5e6f',
  'email': 'new@example.com',
  'codm_uid': '6789012345',
  'codm_username': 'Ghost',
  'phone': '09123456789',
  'display_name': 'گوست',
  'avatar': avatar,
  'status': 'active',
  'status_label': 'فعال',
  'score': 0,
  'privacy': <String, Object?>{},
  'bank_card': null,
};

Map<String, Object?> _registered() => {
  'tokens': {
    'access_token': 'access-1',
    'token_type': 'Bearer',
    'expires_in': 900,
    'access_expires_at': DateTime.now().toUtc().add(const Duration(minutes: 15)).toIso8601String(),
    'refresh_token': 'refresh-1',
    'session_id': 'session-1',
  },
  'user': _user('avatar_01'),
};

Finder _button(String label) => find.widgetWithText(KzButton, label);

bool _enabled(WidgetTester tester, String label) => tester.widget<KzButton>(_button(label)).onPressed != null;

Future<(AsyncFakeAdapter, List<RequestOptions>)> _pump(
  WidgetTester tester, {
  Future<ResponseBody> Function(RequestOptions o)? onRegister,
}) async {
  final writes = <RequestOptions>[];
  final adapter = AsyncFakeAdapter((o) async {
    if (o.path.endsWith('/system/info')) {
      return jsonBody(
        200,
        ok({
          'avatars': ['avatar_01', 'avatar_02', 'avatar_03', 'avatar_04'],
        }),
      );
    }
    writes.add(o);
    if (o.path.endsWith('/auth/register')) return onRegister?.call(o) ?? jsonBody(201, ok(_registered()));
    if (o.path.endsWith('/me/avatar')) return jsonBody(200, ok(_user('avatar_03')));
    return jsonBody(200, ok(<String, Object?>{}));
  });
  final container = await pumpRoutes(
    tester,
    routes: [
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(path: '/login', builder: (_, _) => const Text('login')),
    ],
    initialLocation: '/register',
    overrides: apiOverrides(adapter),
  );
  container.read(authFlowProvider.notifier).registrationRequired('reg-token', null);
  await pumpFor(tester);
  return (adapter, writes);
}

void main() {
  setUpAll(loadKzFonts);

  testWidgets('walks avatar, in-game name, game id and phone with progress and live validation', (tester) async {
    final (_, writes) = await _pump(tester);

    expect(find.text('۱ از ۴'), findsOneWidget);
    expect(find.text('آواتارت را انتخاب کن'), findsOneWidget);
    expect(_enabled(tester, 'ادامه'), isFalse);
    await tester.tap(find.byType(KzAvatar).at(3));
    await pumpFor(tester);
    expect(_enabled(tester, 'ادامه'), isTrue);
    await tester.tap(_button('ادامه'));
    await pumpFor(tester);

    expect(find.text('۲ از ۴'), findsOneWidget);
    // Only the in-game name is asked for: no display-name field.
    final fields = find.byType(EditableText);
    expect(fields, findsOneWidget);
    expect(find.text('نام نمایشی'), findsNothing);
    expect(find.text('نام درون بازی'), findsOneWidget);
    expect(tester.widget<EditableText>(fields.first).focusNode.hasFocus, isTrue);
    await tester.enterText(fields.first, 'G');
    await pumpFor(tester);
    expect(find.text('نام درون بازی باید بین ۲ تا ۳۲ نویسه باشد.'), findsOneWidget);
    expect(_enabled(tester, 'ادامه'), isFalse);
    await tester.enterText(fields.first, 'Ghost');
    await pumpFor(tester);
    expect(find.text('نام درون بازی باید بین ۲ تا ۳۲ نویسه باشد.'), findsNothing);
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await pumpFor(tester);

    expect(find.text('۳ از ۴'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), '123');
    await pumpFor(tester);
    expect(find.text('UID باید بین ۵ تا ۲۰ رقم باشد.'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), '6789012345');
    await pumpFor(tester);
    await tester.tap(_button('ادامه'));
    await pumpFor(tester);

    expect(find.text('۴ از ۴'), findsOneWidget);
    expect(find.text('مرور پروفایل'), findsOneWidget);
    expect(find.text('نام نمایشی'), findsNothing);
    await tester.enterText(find.byType(EditableText), '۰۹۱۲۳۴۵۶۷۸۹');
    await pumpFor(tester);
    await tester.tap(_button('ساخت حساب'));
    await pumpFor(tester, frames: 20);

    expect(writes.map((w) => w.path.split('/').last).toList(), ['register', 'avatar']);
    final body = writes.first.data as Map<String, Object?>;
    expect(body['registration_token'], 'reg-token');
    // The backend still requires display_name at sign-up; it mirrors the in-game name.
    expect(body['display_name'], 'Ghost');
    expect(body['codm_username'], 'Ghost');
    expect(body['codm_uid'], '6789012345');
    expect(body['phone'], '09123456789');
    expect(writes.last.data, {'avatar': 'avatar_04'});
  });

  testWidgets('back returns to the previous step and keeps the entered values', (tester) async {
    await _pump(tester);
    await tester.tap(find.byType(KzAvatar).first);
    await pumpFor(tester);
    await tester.tap(_button('ادامه'));
    await pumpFor(tester);
    await tester.enterText(find.byType(EditableText).first, 'Raven');
    await pumpFor(tester);
    await tester.tap(find.byType(KzBackButton));
    await pumpFor(tester);
    expect(find.text('۱ از ۴'), findsOneWidget);
    await tester.tap(_button('ادامه'));
    await pumpFor(tester);
    expect(find.text('Raven'), findsOneWidget);
  });

  testWidgets('a server field error jumps back to its step', (tester) async {
    final (_, writes) = await _pump(
      tester,
      onRegister: (_) async => jsonBody(
        422,
        failure(
          'validation_failed',
          'اطلاعات ارسال‌شده معتبر نیست.',
          errors: {
            'codm_uid': ['این شناسهٔ بازی قبلاً ثبت شده است.'],
          },
        ),
      ),
    );
    await tester.tap(find.byType(KzAvatar).first);
    await pumpFor(tester);
    await tester.tap(_button('ادامه'));
    await pumpFor(tester);
    await tester.enterText(find.byType(EditableText), 'Ghost');
    await pumpFor(tester);
    await tester.tap(_button('ادامه'));
    await pumpFor(tester);
    await tester.enterText(find.byType(EditableText), '6789012345');
    await pumpFor(tester);
    await tester.tap(_button('ادامه'));
    await pumpFor(tester);
    await tester.enterText(find.byType(EditableText), '09123456789');
    await pumpFor(tester);
    await tester.tap(_button('ساخت حساب'));
    await pumpFor(tester, frames: 20);

    expect(writes.single.path, endsWith('/auth/register'));
    expect(find.text('۳ از ۴'), findsOneWidget);
    expect(find.text('این شناسهٔ بازی قبلاً ثبت شده است.'), findsOneWidget);
  });

  testWidgets('a server display_name error lands on the in-game name step', (tester) async {
    await _pump(
      tester,
      onRegister: (_) async => jsonBody(
        422,
        failure(
          'validation_failed',
          'اطلاعات ارسال‌شده معتبر نیست.',
          errors: {
            'display_name': ['این نام مجاز نیست.'],
          },
        ),
      ),
    );
    await tester.tap(find.byType(KzAvatar).first);
    await pumpFor(tester);
    await tester.tap(_button('ادامه'));
    await pumpFor(tester);
    await tester.enterText(find.byType(EditableText), 'Ghost');
    await pumpFor(tester);
    await tester.tap(_button('ادامه'));
    await pumpFor(tester);
    await tester.enterText(find.byType(EditableText), '6789012345');
    await pumpFor(tester);
    await tester.tap(_button('ادامه'));
    await pumpFor(tester);
    await tester.enterText(find.byType(EditableText), '09123456789');
    await pumpFor(tester);
    await tester.tap(_button('ساخت حساب'));
    await pumpFor(tester, frames: 20);

    expect(find.text('۲ از ۴'), findsOneWidget);
    expect(find.text('این نام مجاز نیست.'), findsOneWidget);
  });
}
