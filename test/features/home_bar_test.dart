import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/app/session.dart';
import 'package:killzone/data/models/misc.dart';
import 'package:killzone/features/home/home_screen.dart';
import 'package:killzone/ui/widgets/glass.dart';
import 'package:killzone/ui/widgets/kz_coin.dart';
import 'package:killzone/ui/widgets/rank_badge.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_adapter.dart';
import '../support/home_fixtures.dart';
import '../support/test_app.dart';

class _RankingsOffSession extends SessionController {
  @override
  SessionState build() => const SessionState(
    status: SessionStatus.authenticated,
    info: SystemInfo(name: 'KILLZONE', maintenance: false, modules: {'rankings': false}, avatars: [], supportEmail: ''),
  );
}

Future<void> _pumpHome(
  WidgetTester tester, {
  Map<String, Object?>? home,
  bool rankingsOff = false,
  Size size = const Size(375, 812),
}) async {
  await pumpRoutes(
    tester,
    size: size,
    initialLocation: '/home',
    routes: [
      GoRoute(
        path: '/home',
        builder: (_, _) => const KzScaffold(body: HomeScreen()),
      ),
      GoRoute(
        path: '/ranks',
        builder: (_, _) => const Scaffold(body: Text('ranks page')),
      ),
      GoRoute(
        path: '/deposit',
        builder: (_, _) => const Scaffold(body: Text('deposit page')),
      ),
    ],
    overrides: [
      ...apiOverrides(FakeAdapter((o) => homeHandler(o, home: home))),
      if (rankingsOff) sessionProvider.overrideWith(_RankingsOffSession.new),
    ],
  );
  await pumpFor(tester);
}

/// Unmounts the screen so no animated-image timer outlives the test.
Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUpAll(loadKzFonts);

  group('rank badge in the home bar', () {
    testWidgets('shows the tier badge beside the avatar, labelled in Persian, and opens /ranks', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pumpHome(tester);
      expect(find.byType(HomeRankBadge), findsOneWidget);
      final badge = tester.widget<RankBadge>(
        find.descendant(of: find.byType(HomeRankBadge), matching: find.byType(RankBadge)),
      );
      expect(badge.tier!.name, 'نقره');
      expect(badge.size, inInclusiveRange(28, 36));
      expect(badge.animate, isTrue);
      expect(find.bySemanticsLabel('رتبهٔ شما: نقره'), findsOneWidget);
      // The old «tier · score» text pill is gone.
      expect(find.textContaining('نقره ·'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('home-rank-badge')));
      await pumpFor(tester);
      expect(find.text('ranks page'), findsOneWidget);
      semantics.dispose();
      await _unmount(tester);
    });

    testWidgets('is hidden for a player without a tier', (tester) async {
      await _pumpHome(tester, home: homeJson(noRank: true));
      expect(find.text('ParsaN'), findsOneWidget);
      expect(find.byType(HomeRankBadge), findsNothing);
      expect(find.byType(RankBadge), findsNothing);
      await _unmount(tester);
    });

    testWidgets('names the player by their in-game name, never the display name', (tester) async {
      await _pumpHome(tester);
      expect(tester.widget<Text>(find.byKey(const ValueKey('home-game-name'))).data, 'ParsaN');
      expect(find.text('Solo Player'), findsNothing);
      expect(find.text('پارسا نوری'), findsNothing);
      await _unmount(tester);
    });

    testWidgets('is hidden when the rankings module is off', (tester) async {
      await _pumpHome(tester, rankingsOff: true);
      expect(find.text('ParsaN'), findsOneWidget);
      expect(find.byType(HomeRankBadge), findsNothing);
      await _unmount(tester);
    });

    testWidgets('a tier with no bundled art falls back to the generic badge', (tester) async {
      await _pumpHome(
        tester,
        home: homeJson(rank: {'id': 9, 'name': 'فرمانده', 'order': 9, 'min_score': 3000, 'icon_file_id': null}),
      );
      expect(find.byType(HomeRankBadge), findsOneWidget);
      expect(find.byType(GenericRankBadge), findsOneWidget);
      await _unmount(tester);
    });
  });

  group('animated coin in the balance pill', () {
    testWidgets('sits between the amount and «تومان» in RTL order', (tester) async {
      await _pumpHome(tester);
      final pill = find.byType(BalancePill);
      final amount = find.descendant(of: pill, matching: find.text('۱٬۲۵۰٬۰۰۰'));
      final coin = find.descendant(of: pill, matching: find.byType(KzCoin));
      final toman = find.descendant(of: pill, matching: find.text('تومان'));
      expect(amount, findsOneWidget);
      expect(coin, findsOneWidget);
      expect(toman, findsOneWidget);
      // Right to left: amount, coin, تومان.
      final ax = tester.getCenter(amount).dx;
      final cx = tester.getCenter(coin).dx;
      final tx = tester.getCenter(toman).dx;
      expect(ax, greaterThan(cx));
      expect(cx, greaterThan(tx));
      // Vertically centred with the digits.
      expect((tester.getCenter(coin).dy - tester.getCenter(amount).dy).abs(), lessThan(1.5));
      final coinSize = tester.getSize(coin);
      expect(coinSize.height, inInclusiveRange(18, 22));
      // The old static icon is gone and the deposit tap still works.
      expect(find.byKey(KzCoin.animatedKey), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('واریز'));
      await pumpFor(tester);
      expect(find.text('deposit page'), findsOneWidget);
      await _unmount(tester);
    });

    testWidgets('reduce motion shows the still coin frame', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await _pumpHome(tester);
      expect(find.byKey(KzCoin.stillKey), findsOneWidget);
      expect(find.byKey(KzCoin.animatedKey), findsNothing);
      final image = tester.widget<Image>(find.byKey(KzCoin.stillKey));
      expect(_assetName(image.image), KzCoin.stillAsset);
      await _unmount(tester);
    });

    testWidgets('KzCoin picks the animated or still asset', (tester) async {
      Future<String?> pumpCoin({required bool reduce, bool animate = true}) async {
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(disableAnimations: reduce),
            child: Center(child: KzCoin(animate: animate)),
          ),
        );
        return _assetName(tester.widget<Image>(find.byType(Image)).image);
      }

      expect(await pumpCoin(reduce: false), KzCoin.animatedAsset);
      expect(await pumpCoin(reduce: true), KzCoin.stillAsset);
      expect(await pumpCoin(reduce: false, animate: false), KzCoin.stillAsset);
      await _unmount(tester);
    });
  });

  testWidgets('the bar fits a 320 px screen with a large balance', (tester) async {
    await _pumpHome(tester, home: homeJson(balance: 1250000000), size: const Size(320, 640));
    expect(tester.takeException(), isNull);
    expect(find.byType(BalancePill), findsOneWidget);
    expect(find.byType(HomeRankBadge), findsOneWidget);
    final pill = tester.getRect(find.byType(BalancePill));
    expect(pill.left, greaterThanOrEqualTo(0));
    expect(pill.right, lessThanOrEqualTo(320));
    await _unmount(tester);
  });
}

String? _assetName(ImageProvider image) => switch (image) {
  AssetImage(:final assetName) => assetName,
  ResizeImage(:final imageProvider) => _assetName(imageProvider),
  _ => null,
};
