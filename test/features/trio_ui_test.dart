import 'dart:typed_data';

import 'package:dio/dio.dart';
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
import '../support/leaderboard_fixtures.dart';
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
/// Whether [r] lies inside [panel], whose bottom corners are rounded by
/// [homePanelRadius].
bool _insidePanel(Rect panel, Rect r) {
  final radius = homePanelRadius.bottomLeft.x;
  bool inside(Offset p) {
    if (p.dx < panel.left - 0.01 || p.dx > panel.right + 0.01) return false;
    if (p.dy < panel.top - 0.01 || p.dy > panel.bottom + 0.01) return false;
    final cy = panel.bottom - radius;
    if (p.dy <= cy) return true;
    final cx = p.dx < panel.center.dx ? panel.left + radius : panel.right - radius;
    if ((p.dx - panel.center.dx).abs() <= (cx - panel.center.dx).abs()) return true;
    return (p - Offset(cx, cy)).distance <= radius;
  }

  return inside(r.topLeft) && inside(r.topRight) && inside(r.bottomLeft) && inside(r.bottomRight);
}

/// `/me` with a long in-game name, for the home bar's ellipsis.
ResponseBody _longNameHandler(RequestOptions o, {required Map<String, Object?> home}) {
  if (o.path.endsWith('/me')) {
    return jsonBody(200, ok({...meJson(), 'score': 620, 'codm_username': 'TheUltimateKillZoneChampion_2026'}));
  }
  return homeHandler(o, home: home);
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
    for (final (width, banners, longName) in [
      (375.0, false, false),
      (320.0, false, false),
      (375.0, true, false),
      (320.0, true, false),
      (375.0, true, true),
      (320.0, true, true),
    ]) {
      final label = '${width.toInt()} px${banners ? ' with banners' : ''}${longName ? ', long name' : ''}';
      testWidgets('is a flush rectangle with 28 px bottom corners at $label', (tester) async {
        tester.view.padding = const FakeViewPadding(top: 44 * 3);
        addTearDown(tester.view.resetPadding);
        // A typical balance on a normal phone; a ten-digit one on the narrow one.
        final balance = width >= 375 ? 1250000 : 1250000000;
        final home = banners ? homeWithBannersJson(balance: balance) : homeJson(balance: balance);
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
            FakeAdapter((o) => longName ? _longNameHandler(o, home: home) : homeHandler(o, home: home)),
          ),
        );
        await pumpFor(tester);
        expect(tester.takeException(), isNull);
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
        expect(radius.bottomLeft, const Radius.circular(28));
        expect(radius.bottomRight, const Radius.circular(28));
        expect(decoration.border, isNull);
        // The blur is clipped to the same shape.
        final clip = tester.widget<ClipRRect>(find.descendant(of: panel, matching: find.byType(ClipRRect)).first);
        expect(clip.borderRadius, homePanelRadius);

        // The content clears the status bar and keeps a 16 px side margin:
        // balance on the right (RTL start), avatar on the left, name between.
        final pill = tester.getRect(find.byType(BalancePill));
        expect(pill.top, greaterThanOrEqualTo(44 + 16));
        expect(pill.right, closeTo(width - 16, 0.5));
        final avatar = tester.getRect(find.descendant(of: panel, matching: find.byType(FramedAvatar)));
        expect(avatar.left, closeTo(16, 0.5));
        expect(avatar.top, closeTo(pill.top, 0.5));
        final nameFinder = find.byKey(const ValueKey('home-game-name'));
        final name = tester.getRect(nameFinder);
        expect(name.left, greaterThanOrEqualTo(avatar.right));
        expect(name.right, lessThanOrEqualTo(pill.left));
        // The name and the balance share one centre line.
        expect((name.center.dy - pill.center.dy).abs(), lessThan(1.5));
        for (final f in [find.byType(BalancePill), find.byType(HomeRankBadge), find.byType(FramedAvatar), nameFinder]) {
          expect(_insidePanel(rect, tester.getRect(f)), isTrue, reason: '$f falls outside the panel');
        }
        final text = tester.widget<Text>(nameFinder);
        expect(text.maxLines, 1);
        expect(text.overflow, TextOverflow.ellipsis);
        if (!longName) {
          // Short names are never cut.
          final painter = TextPainter(
            text: TextSpan(text: text.data, style: text.style),
            textDirection: TextDirection.rtl,
          )..layout();
          expect(painter.width, lessThanOrEqualTo(name.width + 0.5), reason: 'name truncated');
          painter.dispose();
        }
        if (width >= 375) {
          // A typical balance is shown at full size, not scaled down, on a normal phone.
          final fitted = find.descendant(
            of: find.byType(BalancePill),
            matching: find.byKey(const ValueKey('balance-amount')),
          );
          final amount = tester.getRect(fitted);
          final natural = tester.renderObject<RenderBox>(fitted).size;
          expect(amount.width, closeTo(natural.width, 0.5));
        }
        if (banners) {
          final bubbles = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_BannerBubble');
          expect(bubbles, findsWidgets);
          final visible =
              bubbles
                  .evaluate()
                  .map((e) => tester.getRect(find.byWidget(e.widget)))
                  .where((r) => r.left < width && r.right > 0)
                  .toList()
                ..sort((a, b) => b.right.compareTo(a.right));
          // The first bubble (right, RTL) rests on the 16 px margin, fully inside.
          expect(visible.first.right, closeTo(width - 16, 0.5));
          expect(_insidePanel(rect, visible.first), isTrue, reason: 'first bubble outside the panel');
          // Even gaps between bubbles.
          final gaps = [for (var i = 0; i + 1 < visible.length; i++) visible[i].left - visible[i + 1].right];
          for (final g in gaps) {
            expect(g, closeTo(gaps.first, 0.01));
          }
        }
        await _unmount(tester);
      });
    }
  });
}
