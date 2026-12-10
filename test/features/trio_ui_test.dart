import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/features/home/home_screen.dart';
import 'package:killzone/features/ranks/rank_widgets.dart';
import 'package:killzone/features/support/ticket_screen.dart';
import 'package:killzone/features/wallet/wallet_screen.dart';
import 'package:killzone/ui/theme.dart';
import 'package:killzone/ui/widgets/glass.dart';
import 'package:killzone/ui/widgets/image_viewer.dart';
import 'package:killzone/ui/widgets/kz_coin.dart';
import 'package:killzone/ui/widgets/media.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_adapter.dart';
import '../support/home_fixtures.dart';
import '../support/rank_fixtures.dart';
import '../support/test_app.dart';
import '../support/trio_fixtures.dart';

/// Unmounts the screen so no animated-image timer outlives the test.
Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _openTicket(WidgetTester tester) async {
  await pumpRoutes(
    tester,
    size: const Size(375, 812),
    initialLocation: '/ticket/$trioTicketId',
    routes: [
      GoRoute(
        path: '/ticket/:id',
        builder: (_, s) => TicketScreen(ticketId: s.pathParameters['id']!),
      ),
    ],
    overrides: apiOverrides(FakeAdapter(ticketHandler), store: signedInStore()),
  );
  await pumpFor(tester);
}

String _counter(WidgetTester tester) =>
    tester.widget<Text>(find.descendant(of: find.byKey(KzImageViewer.counterKey), matching: find.byType(Text))).data!;

double _scaleOf(WidgetTester tester) {
  final viewer = tester.widget<InteractiveViewer>(
    find.descendant(of: find.byKey(KzImageViewer.pagesKey), matching: find.byType(InteractiveViewer)).first,
  );
  return viewer.transformationController!.value.getMaxScaleOnAxis();
}

// A 1×1 transparent PNG, so the viewer has a real picture to lay out.
final _png = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, //
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

/// Whether [r]'s bottom corners lie inside the panel's 100 px bottom curve.
bool _insideDome(Rect panel, Rect r) {
  const radius = 100.0;
  bool inside(Offset p) {
    final cy = panel.bottom - radius;
    if (p.dy <= cy) return true;
    final cx = p.dx < panel.center.dx ? panel.left + radius : panel.right - radius;
    if ((p.dx - panel.center.dx).abs() <= (cx - panel.center.dx).abs()) return true;
    return (p - Offset(cx, cy)).distance <= radius;
  }

  return inside(r.bottomLeft) && inside(r.bottomRight);
}

void main() {
  setUpAll(loadKzFonts);

  group('support image viewer', () {
    testWidgets('tapping a ticket image opens the viewer; counter, paging, zoom and close work', (tester) async {
      await _openTicket(tester);
      expect(find.byKey(const ValueKey('ticket-image-1-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('ticket-image-2-0')), findsOneWidget);

      // The second picture of the first message.
      await tester.tap(find.byKey(const ValueKey('ticket-image-1-1')));
      await pumpFor(tester);
      expect(find.byType(KzImageViewer), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsWidgets);
      expect(find.byType(Hero), findsWidgets);
      // Every picture in the ticket is in the viewer, starting at the one tapped.
      expect(_counter(tester), '۲ از ۳');

      // RTL: the next picture comes in from the left, so swipe to the right.
      await tester.fling(find.byKey(KzImageViewer.pagesKey), const Offset(300, 0), 1500);
      await pumpFor(tester);
      expect(_counter(tester), '۳ از ۳');
      await tester.fling(find.byKey(KzImageViewer.pagesKey), const Offset(-300, 0), 1500);
      await pumpFor(tester);
      expect(_counter(tester), '۲ از ۳');

      await tester.tap(find.byKey(KzImageViewer.closeKey));
      await pumpFor(tester);
      expect(find.byType(KzImageViewer), findsNothing);
      expect(find.byType(TicketScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('swipe down dismisses the viewer', (tester) async {
      await _openTicket(tester);
      await tester.tap(find.byKey(const ValueKey('ticket-image-2-0')));
      await pumpFor(tester);
      expect(_counter(tester), '۳ از ۳');
      await tester.fling(find.byKey(KzImageViewer.pagesKey), const Offset(0, 300), 1500);
      await pumpFor(tester);
      expect(find.byType(KzImageViewer), findsNothing);
    });

    testWidgets('double tap zooms in and out; switching pages resets the zoom', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: KzImageViewer(
              images: [
                KzViewerImage(image: MemoryImage(_png)),
                KzViewerImage(image: MemoryImage(_png)),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      final page = find.byKey(KzImageViewer.pagesKey);
      expect(_scaleOf(tester), 1);

      Future<void> doubleTap() async {
        await tester.tapAt(tester.getCenter(page));
        await tester.pump(const Duration(milliseconds: 60));
        await tester.tapAt(tester.getCenter(page));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
      }

      await doubleTap();
      expect(_scaleOf(tester), closeTo(KzImageViewer.doubleTapScale, 0.01));
      // While zoomed the pages do not turn under a pan.
      expect(tester.widget<PageView>(page).physics, isA<NeverScrollableScrollPhysics>());
      await doubleTap();
      expect(_scaleOf(tester), closeTo(1, 0.01));

      await doubleTap();
      expect(_scaleOf(tester), greaterThan(1.5));
      // Zoom back out, turn the page and come back: the first page is whole.
      await doubleTap();
      await tester.fling(page, const Offset(300, 0), 1500);
      await pumpFor(tester, frames: 20);
      expect(_counter(tester), '۲ از ۲');
      expect(_scaleOf(tester), 1);
      expect(tester.takeException(), isNull);
    });
  });

  group('wallet coin', () {
    testWidgets('the balance card shows the animated KzCoin between amount and «تومان»', (tester) async {
      await pumpRoutes(
        tester,
        size: const Size(375, 812),
        initialLocation: '/wallet',
        routes: [
          GoRoute(
            path: '/wallet',
            builder: (_, _) => const KzScaffold(body: WalletScreen()),
          ),
        ],
        overrides: apiOverrides(FakeAdapter(walletHandler), store: signedInStore()),
      );
      await pumpFor(tester);
      final coin = find.byKey(WalletScreen.balanceCoinKey);
      expect(coin, findsOneWidget);
      expect(tester.widget<KzCoin>(coin).animate, isTrue);
      expect(find.descendant(of: coin, matching: find.byKey(KzCoin.animatedKey)), findsOneWidget);
      expect(tester.getSize(coin).width, greaterThanOrEqualTo(40));

      // RTL: amount on the right, coin in the middle, «تومان» on the left.
      final amount = find.byKey(const ValueKey('wallet-balance-amount'));
      final digits = tester.getCenter(find.descendant(of: amount, matching: find.text('۱٬۲۵۰٬۰۰۰')));
      final unit = tester.getCenter(find.descendant(of: amount, matching: find.text('تومان')));
      final c = tester.getCenter(coin);
      expect(digits.dx, greaterThan(c.dx));
      expect(c.dx, greaterThan(unit.dx));

      // Ledger rows carry a still coin each: only the balance coin animates.
      expect(find.byKey(KzCoin.animatedKey), findsOneWidget);
      expect(find.byKey(KzCoin.stillKey), findsWidgets);
      expect(tester.takeException(), isNull);
      await _unmount(tester);
    });
  });

  group('rank card', () {
    testWidgets('the «رتبهٔ من» card has no border', (tester) async {
      await pumpRoutes(
        tester,
        size: const Size(375, 812),
        initialLocation: '/p',
        routes: [
          GoRoute(
            path: '/p',
            builder: (_, _) => const KzScaffold(
              body: SingleChildScrollView(padding: EdgeInsets.all(16), child: ProfileRankSection()),
            ),
          ),
        ],
        overrides: apiOverrides(FakeAdapter(rankHandler)),
      );
      await pumpFor(tester);
      final hero = find.byKey(const ValueKey('current-rank-hero'));
      expect(hero, findsOneWidget);
      expect(tester.widget<GlassCard>(hero).bordered, isFalse);
      final box = tester.widget<Container>(find.descendant(of: hero, matching: find.byType(Container)).first);
      final decoration = box.decoration! as BoxDecoration;
      final border = decoration.border;
      expect(border == null || (border is Border && border.top.width == 0 && border.left.width == 0), isTrue);
      // Glass fill, radius and shadow stay.
      expect(decoration.gradient, isNotNull);
      expect(decoration.borderRadius, BorderRadius.circular(KzRadius.hero));
      expect(decoration.boxShadow, isNotEmpty);
      expect(tester.takeException(), isNull);
      await _unmount(tester);
    });
  });

  group('home app bar', () {
    for (final (width, banners) in [(375.0, false), (320.0, false), (375.0, true), (320.0, true)]) {
      final label = '${width.toInt()} px${banners ? ' with banners' : ''}';
      testWidgets('hangs flush from the top with a 100 px bottom dome at $label', (tester) async {
        tester.view.padding = const FakeViewPadding(top: 44 * 3);
        addTearDown(tester.view.resetPadding);
        await pumpRoutes(
          tester,
          size: Size(width, 760),
          initialLocation: '/home',
          // Like the app shell: a bare Scaffold, no SafeArea around the screen.
          routes: [
            GoRoute(
              path: '/home',
              builder: (_, _) => const KzBackdrop(
                child: Scaffold(backgroundColor: Colors.transparent, body: HomeScreen()),
              ),
            ),
          ],
          overrides: apiOverrides(
            FakeAdapter(
              (o) => homeHandler(
                o,
                home: banners ? homeWithBannersJson(balance: 1250000000) : homeJson(balance: 1250000000),
              ),
            ),
          ),
        );
        await pumpFor(tester);
        final panel = find.byKey(homePanelKey);
        expect(panel, findsOneWidget);
        final rect = tester.getRect(panel);
        expect(rect.top, 0);
        expect(rect.left, 0);
        expect(rect.width, width);
        final decoration = tester.widget<Container>(panel).decoration! as BoxDecoration;
        final radius = decoration.borderRadius! as BorderRadius;
        expect(radius.topLeft, Radius.zero);
        expect(radius.topRight, Radius.zero);
        expect(radius.bottomLeft, const Radius.circular(100));
        expect(radius.bottomRight, const Radius.circular(100));
        expect(decoration.border, isNull);
        // The content clears the status bar and the curved corners.
        final pill = tester.getRect(find.byType(BalancePill));
        expect(pill.top, greaterThanOrEqualTo(44));
        expect(pill.left, greaterThanOrEqualTo(20));
        final badge = tester.getRect(find.byType(HomeRankBadge));
        expect(badge.right, lessThanOrEqualTo(width));
        for (final f in [find.byType(BalancePill), find.byType(HomeRankBadge), find.byType(FramedAvatar)]) {
          expect(_insideDome(rect, tester.getRect(f)), isTrue, reason: '$f is cut by the curve');
        }
        if (banners) {
          // The first and last bubble at rest sit clear of the curve.
          final bubbles = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_BannerBubble');
          expect(bubbles, findsWidgets);
          final visible =
              bubbles
                  .evaluate()
                  .map((e) => tester.getRect(find.byWidget(e.widget)))
                  .where((r) => r.left < width && r.right > 0)
                  .toList()
                ..sort((a, b) => a.left.compareTo(b.left));
          expect(_insideDome(rect, visible.last), isTrue, reason: 'first bubble (right) cut by the curve');
          expect(visible.last.right, lessThanOrEqualTo(width - 24));
        }
        expect(tester.takeException(), isNull);
        await _unmount(tester);
      });
    }
  });
}
