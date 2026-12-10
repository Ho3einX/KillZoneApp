import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/data/models/ranking.dart';
import 'package:killzone/features/ranks/rank_ladder.dart';
import 'package:killzone/features/ranks/rank_ladder_screen.dart';
import 'package:killzone/features/ranks/rank_widgets.dart';
import 'package:killzone/ui/theme.dart';
import 'package:killzone/ui/widgets/glass.dart';
import 'package:killzone/ui/widgets/media.dart';
import 'package:killzone/ui/widgets/rank_badge.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_adapter.dart';
import '../support/rank_fixtures.dart';
import '../support/test_app.dart';

List<RankTier> _seedTiers() => seedTiersJson().map(RankTier.fromJson).toList();

RankTier _tier(String name, int order, {int id = 99, String? icon}) =>
    RankTier(id: id, name: name, order: order, minScore: 0, iconFileId: icon);

String? _assetName(ImageProvider image) => switch (image) {
  AssetImage(:final assetName) => assetName,
  ResizeImage(:final imageProvider) => _assetName(imageProvider),
  _ => null,
};

String? _assetOf(WidgetTester tester, Finder finder) =>
    _assetName(tester.widget<Image>(find.descendant(of: finder, matching: find.byType(Image)).first).image);

Future<void> _pumpBadge(WidgetTester tester, Widget badge, {bool reduceMotion = false}) async {
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(disableAnimations: reduceMotion),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Center(child: badge),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _pumpLadder(WidgetTester tester, {bool moduleOff = false, List<Map<String, Object?>>? tiers}) async {
  await pumpRoutes(
    tester,
    size: const Size(375, 812),
    initialLocation: '/ranks',
    routes: [GoRoute(path: '/ranks', builder: (_, _) => const RankLadderScreen())],
    overrides: apiOverrides(FakeAdapter((o) => rankHandler(o, moduleOff: moduleOff, tiers: tiers))),
  );
  await pumpFor(tester);
}

void main() {
  setUpAll(loadKzFonts);

  group('tier → asset mapping', () {
    test('seed tiers map by order 1–5', () {
      final arts = _seedTiers().map(RankBadgeAssets.artFor).toList();
      expect(arts, [RankArt.wood, RankArt.bronze, RankArt.silver, RankArt.gold, RankArt.legendary]);
      expect(RankBadgeAssets.assetFor(RankArt.silver), 'assets/images/ranks/silver.webp');
      expect(RankBadgeAssets.assetFor(RankArt.silver, animated: false), 'assets/images/ranks/silver.png');
      expect(
        RankBadgeAssets.assetFor(RankArt.gold, locked: true, animated: false),
        'assets/images/ranks/gold_locked.png',
      );
      expect(RankBadgeAssets.assetFor(RankArt.gold, locked: true), 'assets/images/ranks/gold_locked.webp');
    });

    test('order wins over name; a tier outside 1–5 falls back to its name', () {
      // The Owner renamed tier 4: still the gold art by order.
      expect(RankBadgeAssets.artFor(_tier('قهرمان', 4)), RankArt.gold);
      // Added tiers beyond 5 are matched by name, with Arabic letters, ZWNJ and spaces normalised.
      expect(RankBadgeAssets.artFor(_tier('افسانه', 7)), RankArt.legendary);
      expect(RankBadgeAssets.artFor(_tier('نقره‌ای', 0)), RankArt.silver);
      expect(RankBadgeAssets.artFor(_tier('جام  چوبي', 12)), RankArt.wood);
      expect(RankBadgeAssets.artFor(_tier('Gold', 9)), RankArt.gold);
      expect(RankBadgeAssets.artFor(_tier('جام طلایی فصل ۳', 8)), RankArt.gold);
      expect(RankBadgeAssets.artForName('برنز'), RankArt.bronze);
    });

    test('unknown tiers get no art (generic badge)', () {
      expect(RankBadgeAssets.artFor(_tier('الماس', 6)), isNull);
      expect(RankBadgeAssets.artFor(_tier('', 0)), isNull);
      expect(RankBadgeAssets.artForName(null), isNull);
      expect(RankBadgeAssets.artForName('   '), isNull);
    });

    test('every badge asset is bundled and registered', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('- assets/images/ranks/'));
      for (final asset in RankBadgeAssets.all) {
        expect(File(asset).existsSync(), isTrue, reason: asset);
      }
    });

    testWidgets('unknown tier renders the generic badge, locked or not', (tester) async {
      await _pumpBadge(tester, RankBadge(_tier('الماس', 6), size: 64));
      expect(find.byKey(const ValueKey('rank-badge-generic')), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      await _pumpBadge(tester, RankBadge(_tier('الماس', 6), size: 64, locked: true));
      expect(find.byKey(const ValueKey('rank-badge-generic-locked')), findsOneWidget);
    });

    testWidgets('a tier with icon_file_id uses ServerImage with the bundled asset as fallback', (tester) async {
      await _pumpBadge(tester, RankBadge(_tier('طلا', 4, icon: 'f-123'), size: 64));
      final server = tester.widget<ServerImage>(find.byType(ServerImage));
      expect(server.fileId, 'f-123');
      expect(server.fallbackAsset, 'assets/images/ranks/gold.webp');
      // While loading, offline or on error the bundled animated art shows.
      expect(server.fallback, isA<Image>());
      expect(_assetName((server.fallback! as Image).image), 'assets/images/ranks/gold.webp');
      // Locked tiers always show the bundled padlock art.
      await _pumpBadge(tester, RankBadge(_tier('طلا', 4, icon: 'f-123'), size: 64, locked: true, animate: false));
      expect(find.byType(ServerImage), findsNothing);
      expect(_assetOf(tester, find.byType(RankBadge)), 'assets/images/ranks/gold_locked.png');
    });
  });

  group('reduce motion', () {
    testWidgets('animated WebP normally, static PNG when animations are disabled', (tester) async {
      final silver = _seedTiers()[2];
      await _pumpBadge(tester, RankBadge(silver, size: 80));
      expect(_assetOf(tester, find.byType(RankBadge)), 'assets/images/ranks/silver.webp');

      await _pumpBadge(tester, RankBadge(silver, size: 80), reduceMotion: true);
      expect(_assetOf(tester, find.byType(RankBadge)), 'assets/images/ranks/silver.png');

      await _pumpBadge(tester, RankBadge(silver, size: 80, locked: true), reduceMotion: true);
      expect(_assetOf(tester, find.byType(RankBadge)), 'assets/images/ranks/silver_locked.png');

      await _pumpBadge(tester, RankBadge(silver, size: 80, animate: false));
      expect(_assetOf(tester, find.byType(RankBadge)), 'assets/images/ranks/silver.png');
    });

    testWidgets('the whole ladder shows no animated asset under reduce motion', (tester) async {
      await _pumpLadder(tester);
      final router = find.byType(RankLadderScreen);
      expect(find.descendant(of: router, matching: find.byType(RankBadge)), findsWidgets);
      final ctx = tester.element(router);
      expect(MediaQuery.disableAnimationsOf(ctx), isFalse);
      final animated = find.byWidgetPredicate((w) => w is Image && (_assetName(w.image)?.endsWith('.webp') ?? false));
      expect(animated, findsWidgets);

      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await pumpFor(tester, frames: 3);
      expect(animated, findsNothing);
    });
  });

  group('silver player ladder', () {
    test('tiers at or below silver are unlocked, above are locked with points needed', () {
      final ladder = RankLadder.build(_seedTiers(), MyRank.fromJson(silverMeJson()));
      expect(ladder.steps.map((s) => s.tier.name).toList(), ['افسانه', 'طلا', 'نقره', 'برنز', 'جام چوبی']);
      expect(ladder.steps.map((s) => s.state).toList(), [
        RankStepState.locked,
        RankStepState.locked,
        RankStepState.current,
        RankStepState.unlocked,
        RankStepState.unlocked,
      ]);
      expect(ladder.current?.name, 'نقره');
      expect(ladder.next?.name, 'طلا');
      // next_tier comes without `order`; the ladder resolves it against /rankings/tiers.
      expect(ladder.next?.order, 4);
      expect(ladder.steps[1].isNext, isTrue);
      expect(ladder.steps[1].pointsToUnlock, 180);
      expect(ladder.steps[0].pointsToUnlock, 780);
      expect(ladder.steps[0].isNext, isFalse);
      expect(ladder.steps[2].pointsToUnlock, isNull);
      expect(ladder.progress, closeTo(220 / 400, 1e-9));
      expect(ladder.unlockedCount, 3);
      expect(ladder.atTop, isFalse);
    });

    test('tier order in the API response does not matter; missing tier resolves by score', () {
      final shuffled = _seedTiers().reversed.toList();
      final ladder = RankLadder.build(shuffled, const MyRank(score: 620));
      expect(ladder.current?.name, 'نقره');
      expect(ladder.steps.first.tier.name, 'افسانه');
      expect(ladder.pointsToNext, 180);
    });

    test('top tier is full progress; no rank data locks everything', () {
      final top = RankLadder.build(_seedTiers(), MyRank(score: 2000, tier: _seedTiers().last));
      expect(top.atTop, isTrue);
      expect(top.progress, 1);
      expect(top.steps.every((s) => !s.isLocked), isTrue);

      final none = RankLadder.build(_seedTiers(), null);
      expect(none.current, isNull);
      expect(none.steps.every((s) => s.isLocked), isTrue);
    });
  });

  group('ladder screen', () {
    testWidgets('renders highest first with Persian digits, highlight and locked tiers', (tester) async {
      await _pumpLadder(tester);
      expect(find.byKey(const ValueKey('current-rank-hero')), findsOneWidget);
      expect(find.text('رتبه فعلی شما'), findsWidgets);
      expect(find.text('۶۲۰'), findsOneWidget);
      expect(find.text('۱۸۰ امتیاز تا طلا'), findsOneWidget);
      expect(find.text('٪۵۵'), findsOneWidget);
      expect(find.text('۳ از ۵ باز شده'), findsOneWidget);

      // Highest first: legendary above gold.
      final legend = find.byKey(const ValueKey('rank-tile-5'));
      await tester.scrollUntilVisible(legend, -120, scrollable: find.byType(Scrollable).first);
      expect(find.descendant(of: legend, matching: find.text('۷۸۰ امتیاز تا باز شدن')), findsOneWidget);
      final gold = find.byKey(const ValueKey('rank-tile-4'));
      expect(find.descendant(of: gold, matching: find.text('۱۸۰ امتیاز تا باز شدن')), findsOneWidget);
      expect(find.descendant(of: gold, matching: find.byKey(const ValueKey('next-tier-progress'))), findsOneWidget);
      expect(tester.getTopLeft(legend).dy, lessThan(tester.getTopLeft(gold).dy));

      final silver = find.byKey(const ValueKey('rank-tile-3'));
      await tester.scrollUntilVisible(silver, 120, scrollable: find.byType(Scrollable).first);
      expect(find.descendant(of: silver, matching: find.byType(CurrentRankTag)), findsOneWidget);
      expect(find.descendant(of: silver, matching: find.text('امتیاز شما: ۶۲۰')), findsOneWidget);
      expect(tester.widget<GlassCard>(silver).borderColor, isNotNull);
      expect(_assetOf(tester, silver), 'assets/images/ranks/silver.webp');
      expect(_assetOf(tester, gold), 'assets/images/ranks/gold_locked.webp');

      final wood = find.byKey(const ValueKey('rank-tile-1'));
      await tester.scrollUntilVisible(wood, 120, scrollable: find.byType(Scrollable).first);
      expect(find.descendant(of: wood, matching: find.text('باز شده')), findsOneWidget);
      expect(_assetOf(tester, wood), 'assets/images/ranks/wood.webp');
      expect(find.descendant(of: wood, matching: find.text('۰ تا ۱۰۰ امتیاز')), findsOneWidget);

      // No Latin digits anywhere.
      for (final latin in ['620', '180', '780', '55']) {
        expect(find.textContaining(latin), findsNothing);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('lays out without overflow on a narrow 320 px phone', (tester) async {
      await pumpRoutes(
        tester,
        size: const Size(320, 640),
        initialLocation: '/ranks',
        routes: [GoRoute(path: '/ranks', builder: (_, _) => const RankLadderScreen())],
        overrides: apiOverrides(FakeAdapter(rankHandler)),
      );
      await pumpFor(tester);
      for (final id in [5, 4, 3, 2, 1]) {
        await tester.scrollUntilVisible(
          find.byKey(ValueKey('rank-tile-$id')),
          120,
          scrollable: find.byType(Scrollable).first,
        );
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('module off shows the disabled state', (tester) async {
      await _pumpLadder(tester, moduleOff: true);
      expect(find.byType(RankingsOffView), findsOneWidget);
      expect(find.text('رتبه‌بندی فعلاً غیرفعال است'), findsOneWidget);
    });

    testWidgets('no tiers shows the empty state', (tester) async {
      await _pumpLadder(tester, tiers: const []);
      expect(find.text('رده‌ای تعریف نشده است'), findsOneWidget);
    });

    testWidgets('profile section opens the full ladder', (tester) async {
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
          GoRoute(path: rankLadderRoute, builder: (_, _) => const RankLadderScreen()),
        ],
        overrides: apiOverrides(FakeAdapter(rankHandler)),
      );
      await pumpFor(tester);
      expect(find.byKey(const ValueKey('current-rank-hero')), findsOneWidget);
      expect(find.byType(RankStrip), findsOneWidget);
      expect(find.text('نقره'), findsWidgets);
      await tester.tap(find.byKey(const ValueKey('rank-view-all')));
      await pumpFor(tester);
      expect(find.byType(RankLadderScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  test('theme accent exists for every art and the generic badge', () {
    for (final art in [...RankArt.values, null]) {
      expect(RankBadgeAssets.accentFor(art), isA<Color>());
    }
    expect(RankBadgeAssets.accentFor(null), KzColors.blueLight);
  });
}
