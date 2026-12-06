import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/features/auth/login_screen.dart';
import 'package:killzone/features/support/new_ticket_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_adapter.dart';
import '../support/test_app.dart';

const _screen = Size(360, 640);
const _keyboard = 300.0;

Map<String, Object?> _categories() => {
  'items': [
    {'id': 1, 'code': 'financial', 'name': 'مالی', 'active': true, 'sort_order': 1},
    {'id': 2, 'code': 'tournament', 'name': 'مسابقات و تورنمنت', 'active': true, 'sort_order': 2},
  ],
};

Future<void> _openKeyboard(WidgetTester tester) async {
  tester.view.viewInsets = const FakeViewPadding(bottom: _keyboard * 3);
  addTearDown(tester.view.resetViewInsets);
  await pumpFor(tester);
}

Finder _scrollableOf(Type scrollView) =>
    find.descendant(of: find.byType(scrollView), matching: find.byType(Scrollable)).first;

void main() {
  setUpAll(loadKzFonts);

  testWidgets('a focused field in a long form stays visible above the keyboard and the form still scrolls', (
    tester,
  ) async {
    final adapter = AsyncFakeAdapter((options) async => jsonBody(200, ok(_categories())));
    await pumpRoutes(
      tester,
      size: _screen,
      routes: [GoRoute(path: '/support/new', builder: (_, _) => const NewTicketScreen())],
      initialLocation: '/support/new',
      overrides: apiOverrides(adapter),
    );
    await pumpFor(tester);
    expect(find.text('مالی'), findsOneWidget);

    await _openKeyboard(tester);
    final body = find.byType(EditableText).at(1);
    await tester.showKeyboard(body);
    await pumpFor(tester);

    final visibleBottom = _screen.height - _keyboard;
    final field = tester.getRect(body);
    expect(field.top, greaterThanOrEqualTo(0));
    expect(field.top, lessThan(visibleBottom));
    expect(tester.testTextInput.isVisible, isTrue);

    final scrollable = _scrollableOf(CustomScrollView);
    final position = tester.state<ScrollableState>(scrollable).position;
    expect(position.maxScrollExtent, greaterThan(0));

    await tester.scrollUntilVisible(find.text('ارسال تیکت'), 120, scrollable: scrollable);
    await pumpFor(tester);
    expect(tester.getRect(find.text('ارسال تیکت')).bottom, lessThanOrEqualTo(visibleBottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the login email field stays on screen with the keyboard open', (tester) async {
    final adapter = AsyncFakeAdapter((_) async => jsonBody(200, ok(null)));
    await pumpRoutes(
      tester,
      size: _screen,
      routes: [GoRoute(path: '/login', builder: (_, _) => const LoginScreen())],
      initialLocation: '/login',
      overrides: apiOverrides(adapter),
    );

    await _openKeyboard(tester);
    final email = find.byType(EditableText);
    await tester.showKeyboard(email);
    await tester.enterText(email, 'player.one@gmail.com');
    await pumpFor(tester);

    final rect = tester.getRect(email);
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.bottom, lessThanOrEqualTo(_screen.height - _keyboard));
    expect(find.text('player.one@gmail.com'), findsOneWidget);

    final scrollable = _scrollableOf(CustomScrollView);
    expect(tester.state<ScrollableState>(scrollable).position.maxScrollExtent, greaterThan(0));
    expect(tester.takeException(), isNull);
  });
}
