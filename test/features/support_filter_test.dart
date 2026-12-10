import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/core/storage/session_store.dart';
import 'package:killzone/features/support/support_screen.dart';
import 'package:killzone/ui/widgets/chips.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_adapter.dart';
import '../support/test_app.dart';

const _labels = {'pending': 'در انتظار پذیرش پشتیبانی', 'open': 'باز', 'closed': 'بسته‌شده', 'cancelled': 'لغوشده'};

Map<String, Object?> _ticket(int n, String status, {String? title}) => {
  'id': 'ticket-$n',
  'title': title ?? 'تیکت $n',
  'category': {'id': 1, 'code': 'financial', 'name': 'مالی'},
  'status': status,
  'status_label': _labels[status],
  'created_at': '2026-12-05T22:52:34Z',
  'updated_at': '2026-12-05T22:52:34Z',
  'closed_at': null,
};

Map<String, Object?> _page(List<Map<String, Object?>> items, {int page = 1, int totalPages = 1}) => {
  'items': items,
  'pagination': {'page': page, 'per_page': 20, 'total': items.length, 'total_pages': totalPages},
};

/// Tickets in every status, two of each.
final _mixed = [for (var i = 0; i < 8; i++) _ticket(i, _labels.keys.elementAt(i % 4))];

/// Answers like a server that honours `status`.
Future<ResponseBody> _filtering(RequestOptions o) async {
  final status = o.queryParameters['status'];
  return jsonBody(
    200,
    ok(
      _page([
        for (final t in _mixed)
          if (status == null || t['status'] == status) t,
      ]),
    ),
  );
}

MemorySessionStore _signedIn() => MemorySessionStore(
  AuthTokens(
    accessToken: 'access',
    refreshToken: 'refresh',
    sessionId: 's1',
    accessExpiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
  ),
);

Future<AsyncFakeAdapter> _open(
  WidgetTester tester,
  Future<ResponseBody> Function(RequestOptions o) handler, {
  Size size = const Size(390, 844),
}) async {
  final adapter = AsyncFakeAdapter(handler);
  await pumpRoutes(
    tester,
    routes: [GoRoute(path: '/support', builder: (_, _) => const SupportScreen())],
    initialLocation: '/support',
    overrides: apiOverrides(adapter, store: _signedIn()),
    size: size,
  );
  await pumpFor(tester);
  return adapter;
}

Finder get _bar => find.byWidgetPredicate((w) => w is ChipBar);

Finder _chip(String label) => find.descendant(of: _bar, matching: find.text(label));

Future<void> _tapChip(WidgetTester tester, String label) async {
  final bar = find.descendant(of: _bar, matching: find.byType(Scrollable)).first;
  final position = tester.state<ScrollableState>(bar).position;
  // The bar builds its chips lazily: bring far ones into the tree first.
  if (_chip(label).evaluate().isEmpty) {
    position.jumpTo(0);
    await tester.pump();
  }
  for (var i = 0; i < 6 && _chip(label).evaluate().isEmpty; i++) {
    position.jumpTo((position.pixels + 120).clamp(0, position.maxScrollExtent));
    await tester.pump();
  }
  await tester.ensureVisible(_chip(label));
  await tester.pump();
  await tester.tap(_chip(label));
  await pumpFor(tester);
}

Iterable<RequestOptions> _lists(AsyncFakeAdapter a) => a.requests.where((r) => r.path.endsWith('/tickets'));

void main() {
  setUpAll(loadKzFonts);

  testWidgets('each chip requests its status, matching the server values', (tester) async {
    final adapter = await _open(tester, _filtering);
    expect(_lists(adapter).last.queryParameters.containsKey('status'), isFalse);

    for (final MapEntry(key: status, value: label) in _labels.entries) {
      await _tapChip(tester, label);
      final last = _lists(adapter).last;
      expect(last.queryParameters['status'], status, reason: label);
      expect(last.queryParameters['page'], 1);
      // Only tickets in that status are listed.
      for (final t in _mixed) {
        expect(find.text(t['title']! as String), t['status'] == status ? findsOneWidget : findsNothing);
      }
    }

    await _tapChip(tester, 'همه');
    expect(_lists(adapter).last.queryParameters.containsKey('status'), isFalse);
    expect(find.text('تیکت 7'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps only matching tickets when the server ignores status', (tester) async {
    // The backend's GET /tickets currently returns every ticket whatever `status` says.
    final adapter = await _open(tester, (o) async {
      final page = o.queryParameters['page'];
      if (page == 2) {
        return jsonBody(200, ok(_page([_ticket(50, 'open', title: 'باز صفحه دوم')], page: 2, totalPages: 2)));
      }
      return jsonBody(200, ok(_page([_ticket(1, 'closed'), _ticket(2, 'cancelled')], totalPages: 2)));
    });
    await _tapChip(tester, 'باز');
    // Page 1 held no open ticket, so page 2 is fetched instead of an empty state.
    expect(find.text('باز صفحه دوم'), findsOneWidget);
    expect(find.text('تیکت 1'), findsNothing);
    expect(find.text('تیکتی با این وضعیت ندارید'), findsNothing);
    expect(_lists(adapter).where((r) => r.queryParameters['status'] == 'open').map((r) => r.queryParameters['page']), [
      1,
      2,
    ]);
  });

  testWidgets('a filter switch restarts at page 1 and ignores a late answer for the old filter', (tester) async {
    final lateClosed = Completer<void>();
    final adapter = await _open(tester, (o) async {
      final status = o.queryParameters['status'];
      final page = o.queryParameters['page'];
      if (status == null) {
        if (page == 2) return jsonBody(200, ok(_page([_ticket(99, 'open')], page: 2, totalPages: 2)));
        return jsonBody(200, ok(_page([for (var i = 0; i < 20; i++) _ticket(i, 'closed')], totalPages: 2)));
      }
      if (status == 'closed') {
        await lateClosed.future;
        return jsonBody(200, ok(_page([_ticket(500, 'closed', title: 'پاسخ دیرهنگام')])));
      }
      return jsonBody(200, ok(_page([_ticket(600, 'open', title: 'تیکت باز تازه')])));
    });

    // Scroll far enough to load page 2 of the unfiltered list.
    await tester.scrollUntilVisible(
      find.text('تیکت 99'),
      300,
      scrollable: find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first,
    );
    expect(_lists(adapter).where((r) => r.queryParameters['page'] == 2), hasLength(1));

    // Two quick switches: the first one's answer arrives after the second's.
    await tester.tap(_chip('بسته‌شده'));
    await tester.pump();
    await _tapChip(tester, 'باز');
    expect(find.text('تیکت باز تازه'), findsOneWidget);

    lateClosed.complete();
    await pumpFor(tester);
    expect(find.text('پاسخ دیرهنگام'), findsNothing);
    expect(find.text('تیکت باز تازه'), findsOneWidget);
    expect(find.text('تیکت 99'), findsNothing);

    final filtered = _lists(adapter).where((r) => r.queryParameters['status'] != null).toList();
    expect(filtered.map((r) => (r.queryParameters['status'], r.queryParameters['page'])), [('closed', 1), ('open', 1)]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pull-to-refresh keeps the selected filter', (tester) async {
    final adapter = await _open(tester, _filtering);
    await _tapChip(tester, 'باز');
    final before = _lists(adapter).length;
    await tester.fling(find.text('تیکت 1'), const Offset(0, 400), 1200);
    await pumpFor(tester, frames: 30);
    expect(_lists(adapter).length, before + 1);
    expect(_lists(adapter).last.queryParameters['status'], 'open');
    expect(
      find.descendant(of: _bar, matching: find.byWidgetPredicate((w) => w is KzChoiceChip && w.selected)),
      findsOneWidget,
    );
    expect(
      tester.widget<KzChoiceChip>(find.ancestor(of: _chip('باز'), matching: find.byType(KzChoiceChip))).selected,
      isTrue,
    );
  });

  testWidgets('filtered empty state offers to show every ticket', (tester) async {
    final adapter = await _open(tester, (o) async {
      final status = o.queryParameters['status'];
      return jsonBody(200, ok(_page(status == null ? _mixed : [])));
    });
    await _tapChip(tester, 'لغوشده');
    expect(find.text('تیکتی با این وضعیت ندارید'), findsOneWidget);
    expect(find.text('وضعیت دیگری را انتخاب کنید.'), findsOneWidget);
    expect(find.text('هنوز تیکتی ثبت نکرده‌اید'), findsNothing);
    expect(find.text('تیکت جدید'), findsNothing);

    await tester.tap(find.text('نمایش همهٔ تیکت‌ها'));
    await pumpFor(tester);
    expect(_lists(adapter).last.queryParameters.containsKey('status'), isFalse);
    expect(find.text('تیکت 0'), findsOneWidget);
    expect(
      tester.widget<KzChoiceChip>(find.ancestor(of: _chip('همه'), matching: find.byType(KzChoiceChip))).selected,
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('no overflow at 320 px, the bar stays pinned and the selected chip is revealed', (tester) async {
    await _open(
      tester,
      (o) async => jsonBody(200, ok(_page([for (var i = 0; i < 16; i++) _ticket(i, _labels.keys.elementAt(i % 4))]))),
      size: const Size(320, 640),
    );
    expect(tester.takeException(), isNull);

    for (final label in ['لغوشده', 'بسته‌شده', 'باز', 'در انتظار پذیرش پشتیبانی', 'همه']) {
      await _tapChip(tester, label);
      await pumpFor(tester, frames: 8);
      expect(tester.takeException(), isNull, reason: label);
      // The selected chip ends up fully inside the screen.
      final rect = tester.getRect(find.ancestor(of: _chip(label), matching: find.byType(KzChoiceChip)));
      expect(rect.left, greaterThanOrEqualTo(0), reason: label);
      expect(rect.right, lessThanOrEqualTo(320), reason: label);
    }

    // Tapping a chip cut off at the screen edge scrolls it fully into view.
    final bar = find.descendant(of: _bar, matching: find.byType(Scrollable)).first;
    tester.state<ScrollableState>(bar).position.jumpTo(0);
    await tester.pump();
    final chips = find.descendant(of: _bar, matching: find.byType(KzChoiceChip));
    final cut = chips.evaluate().map((e) => e.renderObject! as RenderBox).firstWhere((box) {
      final left = box.localToGlobal(Offset.zero).dx;
      return left < 0 && left + box.size.width > 12;
    });
    final visibleRight = cut.localToGlobal(Offset.zero).dx + cut.size.width;
    await tester.tapAt(Offset(visibleRight - 6, tester.getCenter(bar).dy));
    await pumpFor(tester);
    expect(cut.localToGlobal(Offset.zero).dx, greaterThanOrEqualTo(0));

    // Scrolling the list leaves the chip bar where it is.
    await _tapChip(tester, 'همه');
    final barTop = tester.getTopLeft(_bar).dy;
    await tester.drag(find.text('تیکت 2'), const Offset(0, -400));
    await pumpFor(tester);
    expect(tester.getTopLeft(_bar).dy, barTop);
    expect(tester.takeException(), isNull);
  });
}
