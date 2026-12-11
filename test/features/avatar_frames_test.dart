import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:killzone/data/models/avatar_frame.dart';
import 'package:killzone/data/models/home.dart';
import 'package:killzone/data/models/ranking.dart';
import 'package:killzone/data/models/team.dart';
import 'package:killzone/data/models/user.dart';
import 'package:killzone/features/profile/frames_screen.dart';
import 'package:killzone/ui/icons.dart';
import 'package:killzone/ui/widgets/media.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_adapter.dart';
import '../support/frame_fixtures.dart';
import '../support/test_app.dart';

Future<void> _pump(WidgetTester tester, {int tier = 4, String choice = 'auto', List<String>? puts}) async {
  await pumpRoutes(
    tester,
    initialLocation: framesRoute,
    routes: [GoRoute(path: framesRoute, builder: (_, _) => const FramesScreen())],
    overrides: apiOverrides(FakeAdapter(framesHandler(tier: tier, choice: choice, puts: puts))),
  );
  await pumpFor(tester);
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

bool _hasFrame(WidgetTester tester, Finder within, String key) =>
    find.descendant(of: within, matching: find.byKey(ValueKey('avatar-frame-$key'))).evaluate().isNotEmpty;

void main() {
  setUpAll(loadKzFonts);

  test('frame fields parse everywhere a player is shown', () {
    expect(AvatarFrames.fromJson(framesJson()).current, 'gold_blaze');
    expect(AvatarFrames.fromJson(framesJson(tier: 1)).current, isNull);
    expect(AvatarFrames.fromJson(framesJson(tier: 1)).unlockedCount, 0);
    expect(AvatarFrames.fromJson(framesJson(tier: 2)).unlockedCount, 1);
    expect(AvatarFrames.fromJson(framesJson()).unlockedCount, 4);
    expect(UserSummary.fromJson({'id': 'u', 'avatar': 'a', 'avatar_frame': 'silver'}).avatarFrame, 'silver');
    expect(
      TeamMember.fromJson({'id': 'u', 'avatar': 'a', 'avatar_frame': 'bronze', 'role': 'member'}).avatarFrame,
      'bronze',
    );
    expect(
      LeaderboardEntry.fromJson({'id': 'u', 'avatar': 'a', 'avatar_frame': 'gold_crown', 'position': 1}).avatarFrame,
      'gold_crown',
    );
    expect(
      HomeProfile.fromJson({'id': 'u', 'avatar': 'a', 'avatar_frame': 'legend_aurora', 'score': 1}).avatarFrame,
      'legend_aurora',
    );
    expect(
      PublicProfile.fromJson({'id': 'u', 'avatar': 'a', 'avatar_frame': 'legend_inferno'}).avatarFrame,
      'legend_inferno',
    );
    expect(PublicProfile.fromJson({'id': 'u', 'avatar': 'a'}).avatarFrame, isNull);
    expect(AvatarFrameArt.assetFor('gold_blaze'), 'assets/images/frames/gold_blaze.webp');
    expect(AvatarFrameArt.assetFor('from_the_future'), isNull);
    expect(AvatarFrameArt.assetFor(null), isNull);
  });

  testWidgets('a gold player sees four unlocked frames and two locked legend ones', (tester) async {
    await _pump(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('رتبهٔ شما: طلا، ۴ از ۶ قاب باز است'), findsOneWidget);
    for (final id in [
      'auto',
      'none',
      'bronze',
      'silver',
      'gold_crown',
      'gold_blaze',
      'legend_inferno',
      'legend_aurora',
    ]) {
      await tester.scrollUntilVisible(find.byKey(frameTileKey(id)), 80);
      expect(find.byKey(frameTileKey(id)), findsOneWidget, reason: id);
    }
    final aurora = find.byKey(frameTileKey('legend_aurora'));
    expect(find.descendant(of: aurora, matching: find.byIcon(KzIcons.lock)), findsOneWidget);
    expect(find.descendant(of: aurora, matching: find.text('رتبهٔ افسانه')), findsOneWidget);
    await _unmount(tester);
  });

  testWidgets('tapping an unlocked frame saves it and updates the preview', (tester) async {
    final puts = <String>[];
    await _pump(tester, puts: puts);
    final preview = find.byKey(const ValueKey('frames-preview-gold_blaze'));
    expect(preview, findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(frameTileKey('silver')), 80);
    await tester.tap(find.byKey(frameTileKey('silver')));
    await pumpFor(tester);
    expect(puts, ['silver']);
    await tester.scrollUntilVisible(find.byKey(const ValueKey('frames-preview-silver')), -80);
    expect(_hasFrame(tester, find.byKey(const ValueKey('frames-preview-silver')), 'silver'), isTrue);
    expect(find.text('قاب آواتار تغییر کرد.'), findsOneWidget);

    await tester.tap(find.byKey(frameTileKey('none')));
    await pumpFor(tester);
    expect(puts, ['silver', 'none']);
    expect(find.byKey(const ValueKey('frames-preview-null')), findsOneWidget);
    await _unmount(tester);
  });

  testWidgets('a locked frame is not sent and says which rank opens it', (tester) async {
    final puts = <String>[];
    await _pump(tester, puts: puts);
    await tester.scrollUntilVisible(find.byKey(frameTileKey('legend_inferno')), 80);
    await tester.tap(find.byKey(frameTileKey('legend_inferno')));
    await pumpFor(tester);
    expect(puts, isEmpty);
    expect(find.text('«دوزخ» با رسیدن به رتبهٔ افسانه (۱٬۴۰۰ امتیاز) باز می‌شود.'), findsOneWidget);
    await _unmount(tester);
  });

  testWidgets('a wooden player has no frame and every frame locked', (tester) async {
    await _pump(tester, tier: 1);
    expect(find.byKey(const ValueKey('frames-preview-null')), findsOneWidget);
    expect(find.text('رتبهٔ شما: جام چوبی، ۰ از ۶ قاب باز است'), findsOneWidget);
    await _unmount(tester);
  });

  testWidgets('FramedAvatar draws the frame over the avatar, or a plain tile without one', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.rtl,
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FramedAvatar(avatarKey: 'avatar_02', frameKey: 'gold_crown', size: 100),
              FramedAvatar(avatarKey: 'avatar_02', size: 100),
              FramedAvatar(avatarKey: 'avatar_02', frameKey: 'unknown', size: 100),
            ],
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('avatar-frame-gold_crown')), findsOneWidget);
    expect(find.byKey(const ValueKey('framed-avatar-plain')), findsNWidgets(2));
    expect(tester.getSize(find.byKey(const ValueKey('avatar-frame-gold_crown'))), const Size(100, 100));
    await _unmount(tester);
  });
}
